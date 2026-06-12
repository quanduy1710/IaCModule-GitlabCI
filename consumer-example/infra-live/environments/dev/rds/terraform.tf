terraform {
  required_version = ">= 1.6"

  # TFE / HCP Terraform workspace for this root. The pipeline detects this
  # `cloud {}` block to identify a deployable root folder.
  cloud {
    organization = "my-org"

    workspaces {
      name = "dev-rds"
    }
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}
