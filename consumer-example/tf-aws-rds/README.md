# tf-aws-rds

Reusable Terraform module that provisions an AWS RDS instance and its subnet
group, with secure defaults (encryption at rest, IAM auth, deletion protection,
managed master password, no public access).

## Usage

```hcl
module "rds" {
  # Published to the GitLab Terraform Module Registry (MODULE_REGISTRY=gitlab).
  # Replace <namespace> with your project's root namespace.
  source  = "gitlab.example.com/<namespace>/rds/aws"
  version = "~> 1.0"

  identifier = "orders-db"
  username   = "appuser"
  subnet_ids = var.private_subnet_ids

  tags = {
    Environment = "prod"
    Owner       = "platform"
  }
}
```

> If you publish to TFE/TFC instead (`MODULE_REGISTRY=tfe`), the source is
> `app.terraform.io/<org>/rds/aws`.

## Examples

- [`examples/basic`](examples/basic) — minimal usage. This directory is what the
  `tf:remote-module-check` job scans to validate the module as a consumer uses it.

## Repo layout

```
tf-aws-rds/
├── rds.tf            # aws_db_instance
├── sng.tf            # aws_db_subnet_group
├── variables.tf      # inputs (all documented; sensitive inputs have no defaults)
├── outputs.tf        # outputs (all documented)
├── versions.tf       # terraform + provider constraints
├── README.md         # this file (table below is auto-generated)
├── .gitlab-ci.yml    # includes the central CI templates
└── examples/basic/   # consumer usage
```

<!-- The docs:generate job keeps the table below in sync. Do not edit by hand. -->
<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
