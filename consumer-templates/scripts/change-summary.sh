#!/usr/bin/env bash
# Commit the plan summary back to the MR branch AND post it as an MR comment.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/lib.sh"

[[ -f plan-summary.md ]] || die "plan-summary.md not found (speculative-plan job artifact missing)."

# ---- 1. Post as an MR comment ----------------------------------------------
if [[ -n "${CI_MERGE_REQUEST_IID:-}" ]]; then
  log "Posting change summary as an MR comment..."
  curl -sS --fail-with-body \
    --header "PRIVATE-TOKEN: ${CI_BOT_TOKEN}" \
    --data-urlencode "body@plan-summary.md" \
    "${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/merge_requests/${CI_MERGE_REQUEST_IID}/notes" \
    >/dev/null && log "MR comment posted." || warn "Failed to post MR comment (continuing)."
fi

# ---- 2. Commit it back to the MR branch ------------------------------------
mkdir -p docs
cp plan-summary.md docs/plan-summary.md

if git diff --quiet -- docs/plan-summary.md 2>/dev/null && git ls-files --error-unmatch docs/plan-summary.md >/dev/null 2>&1; then
  log "Change summary unchanged — nothing to commit."
  exit 0
fi

git add docs/plan-summary.md
if git diff --cached --quiet; then
  log "No summary changes to commit."
  exit 0
fi

git commit -m "docs: terraform change summary [skip ci]" \
  -m "Speculative plan recap from pipeline ${CI_PIPELINE_ID}."
git push -o ci.skip origin "HEAD:${CI_MERGE_REQUEST_SOURCE_BRANCH_NAME}"
log "Committed docs/plan-summary.md to the MR."
