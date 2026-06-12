#!/usr/bin/env bash
# Variable/input validation with tflint on each changed root folder.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/lib.sh"

CONFIG="$(cfg .tflint.hcl ".tflint.hcl")"
export TFLINT_PLUGIN_DIR="${TFLINT_PLUGIN_DIR:-$CI_PROJECT_DIR/.cache/tflint}"
mkdir -p "$TFLINT_PLUGIN_DIR"

load_changed_dirs
if [[ ${#CHANGED_DIRS[@]:-0} -eq 0 ]]; then
  log "No changed root folders — nothing to lint."
  exit 0
fi

log "Initializing tflint plugins..."
tflint --init --config "$CONFIG"

rc=0
for dir in "${CHANGED_DIRS[@]}"; do
  log "tflint: ${dir}"
  if ! tflint --chdir="$dir" --config "$CONFIG" --call-module-type=all --no-color; then
    warn "tflint reported issues in ${dir}"
    rc=1
  fi
done

[[ $rc -ne 0 ]] && die "tflint found issues. See logs above."
log "tflint passed for all changed folders."
