#!/usr/bin/env bash
# Sensitive data detection on the MR commit range only (fast + targeted).
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/opt/ci}/scripts/lib.sh"

CONFIG="$(cfg gitleaks.toml ".gitleaks.toml")"
REPORT="gitleaks-report.json"

# Range of commits introduced by this MR (base..head). Fall back to a full
# scan if the base sha is unavailable for any reason.
if [[ -n "${CI_MERGE_REQUEST_DIFF_BASE_SHA:-}" ]]; then
  RANGE="${CI_MERGE_REQUEST_DIFF_BASE_SHA}..HEAD"
  log "Scanning MR range ${RANGE}"
  LOG_OPTS="--log-opts=${RANGE}"
else
  warn "No MR base SHA; scanning full history"
  LOG_OPTS=""
fi

set +e
gitleaks detect \
  --source . \
  --config "${CONFIG}" \
  --report-format json \
  --report-path "${REPORT}" \
  --redact \
  ${LOG_OPTS}
status=$?
set -e

if [[ $status -ne 0 ]]; then
  die "gitleaks found potential secrets — see ${REPORT} and the MR security widget."
fi
log "No secrets detected."
