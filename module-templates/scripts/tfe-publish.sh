#!/usr/bin/env bash
# Publish this module version to a TFE/TFC PRIVATE module registry using the
# Registry Modules API (no-VCS / tarball flow).
#
#   1. ensure the private module exists           (POST .../registry-modules)
#   2. create the new version                     (POST .../versions)
#   3. upload the module tarball to the returned presigned link  (PUT)
#
# Required env (set as masked/protected CI/CD variables):
#   TFE_TOKEN  — team/user API token with manage-modules on TFE_ORG
#   TFE_ORG    — TFE organization name
#   TFE_HOST   — e.g. https://app.terraform.io or https://tfe.mycorp.com
#   NEW_VERSION — provided via dotenv from release:semantic
#
# Module name/provider are derived from the repo name (tf-<provider>-<name>),
# overridable with TFE_MODULE_PROVIDER / TFE_MODULE_NAME.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/opt/ci}/scripts/lib.sh"

: "${TFE_TOKEN:?TFE_TOKEN is required}"
: "${TFE_ORG:?TFE_ORG is required}"
: "${TFE_HOST:?TFE_HOST is required}"
: "${NEW_VERSION:?NEW_VERSION is required (from release:semantic)}"

API="${TFE_HOST%/}/api/v2"
AUTH=(-H "Authorization: Bearer ${TFE_TOKEN}" -H "Content-Type: application/vnd.api+json")

# ---- Derive provider/name from "tf-<provider>-<name>" (e.g. tf-aws-rds) -----
REPO="${CI_PROJECT_NAME}"
stripped="${REPO#tf-}"
PROVIDER="${TFE_MODULE_PROVIDER:-${stripped%%-*}}"   # aws
NAME="${TFE_MODULE_NAME:-${stripped#*-}}"            # rds
log "Publishing module name=${NAME} provider=${PROVIDER} version=${NEW_VERSION} to org=${TFE_ORG}"

# ---- 1. Ensure the module exists (ignore 'already exists') ------------------
create_module() {
  cat <<JSON
{ "data": { "type": "registry-modules",
  "attributes": { "name": "${NAME}", "provider": "${PROVIDER}", "registry-name": "private" } } }
JSON
}
http_code="$(curl -sS -o /tmp/mod.json -w '%{http_code}' "${AUTH[@]}" \
  -X POST "${API}/organizations/${TFE_ORG}/registry-modules" --data "$(create_module)")"
if [[ "$http_code" == "201" ]]; then
  log "Module created."
elif [[ "$http_code" == "422" || "$http_code" == "409" ]]; then
  log "Module already exists — continuing."
else
  cat /tmp/mod.json; die "Unexpected status creating module: ${http_code}"
fi

# ---- 2. Create the new version ---------------------------------------------
create_version() {
  cat <<JSON
{ "data": { "type": "registry-module-versions",
  "attributes": { "version": "${NEW_VERSION}" } } }
JSON
}
VER_URL="${API}/organizations/${TFE_ORG}/registry-modules/private/${TFE_ORG}/${NAME}/${PROVIDER}/versions"
http_code="$(curl -sS -o /tmp/ver.json -w '%{http_code}' "${AUTH[@]}" \
  -X POST "${VER_URL}" --data "$(create_version)")"
[[ "$http_code" == "201" ]] || { cat /tmp/ver.json; die "Failed to create version (${http_code})."; }

UPLOAD_URL="$(jq -r '.data.links.upload' /tmp/ver.json)"
[[ -n "$UPLOAD_URL" && "$UPLOAD_URL" != "null" ]] || die "No upload link returned by TFE."

# ---- 3. Package the module (.tf + README, exclude examples/ci/.git) & upload -
log "Packaging module tarball..."
tar --exclude='./.git' \
    --exclude='./examples' \
    --exclude='./.gitlab-ci.yml' \
    --exclude='*.tar.gz' \
    -czf module.tar.gz -C . .

log "Uploading tarball to TFE..."
http_code="$(curl -sS -o /dev/null -w '%{http_code}' \
  --request PUT "${UPLOAD_URL}" \
  --header 'Content-Type: application/octet-stream' \
  --data-binary @module.tar.gz)"
[[ "$http_code" == "200" || "$http_code" == "201" ]] \
  || die "Tarball upload failed (${http_code})."

log "Published ${NAME}/${PROVIDER} ${NEW_VERSION} to the private registry."
