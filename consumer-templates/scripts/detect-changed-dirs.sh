#!/usr/bin/env bash
# Detect the deployable ROOT folders affected by this change.
#
# A "root" is the nearest ancestor directory of a changed *.tf/*.tfvars/*.hcl file
# that contains a `cloud {}` block (i.e. a TFE/HCP Terraform workspace root).
# Writes one root path per line to changed-dirs.txt.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/tmp/ci-templates}/scripts/lib.sh"

# ---- Determine the diff range ----------------------------------------------
if [[ -n "${CI_MERGE_REQUEST_DIFF_BASE_SHA:-}" ]]; then
  BASE="$CI_MERGE_REQUEST_DIFF_BASE_SHA"; HEAD="HEAD"
elif [[ -n "${CI_COMMIT_BEFORE_SHA:-}" && "$CI_COMMIT_BEFORE_SHA" != "0000000000000000000000000000000000000000" ]]; then
  BASE="$CI_COMMIT_BEFORE_SHA"; HEAD="$CI_COMMIT_SHA"
else
  BASE="HEAD~1"; HEAD="HEAD"
fi
log "Diff range: ${BASE}..${HEAD}"

# ---- Collect changed terraform files ---------------------------------------
mapfile -t CHANGED < <(git diff --name-only "$BASE" "$HEAD" -- '*.tf' '*.tfvars' '*.hcl' 2>/dev/null || true)

# Find the nearest ancestor dir that hosts a cloud {} block.
find_root() {
  local d; d="$(dirname "$1")"
  while :; do
    if grep -rIlqE 'cloud[[:space:]]*\{' "$d"/*.tf 2>/dev/null; then
      echo "$d"; return 0
    fi
    [[ "$d" == "." || "$d" == "/" ]] && return 1
    d="$(dirname "$d")"
  done
}

: > changed-dirs.txt
declare -A seen=()
for f in "${CHANGED[@]:-}"; do
  [[ -z "$f" ]] && continue
  if root="$(find_root "$f")"; then
    if [[ -z "${seen[$root]:-}" ]]; then
      seen["$root"]=1
      echo "$root" >> changed-dirs.txt
    fi
  else
    warn "No cloud {} root found for changed file: $f (skipped)"
  fi
done

count="$(wc -l < changed-dirs.txt | tr -d ' ')"
if [[ "$count" -eq 0 ]]; then
  log "No deployable root folders changed."
else
  log "Changed root folders (${count}):"; cat changed-dirs.txt
fi
