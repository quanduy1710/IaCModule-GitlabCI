#!/usr/bin/env bash
# Sensitive data detection on the MR commit range.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/lib.sh"

CONFIG="$(cfg gitleaks.toml ".gitleaks.toml")"
REPORT="gitleaks-report.json"

if [[ -n "${CI_MERGE_REQUEST_DIFF_BASE_SHA:-}" ]]; then
  LOG_OPTS="--log-opts=${CI_MERGE_REQUEST_DIFF_BASE_SHA}..HEAD"
  log "Scanning MR range"
else
  LOG_OPTS=""
  warn "No MR base SHA; scanning full history"
fi

set +e
gitleaks detect --source . --config "${CONFIG}" \
  --report-format json --report-path "${REPORT}" --redact ${LOG_OPTS}
status=$?
set -e
[[ $status -ne 0 ]] && die "gitleaks found potential secrets — see ${REPORT}."
log "No secrets detected."
