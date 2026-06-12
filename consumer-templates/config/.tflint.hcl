# tflint config — variable/input validation for live-infra roots.
config {
  call_module_type = "all"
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
