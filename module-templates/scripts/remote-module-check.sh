#!/usr/bin/env bash
# Remote module check: validate the module the way a CONSUMER uses it.
#
# Runs against examples/ (each example sources this module like a remote consumer
# would: `source = "../../"` locally, or the registry address). This exercises the
# public contract — required inputs, default values, outputs — and lets checkov
# scan the *composed* configuration for security + tagging issues in real usage.
#
# Also enforces the module contract (every variable & output documented, no
# sensitive default values) via terraform-docs JSON + jq, because those input/
# output hygiene rules are not expressible as checkov resource policies.
set -euo pipefail
source "${CI_TEMPLATES_DIR:-/opt/ci}/scripts/lib.sh"

# ---------------------------------------------------------------------------
# (a) Module contract: inputs/outputs documented, no sensitive defaults
# ---------------------------------------------------------------------------
log "Checking module contract (inputs/outputs/defaults)..."
DOCS_JSON="$(terraform-docs json .)"

undocumented_inputs="$(echo "$DOCS_JSON" | jq -r '.inputs[] | select((.description // "") | length == 0) | .name')"
undocumented_outputs="$(echo "$DOCS_JSON" | jq -r '.outputs[] | select((.description // "") | length == 0) | .name')"

[[ -n "$undocumented_inputs"  ]] && die "Variables missing a description: $(echo "$undocumented_inputs"  | tr '\n' ' ')"
[[ -n "$undocumented_outputs" ]] && die "Outputs missing a description: $(echo "$undocumented_outputs" | tr '\n' ' ')"

# Flag default values on inputs whose name looks sensitive (should never default).
sensitive_defaults="$(echo "$DOCS_JSON" | jq -r '
  .inputs[]
  | select(.name | test("password|secret|token|key|credential"; "i"))
  | select(.default != null and .default != "null" and .default != "")
  | .name')"
[[ -n "$sensitive_defaults" ]] && die "Sensitive variables must not have default values: $(echo "$sensitive_defaults" | tr '\n' ' ')"
log "Module contract OK."

# ---------------------------------------------------------------------------
# (b) Consumer-usage security/tags scan via checkov on examples/
# ---------------------------------------------------------------------------
if [[ ! -d examples ]]; then
  warn "No examples/ directory — skipping consumer-usage scan. Add examples/ to fully validate the module contract."
  exit 0
fi

CONFIG="$(cfg checkov.remote.yaml ".checkov.remote.yaml")"

# terraform init/validate is a bonus when the binary is available (the checkov
# image does not ship terraform). Checkov resolves external modules itself.
if command -v terraform >/dev/null 2>&1; then
  for ex in examples/*/; do
    [[ -d "$ex" ]] || continue
    log "init+validate example: ${ex}"
    terraform -chdir="$ex" init -backend=false -input=false
    terraform -chdir="$ex" validate
  done
else
  warn "terraform binary not present — skipping init/validate (checkov will still scan)."
fi

log "Running checkov against examples (security + tags + custom policies)..."
checkov \
  --directory examples \
  --config-file "${CONFIG}" \
  --external-checks-dir "${CI_TEMPLATES_DIR:-/opt/ci}/config/module-policies" \
  --hard-fail-on HIGH,CRITICAL \
  --soft-fail-on MEDIUM,LOW \
  --output cli --output junitxml --output-file-path console,checkov-remote.xml
