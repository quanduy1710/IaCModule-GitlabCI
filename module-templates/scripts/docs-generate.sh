#!/usr/bin/env bash
# Generate the inputs/outputs table with terraform-docs and inject it into
# README.md between the markers, then commit back to the MR source branch.
#
# README.md MUST contain:
#   <!-- BEGIN_TF_DOCS -->
#   <!-- END_TF_DOCS -->
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/opt/ci}/scripts/lib.sh"

CONFIG="$(cfg .terraform-docs.yml ".terraform-docs.yml")"

if ! grep -q "BEGIN_TF_DOCS" README.md 2>/dev/null; then
  die "README.md is missing the '<!-- BEGIN_TF_DOCS -->' / '<!-- END_TF_DOCS -->' markers."
fi

# Inject the generated table in place.
terraform-docs --config "${CONFIG}" markdown table --output-file README.md --output-mode inject .

if git diff --quiet -- README.md; then
  log "README docs already up to date."
  exit 0
fi

warn "README docs changed — committing back to the MR."
git add README.md
git commit -m "docs: update terraform-docs table [skip ci]" \
  -m "Regenerated inputs/outputs by ${CI_BOT_NAME:-gitlab-ci-bot} in pipeline ${CI_PIPELINE_ID}."
git push -o ci.skip origin "HEAD:${CI_MERGE_REQUEST_SOURCE_BRANCH_NAME}"
log "README updated and pushed."
