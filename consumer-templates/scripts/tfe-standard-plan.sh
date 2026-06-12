#!/usr/bin/env bash
# Standard plan (with state) for each changed root folder, SAVED for apply.
#
# `terraform plan -out=<file>` against a cloud backend creates a real run that
# can be applied later by `terraform apply <file>` — TFE runs cost estimation +
# Sentinel on it. The saved plan file references that exact run, so the manual
# apply applies precisely what was reviewed (no re-plan drift).
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/lib.sh"

export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$CI_PROJECT_DIR/.cache/terraform-plugins}"
mkdir -p "$TF_PLUGIN_CACHE_DIR" .tfplans

REPORT="standard-plan-report.md"
{
  echo "# Standard Plan Report"
  echo
  echo "_Pipeline [#${CI_PIPELINE_ID}](${CI_PIPELINE_URL}) · commit \`${CI_COMMIT_SHORT_SHA}\` — awaiting manual apply_"
  echo
} > "$REPORT"

load_changed_dirs
if [[ ${#CHANGED_DIRS[@]} -eq 0 ]]; then
  echo "No deployable root folders changed — nothing to apply." >> "$REPORT"
  log "Nothing to plan."
  exit 0
fi

# Authenticate against TFE only when there is actually something to plan.
bash "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/setup-terraform-creds.sh"

rc=0
for dir in "${CHANGED_DIRS[@]}"; do
  log "Standard plan: ${dir}"
  slug="$(echo "$dir" | tr '/' '_')"
  plan_file=".tfplans/${slug}.tfplan"
  out_file="$(mktemp)"

  set +e
  terraform -chdir="$dir" init -input=false -no-color                         >>"$out_file" 2>&1
  init_rc=$?
  if [[ $init_rc -eq 0 ]]; then
    # -out is relative to -chdir, so write into the folder then move it out.
    terraform -chdir="$dir" plan -input=false -no-color -out="tfplan.bin"      >>"$out_file" 2>&1
    plan_rc=$?
    [[ $plan_rc -eq 0 && -f "${dir}/tfplan.bin" ]] && mv "${dir}/tfplan.bin" "$plan_file"
  else
    plan_rc=$init_rc
  fi
  set -e

  headline="$(grep -E '^(Plan:|No changes|Error:)' "$out_file" | head -1 || true)"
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
    grep -vE ': Refreshing state\.\.\.|Reading\.\.\.|: Read complete' "$out_file" | tail -n 200
    echo '```'
    echo
    echo "</details>"
    echo
  } >> "$REPORT"
  rm -f "$out_file"
done

log "Wrote ${REPORT} and saved plans under .tfplans/."
[[ $rc -ne 0 ]] && die "One or more standard plans failed — apply will not be offered."
log "Standard plan complete. Trigger the manual 'tfe:apply' job to apply."
