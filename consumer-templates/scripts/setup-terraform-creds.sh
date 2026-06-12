#!/usr/bin/env bash
# Write TFE/HCP Terraform credentials so the terraform CLI can drive cloud runs.
# The org + workspace come from each folder's `cloud {}` block; here we only
# authenticate the host.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/lib.sh"

: "${TFE_TOKEN:?TFE_TOKEN is required (masked CI/CD variable)}"

# Normalize host to a bare netloc (strip scheme + trailing slash).
NETLOC="${TFE_HOST#https://}"
NETLOC="${NETLOC#http://}"
NETLOC="${NETLOC%/}"

cat > "${HOME}/.terraformrc" <<EOF
credentials "${NETLOC}" {
  token = "${TFE_TOKEN}"
}
EOF
chmod 600 "${HOME}/.terraformrc"
log "Wrote terraform credentials for ${NETLOC}."
