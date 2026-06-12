#!/usr/bin/env bash
# Speculative plan for each changed root folder.
#
# With a `cloud {}` backend, `terraform plan` (no -out) triggers a TFE SPECULATIVE
# run: it plans against current state WITHOUT locking/modifying it and is never
# applied. TFE also runs cost estimation + Sentinel policy checks on the run.
# We capture the CLI output (which includes the resource diff, cost estimate,
# policy results, and run URL) into plan-summary.md.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/lib.sh"

export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$CI_PROJECT_DIR/.cache/terraform-plugins}"
mkdir -p "$TF_PLUGIN_CACHE_DIR"

SUMMARY="plan-summary.md"
{
  echo "# Terraform Change Summary (speculative)"
  echo
  echo "_Pipeline [#${CI_PIPELINE_ID}](${CI_PIPELINE_URL}) · commit \`${CI_COMMIT_SHORT_SHA}\`_"
  echo
} > "$SUMMARY"

load_changed_dirs
if [[ ${#CHANGED_DIRS[@]} -eq 0 ]]; then
  echo "No deployable root folders changed — nothing to plan." >> "$SUMMARY"
  log "Nothing to plan."
  exit 0
fi

# Authenticate against TFE only when there is actually something to plan.
bash "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/setup-terraform-creds.sh"

rc=0
for dir in "${CHANGED_DIRS[@]}"; do
  log "Speculative plan: ${dir}"
  out_file="$(mktemp)"

  set +e
  terraform -chdir="$dir" init -input=false -no-color    >>"$out_file" 2>&1
  init_rc=$?
  if [[ $init_rc -eq 0 ]]; then
    terraform -chdir="$dir" plan -input=false -no-color   >>"$out_file" 2>&1
    plan_rc=$?
  else
    plan_rc=$init_rc
  fi
  set -e

  # Extract the headline change line and the TFE run URL, if present.
  headline="$(grep -E '^(Plan:|No changes|Apply complete|Error:)' "$out_file" | head -1 || true)"
  run_url="$(grep -Eo 'https?://[^ ]+/runs/run-[A-Za-z0-9]+' "$out_file" | head -1 || true)"
  [[ -z "$headline" ]] && headline="(see details)"
  status_icon="✅"; [[ $plan_rc -ne 0 ]] && { status_icon="❌"; rc=1; }

  {
    echo "## ${status_icon} \`${dir}\`"
    echo
    echo "**${headline}**"
    [[ -n "$run_url" ]] && echo -e "\nTFE run: ${run_url}"
    echo
    echo "<details><summary>Plan output</summary>"
    echo
    echo '```'
    # Trim noisy refresh lines; keep the meaningful tail.
    grep -vE ': Refreshing state\.\.\.|Reading\.\.\.|: Read complete' "$out_file" | tail -n 200
    echo '```'
    echo
    echo "</details>"
    echo
  } >> "$SUMMARY"

  rm -f "$out_file"
done

log "Wrote ${SUMMARY}."
[[ $rc -ne 0 ]] && die "One or more speculative plans failed (plan error or hard policy failure)."
log "All speculative plans succeeded."
