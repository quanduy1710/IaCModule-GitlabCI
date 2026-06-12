# infra-live

Live infrastructure (consumer) repo. Each deployable **root folder** under
`environments/` maps to a TFE/HCP Terraform workspace via its `cloud {}` block,
and the CI pipeline drives the runs.

## Layout

```
infra-live/
├── .gitlab-ci.yml                       # includes the consumer CI templates
└── environments/
    └── dev/
        └── rds/                         # one deployable root = one TFE workspace
            ├── terraform.tf             # cloud {} block (org + workspace) + providers
            ├── main.tf                  # consumes the tf-aws-rds module
            ├── variables.tf
            ├── outputs.tf
            └── dev.auto.tfvars          # non-secret inputs
```

## Pipeline

**MR → main (speculative):**
detect changed roots → MR validation (Danger) → secret scan (gitleaks) →
`terraform fmt` (autocommit) → tflint → **speculative `terraform plan`** per
changed root (TFE runs cost estimation + Sentinel) → change summary committed +
posted to the MR.

**Push to main (apply):**
detect changed roots → **standard `terraform plan -out`** (saved) → **manual
approval** → `terraform apply <saved plan>`.

## Prerequisites

1. A TFE/HCP Terraform **workspace** per root folder (e.g. `dev-rds`), set to the
   **CLI-driven** workflow, with cost estimation + Sentinel enabled as desired.
2. AWS credentials configured as **workspace environment variables** in TFE.
3. The `tf-aws-rds` module published to your registry (the `module` block source).
4. CI/CD variables on this repo: `CI_BOT_TOKEN`, `TFE_TOKEN` (see `.gitlab-ci.yml`).

## Adding a new stack

Create `environments/<env>/<stack>/` with a `terraform.tf` containing a `cloud {}`
block naming a new workspace. The pipeline auto-detects it on the next MR that
touches that folder — no pipeline changes needed.
