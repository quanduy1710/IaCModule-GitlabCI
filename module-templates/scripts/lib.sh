#!/usr/bin/env bash
# Common helpers sourced by the other CI scripts.
set -euo pipefail

log()  { printf '\033[1;34m[ci]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[ci][warn]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[ci][fail]\033[0m %s\n' "$*" >&2; exit 1; }

# Resolve a config file: prefer a repo-local override, else fall back to the
# copy baked into the toolbox image.  usage: cfg <relative> <local-name>
cfg() {
  local baked="${CI_TEMPLATES_DIR:-/opt/ci}/config/$1"
  local override="${2:-}"
  if [[ -n "$override" && -f "$override" ]]; then
    echo "$override"
  else
    echo "$baked"
  fi
}

# True when a commit was authored by our CI bot (used to avoid pipeline loops).
authored_by_bot() {
  [[ "${GITLAB_USER_LOGIN:-}" == "${CI_BOT_USERNAME:-gitlab-ci-bot}" ]]
}
