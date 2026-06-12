#!/usr/bin/env bash
# Check terraform formatting. If anything is misformatted, auto-fix and commit
# the result back to the MR source branch, then fail-soft so the author sees it.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/opt/ci}/scripts/lib.sh"

# Nothing to do if the last commit was our own fmt fix (avoid loops).
if git log -1 --pretty=%B | grep -q "\[skip ci\].*terraform fmt"; then
  log "Last commit is a fmt autocommit — skipping."
  exit 0
fi

if terraform fmt -recursive -check -diff; then
  log "Terraform formatting OK."
  exit 0
fi

warn "Formatting issues found — applying 'terraform fmt' and committing back."
terraform fmt -recursive

git add -A
git commit -m "style: terraform fmt [skip ci]" \
  -m "Auto-formatted by ${CI_BOT_NAME:-gitlab-ci-bot} in pipeline ${CI_PIPELINE_ID}."
git push -o ci.skip origin "HEAD:${CI_MERGE_REQUEST_SOURCE_BRANCH_NAME}"

# Fail the job so the MR is blocked until the (now-pushed) fix is reviewed.
die "Code was reformatted and pushed to the MR. Re-review the new commit."
