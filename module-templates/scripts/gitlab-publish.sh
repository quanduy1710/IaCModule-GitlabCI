#!/usr/bin/env bash
# Publish this module version to THIS project's GitLab Terraform Module Registry.
#
# GitLab exposes a Terraform module registry per project at:
#   PUT {API}/projects/{id}/packages/terraform/modules/{name}/{system}/{version}/file
# Consumers then source it as:
#   source  = "${CI_SERVER_HOST}/{namespace}/{name}/{system}"
#   version = "x.y.z"
#
# Auth uses CI_JOB_TOKEN (no extra secret needed for the project's own registry).
# Version comes from NEW_VERSION (dotenv from release:semantic).
#
# Module name/system derive from the repo name "tf-<system>-<name>" (e.g.
# tf-aws-rds -> system=aws, name=rds), overridable via TF_MODULE_* vars.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/opt/ci}/scripts/lib.sh"

: "${NEW_VERSION:?NEW_VERSION is required (from release:semantic)}"

REPO="${CI_PROJECT_NAME}"
stripped="${REPO#tf-}"
SYSTEM="${TF_MODULE_SYSTEM:-${stripped%%-*}}"     # aws  (a.k.a. provider)
NAME="${TF_MODULE_NAME:-${stripped#*-}}"          # rds

# GitLab module/name segments must match [a-zA-Z0-9-_]; normalize dots/slashes.
NAME="$(echo "$NAME" | tr './' '--')"

ENDPOINT="${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/packages/terraform/modules/${NAME}/${SYSTEM}/${NEW_VERSION}/file"
log "Publishing ${NAME}/${SYSTEM} ${NEW_VERSION} to GitLab registry of project ${CI_PROJECT_ID}"

# Package the module (.tf + README), excluding examples/CI/git/state.
log "Packaging module tarball..."
tar --exclude='./.git' \
    --exclude='./examples' \
    --exclude='./.gitlab-ci.yml' \
    --exclude='*.tgz' \
    --exclude='*.tar.gz' \
    -czf module.tgz -C . .

log "Uploading to GitLab module registry..."
http_code="$(curl -sS -o /tmp/gl_publish.json -w '%{http_code}' \
  --header "JOB-TOKEN: ${CI_JOB_TOKEN}" \
  --upload-file module.tgz \
  "${ENDPOINT}")"

case "$http_code" in
  201) log "Published ${NAME}/${SYSTEM} ${NEW_VERSION}." ;;
  403|409)
    cat /tmp/gl_publish.json || true
    die "Version ${NEW_VERSION} already exists in the registry (or upload forbidden). HTTP ${http_code}." ;;
  *)
    cat /tmp/gl_publish.json || true
    die "Upload failed with HTTP ${http_code}." ;;
esac

log "Consume it with:"
log "  source  = \"${CI_SERVER_HOST}/${CI_PROJECT_ROOT_NAMESPACE}/${NAME}/${SYSTEM}\""
log "  version = \"${NEW_VERSION}\""
