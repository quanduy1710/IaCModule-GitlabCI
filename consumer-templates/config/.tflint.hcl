# tflint config — variable/input validation for live-infra roots.
config {
  # "local" only: remote/registry modules (e.g. private TFE registry) cannot be
  # downloaded at lint time without terraform init + registry credentials —
  # with "all" tflint fails with "module is not found".
  call_module_type = "local"
  force            = false
}

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.31.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

# Input hygiene
rule "terraform_required_version"   { enabled = true }
rule "terraform_required_providers" { enabled = true }
rule "terraform_typed_variables"    { enabled = true }
rule "terraform_unused_declarations" { enabled = true }
rule "terraform_naming_convention"  { enabled = true }
