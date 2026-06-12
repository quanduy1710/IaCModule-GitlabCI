#!/usr/bin/env bash
# Apply the SAVED plans produced by tfe-standard-plan.sh (manual gate already passed).
# `terraform apply <saved-plan>` confirms the exact TFE run that was planned.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/lib.sh"

export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$CI_PROJECT_DIR/.cache/terraform-plugins}"

load_changed_dirs
if [[ ${#CHANGED_DIRS[@]} -eq 0 ]]; then
  log "No changed folders to apply."
  exit 0
fi

# Authenticate against TFE only when there is actually something to apply.
bash "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/setup-terraform-creds.sh"

rc=0
for dir in "${CHANGED_DIRS[@]}"; do
  slug="$(echo "$dir" | tr '/' '_')"
  plan_file=".tfplans/${slug}.tfplan"

  if [[ ! -f "$plan_file" ]]; then
    warn "No saved plan for ${dir} (skipped — likely 'No changes')."
    continue
  fi

  log "Applying ${dir} ..."
  # Re-init for the cloud backend, then apply the saved plan reference.
  terraform -chdir="$dir" init -input=false -no-color
  cp "$plan_file" "${dir}/tfplan.bin"
  if terraform -chdir="$dir" apply -input=false -no-color "tfplan.bin"; then
    log "Applied ${dir}."
  else
    warn "Apply failed for ${dir}."
    rc=1
  fi
  rm -f "${dir}/tfplan.bin"
done

[[ $rc -ne 0 ]] && die "One or more applies failed."
log "All applies complete."
