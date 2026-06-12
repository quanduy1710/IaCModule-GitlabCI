#!/usr/bin/env bash
# Common helpers sourced by the consumer CI scripts.
set -euo pipefail

log()  { printf '\033[1;34m[ci]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[ci][warn]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[ci][fail]\033[0m %s\n' "$*" >&2; exit 1; }

# Resolve a config file: prefer a repo-local override, else the templates copy.
cfg() {
  local baked="${CI_TEMPLATES_DIR:-/tmp/ci-templates}/config/$1"
  local override="${2:-}"
  if [[ -n "$override" && -f "$override" ]]; then echo "$override"; else echo "$baked"; fi
}

# Read the list of changed root folders into the global array CHANGED_DIRS.
load_changed_dirs() {
  CHANGED_DIRS=()
  if [[ -f changed-dirs.txt ]]; then
    while IFS= read -r line; do
      [[ -n "$line" ]] && CHANGED_DIRS+=("$line")
    done < changed-dirs.txt
  fi
}
