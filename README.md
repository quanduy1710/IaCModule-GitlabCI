# GitLab CI/CD templates for IaC Terraform modules

Central CI/CD templates implementing the **Module Build & Release Pipeline**:
two pipelines selected by `workflow:rules`, consumed by every module repo with a
small `include: project`. No custom Docker image required.

```
ci-mr-opened   (MR targeting main)              ci-main-release (push to main)
┌─────────────────────────────────────┐        ┌──────────────────────────────────┐
│ validate │ mr:validation (Danger)   │        │ release │ release:semantic        │
│          │ mr:sensitive-data (gitleaks)       │         │ (changelog + semver bump)│
│          │ tf:fmt (autocommit)      │  merge  │ publish │ publish:gitlab  (default)│
│ scan     │ tf:static-check (checkov)│ ──────▶ │         │   ── or ──               │
│          │ tf:remote-module-check   │        │         │ publish:tfe              │
│ docs     │ docs:generate (tf-docs)  │        └──────────────────────────────────┘
└─────────────────────────────────────┘
```

---

## Contents

- [Repo layout](#repo-layout)
- [How it works](#how-it-works)
- [Prerequisites](#prerequisites)
- [Setup — Part A: the templates repo (one-time)](#setup--part-a-the-templates-repo-one-time)
- [Setup — Part B: each module repo](#setup--part-b-each-module-repo)
- [CI/CD variables reference](#cicd-variables-reference)
- [Tokens & permissions](#tokens--permissions)
- [Choosing a module registry](#choosing-a-module-registry)
- [Day-to-day developer workflow](#day-to-day-developer-workflow)
- [Conventional commits cheat sheet](#conventional-commits-cheat-sheet)
- [Troubleshooting](#troubleshooting)
- [Design notes & assumptions](#design-notes--assumptions)

---

## Repo layout

```
module-templates/                  # ← becomes the central templates repo (its CONTENTS are the repo root)
├── templates/
│   ├── module.gitlab-ci.yml        # entrypoint consumers include (vars + workflow + bootstrap anchors)
│   ├── ci-mr-opened.yml            # MR pipeline jobs
│   └── ci-main-release.yml         # release/publish jobs
├── config/                         # cloned to /tmp at runtime by each job
│   ├── Dangerfile                  # MR rules (title/desc/size/commits/branch-flow)
│   ├── gitleaks.toml               # secret scan config
│   ├── checkov.module.yaml         # static scan config
│   ├── checkov.remote.yaml         # consumer-usage scan config
│   ├── module-policies/            # custom checkov policies (mandatory tags, ...)
│   ├── .terraform-docs.yml         # README table injection
│   └── .releaserc.json             # semantic-release config
├── scripts/                        # cloned to /tmp at runtime by each job
│   ├── lib.sh
│   ├── gitleaks-scan.sh
│   ├── tf-fmt-autocommit.sh
│   ├── docs-generate.sh
│   ├── remote-module-check.sh
│   ├── tfe-publish.sh              # publish to TFE/TFC private registry
│   └── gitlab-publish.sh           # publish to GitLab module registry
└── images/Dockerfile               # OPTIONAL prebuilt toolbox image (not required)

consumer-example/tf-aws-rds/        # a complete, working sample MODULE repo
├── rds.tf  sng.tf  variables.tf  outputs.tf  versions.tf
├── README.md                       # has <!-- BEGIN/END_TF_DOCS --> markers
├── .gitlab-ci.yml                  # the include + per-repo overrides
└── examples/basic/                 # consumer usage scanned by tf:remote-module-check
```

> The `module-templates/` folder name is just staging here. When you create the
> GitLab project, push the **contents** of `module-templates/` to the repo root,
> so the repo has `templates/`, `config/`, `scripts/` at its top level.

---

## How it works

`include: project` pulls only **YAML** — not the Dangerfile, scripts, or checkov
configs. So each job runs on the **public image of its tool**, and a shared
`.ci_bootstrap` `before_script` (in `templates/module.gitlab-ci.yml`):

1. installs base utils (`bash git jq curl tar`) portably (apk or apt-get), then
2. **clones this templates repo into `/tmp/ci-templates`** (outside the project
   dir, so shared files are never picked up by scans),

after which jobs call `${CI_TEMPLATES_DIR}/scripts/*.sh` and `/config/*`.

| Job(s) | Public image | Installed at runtime |
|---|---|---|
| `mr:validation` | `ruby:3.3` | danger, danger-gitlab (cached + pinned) |
| `mr:sensitive-data` | `zricethezav/gitleaks` | — |
| `tf:fmt`, `docs:generate` | `hashicorp/terraform:1.9.5` | terraform-docs (docs only) |
| `tf:static-check`, `tf:remote-module-check` | `bridgecrew/checkov` | terraform-docs (remote only) |
| `release:semantic` | `node:22` | semantic-release + plugins (npm cache) |
| `publish:tfe` / `publish:gitlab` | `hashicorp/terraform:1.9.5` | — |

Any config can be overridden per repo by committing a local copy (`.gitleaks.toml`,
`.terraform-docs.yml`, `.releaserc.json`) — scripts prefer the repo-local file.

> **Optional speed-up:** build `images/Dockerfile` once, push it, and point every
> `*_IMAGE` variable at it to skip the per-run tool installs.

---

## Prerequisites

- **GitLab** 16.8+ (SaaS or self-managed) with CI/CD enabled and a runner that can
  run Docker images. Jobs are untagged by default (gitlab.com shared runners pick
  them up); if your runners require tags, set `default: tags: [...]` in your repo.
- A **group** to hold the templates repo and the module repos (e.g. `platform/`).
- Permission to create **Project/Group Access Tokens** and set **CI/CD variables**.
- If publishing to TFE/TFC: an org + an API token with manage-modules.

---

## Setup — Part A: the templates repo (one-time)

1. **Create the project** `platform/gitlab-ci-iac-templates` and push the contents
   of `module-templates/` to its root:
   ```bash
   cd module-templates
   git init && git add . && git commit -m "feat: initial module CI/CD templates"
   git remote add origin git@gitlab.example.com:platform/gitlab-ci-iac-templates.git
   git push -u origin main
   git tag v1.0.0 && git push origin v1.0.0      # consumers pin this tag
   ```
2. **Allow consumer projects to read it via the job token.** In the templates
   project → **Settings → CI/CD → Token Access** → add each consumer project (or
   the parent group) to the **allowlist**. This lets `CI_JOB_TOKEN` clone the
   templates repo at runtime. *(Alternative: skip this and set `CI_TEMPLATES_TOKEN`
   to a PAT in each consumer — see below.)*
3. *(Optional)* **Build the toolbox image** and repoint the `*_IMAGE` vars:
   ```bash
   docker build -t $CI_REGISTRY/platform/gitlab-ci-iac-templates/toolbox:1.0.0 -f images/Dockerfile .
   docker push  $CI_REGISTRY/platform/gitlab-ci-iac-templates/toolbox:1.0.0
   ```

When you change templates later, push a new tag (e.g. `v1.1.0`) and bump the
consumers' `ref:` + `CI_TEMPLATES_REF` together.

---

## Setup — Part B: each module repo

1. **Name the repo** `tf-<system>-<name>` (e.g. `tf-aws-rds`). The publish job
   derives module identity from this (`system=aws`, `name=rds`); override with
   `TF_MODULE_SYSTEM` / `TF_MODULE_NAME` if your naming differs.
2. **Add `.gitlab-ci.yml`** (copy from `consumer-example/tf-aws-rds/.gitlab-ci.yml`):
   ```yaml
   include:
     - project: 'platform/gitlab-ci-iac-templates'
       ref: v1.0.0
       file: '/templates/module.gitlab-ci.yml'

   variables:
     CI_TEMPLATES_REF: "v1.0.0"     # keep equal to the ref above
     MODULE_REGISTRY: "gitlab"      # or "tfe"
   ```
3. **Add the README markers** so `docs:generate` can inject the inputs/outputs
   table:
   ```markdown
   <!-- BEGIN_TF_DOCS -->
   <!-- END_TF_DOCS -->
   ```
4. **Set CI/CD variables** (Settings → CI/CD → Variables) — see the
   [reference below](#cicd-variables-reference). At minimum: `CI_BOT_TOKEN`.
5. **Protect `main`** and allow the bot token to push to it (release commits the
   changelog + tag) — see [Tokens & permissions](#tokens--permissions).
6. **Add an `examples/` dir** (see the sample) so `tf:remote-module-check` can scan
   real consumer usage. Optional but recommended.

---

## CI/CD variables reference

### Pipeline variables (have defaults — override only if needed)

Set in the consumer `.gitlab-ci.yml` under `variables:`, or as CI/CD variables.

| Variable | Default | Purpose |
|---|---|---|
| `CI_TEMPLATES_PATH` | `platform/gitlab-ci-iac-templates` | Project path of the templates repo to clone at runtime. |
| `CI_TEMPLATES_REF` | `v1.0.0` | Tag/branch to clone. **Keep equal to the include `ref:`.** |
| `CI_TEMPLATES_DIR` | `/tmp/ci-templates` | Where the templates repo is cloned (outside the project tree). |
| `CI_TEMPLATES_TOKEN` | `$CI_JOB_TOKEN` | Token used to clone templates. Set to a PAT if the job token isn't allowlisted. |
| `MODULE_REGISTRY` | `gitlab` | `gitlab` → `publish:gitlab`; `tfe` → `publish:tfe`. |
| `TFE_HOST` | `https://app.terraform.io` | TFE/TFC base URL (only used when `MODULE_REGISTRY=tfe`). |
| `DANGER_IMAGE` | `ruby:3.3` | Image for MR validation. |
| `GITLEAKS_IMAGE` | `zricethezav/gitleaks:v8.30.1` | Image for secret scanning. |
| `TERRAFORM_IMAGE` | `hashicorp/terraform:1.9.5` | Image for fmt/docs/publish. |
| `CHECKOV_IMAGE` | `bridgecrew/checkov:3.3.1` | Image for static/remote checks. |
| `NODE_IMAGE` | `node:22` | Image for semantic-release. |
| `TERRAFORM_DOCS_VERSION` | `0.19.0` | terraform-docs version installed at runtime. |
| `DANGER_VERSION` | `9.5.3` | danger gem version installed at runtime. |
| `DANGER_GITLAB_VERSION` | `10.0.0` | danger-gitlab gem version installed at runtime. |
| `MR_MAX_CHANGED_LINES` | `400` | Danger: hard-fail above this many changed lines. |
| `MR_WARN_CHANGED_LINES` | `200` | Danger: warn above this. |
| `MR_MAX_COMMITS` | `20` | Danger: hard-fail above this many commits. |
| `MR_MAX_CHANGED_FILES` | `40` | Danger: warn above this many files. |
| `TF_MODULE_SYSTEM` | *(derived)* | Override the `system`/provider segment (else from repo name). |
| `TF_MODULE_NAME` | *(derived)* | Override the module name segment (else from repo name). |

### Secrets / credentials (set as **masked + protected** CI/CD variables)

| Variable | Required? | Purpose |
|---|---|---|
| `CI_BOT_TOKEN` | **Yes** | Project/Group Access Token. Used by Danger (read/comment MR), `tf:fmt` + `docs:generate` (push to MR branch), and `release:semantic` (push changelog/tag, create GitLab Release). Scopes: `api`, `write_repository`. Role: **Maintainer** (needs to push to protected `main`). |
| `TFE_TOKEN` | If `tfe` | TFE/TFC API token with manage-modules on the org. |
| `TFE_ORG` | If `tfe` | TFE/TFC organization name. |
| `CI_TEMPLATES_TOKEN` | Optional | PAT to clone the templates repo when the job token isn't allowlisted. Falls back to `$CI_JOB_TOKEN`. |
| `BC_API_KEY` | Optional | Prisma Cloud/Bridgecrew key — enables checkov **severity** gating (HIGH/CRITICAL/MEDIUM). Without it, gate by check ID. |
| `CI_BOT_USERNAME` | Optional | Bot login used to detect bot commits (default `gitlab-ci-bot`). |
| `CI_BOT_NAME` | Optional | Git author name for bot commits (default `gitlab-ci-bot`). |
| `CI_BOT_EMAIL` | Optional | Git author email for bot commits (default `ci-bot@noreply.local`). |

> The publish job to the **GitLab** registry needs **no extra secret** — it uses
> the built-in `CI_JOB_TOKEN`.

---

## Tokens & permissions

**`CI_BOT_TOKEN`** is the one token everything hinges on. Create it under the
module repo (or group) → **Settings → Access Tokens**:

- Role: **Maintainer** (so it can push to a protected `main` during release).
- Scopes: `api`, `write_repository`.
- Copy the value into a **masked, protected** CI/CD variable named `CI_BOT_TOKEN`.

**Protected branch `main`:** Settings → Repository → Protected branches. Ensure the
bot can push — either set *Allowed to push* to include Maintainers, or add the
token's bot user explicitly. semantic-release pushes the `chore(release): …`
commit and the version tag to `main`.

**Job-token clone access:** the runtime clone of the templates repo uses
`CI_JOB_TOKEN`. On GitLab 16+ this is denied unless the templates project
allowlists the consumer (Part A, step 2). If you can't change that, set
`CI_TEMPLATES_TOKEN` to a read-capable PAT in the consumer instead.

**No-loop autocommits:** `tf:fmt` and `docs:generate` push with `-o ci.skip` and a
`[skip ci]` message, so bot commits don't retrigger pipelines.

---

## Choosing a module registry

Set `MODULE_REGISTRY` in the consumer `.gitlab-ci.yml`.

**`gitlab` (default)** — publishes to *this project's* GitLab Terraform Module
Registry via `CI_JOB_TOKEN`. Nothing else to configure. Consume it as:

```hcl
module "rds" {
  source  = "gitlab.example.com/<root-namespace>/rds/aws"
  version = "~> 1.0"
}
```

**`tfe`** — publishes to a TFE/TFC private registry via the Registry Modules API
(no-VCS/tarball flow: ensure module → create version → upload). Requires
`TFE_TOKEN`, `TFE_ORG`, and `TFE_HOST`. Consume it as:

```hcl
module "rds" {
  source  = "app.terraform.io/<org>/rds/aws"
  version = "~> 1.0"
}
```

Either way the published **version** is the tag semantic-release computed, and the
module **name/system** come from the repo name `tf-<system>-<name>`.

---

## Day-to-day developer workflow

1. Branch from `main`: `git switch -c feat/multi-az`.
2. Commit using **Conventional Commits** (this drives the version bump).
3. Open an MR **into `main`** → the `ci-mr-opened` pipeline runs:
   - Danger validates the MR; gitleaks scans for secrets.
   - `tf:fmt` and `docs:generate` may push fixup commits back to your branch
     (pull them before pushing again).
   - checkov gates security; the remote check validates the consumer contract.
4. Get the MR reviewed and **merge**.
5. The push to `main` triggers `ci-main-release`:
   - `release:semantic` computes the next version, updates `CHANGELOG.md`, tags,
     and cuts a GitLab Release.
   - `publish:gitlab` (or `publish:tfe`) publishes that version. If no
     release-worthy commits landed, publish is skipped.

---

## Conventional commits cheat sheet

semantic-release reads commit messages on `main` to decide the bump:

| Commit prefix | Example | Release |
|---|---|---|
| `fix:` | `fix: correct backup window` | **patch** (1.2.3 → 1.2.4) |
| `feat:` | `feat: add multi-az support` | **minor** (1.2.3 → 1.3.0) |
| `feat!:` / `BREAKING CHANGE:` footer | `feat!: rename var subnet_ids` | **major** (1.2.3 → 2.0.0) |
| `docs:` `chore:` `style:` `refactor:` `test:` `ci:` | `docs: clarify usage` | none |

Squash-merge with a conventional MR title, or ensure commits follow the format.

---

## Troubleshooting

| Symptom | Likely cause / fix |
|---|---|
| Pipeline doesn't start on an MR | MR must target `main` (workflow rule). Check `CI_PIPELINE_SOURCE` / target branch. |
| `fatal: could not read Username` during clone of templates | Job token not allowlisted. Do Part A step 2, or set `CI_TEMPLATES_TOKEN` to a PAT. |
| `tf:fmt`/`docs:generate` fail to push | `CI_BOT_TOKEN` missing/insufficient, or branch protection blocks it. Needs `write_repository` + push rights. |
| `release:semantic` can't push to `main` | Token isn't allowed to push to protected `main`. Use Maintainer role / adjust protected-branch push rules. |
| No version bump / publish skipped | No `feat:`/`fix:`/breaking commits since last tag — nothing to release. |
| checkov doesn't fail on HIGH/CRITICAL | OSS checkov lacks severities without `BC_API_KEY`. Add the key, or gate by check IDs in `checkov.module.yaml`. |
| `docs:generate` errors "missing markers" | Add `<!-- BEGIN_TF_DOCS -->` / `<!-- END_TF_DOCS -->` to README.md. |
| `tf:remote-module-check` skips the scan | No `examples/` dir. Add one (see the sample). |
| checkov image install fails (no apk/apt) | The image isn't alpine/debian. Override `CHECKOV_IMAGE`, or build the toolbox image. |

---

## Design notes & assumptions

- **Branch flow:** MR pipelines run only for MRs **targeting `main`**. The Danger
  `hotfix/* → non-main` block is therefore unreachable via CI — enforce that with
  protected branches / push rules. The check is kept as defense-in-depth.
- **checkov severities:** `--hard-fail-on HIGH,CRITICAL` / `--soft-fail-on MEDIUM`
  needs severity metadata (OSS checkov only has it with `BC_API_KEY`).
- **"Remote module check"** = validating the module *as a consumer uses it*: runs
  `terraform init/validate` (when terraform is present) + checkov against
  `examples/`, and enforces the input/output/default contract via
  `terraform-docs json` + jq (rules not expressible as checkov resource policies).
- **Publish identity:** derived from repo name `tf-<system>-<name>`
  (`tf-aws-rds` → system=aws, name=rds), overridable via `TF_MODULE_*`.
- **Versioning:** keep the include `ref:` and `CI_TEMPLATES_REF` in sync when
  cutting a new templates version (and the optional toolbox image tag).

---

## Consumer (live-infra) pipeline

A second, separate templates set drives **infrastructure provisioning** via TFE/
HCP Terraform runs. It lives in `consumer-templates/` (its own repo,
`platform/gitlab-ci-iac-consumer-templates`) with a sample consumer in
`consumer-example/infra-live/`.

```
ci-mr-opened (MR → main)                         ci-main-apply (push to main)
┌───────────────────────────────────────┐       ┌────────────────────────────────┐
│ detect  │ changed-folder detection     │       │ detect │ changed-folder detection│
│ validate│ Danger | gitleaks | fmt | tflint      │ plan   │ standard plan (saved)   │
│ plan    │ SPECULATIVE plan (TFE):       │ merge │        │  + cost + Sentinel       │
│         │  plan + cost + Sentinel       │ ────▶ │ apply  │ MANUAL approval → apply │
│ summary │ commit + comment recap to MR  │       └────────────────────────────────┘
└───────────────────────────────────────┘
```

Key mechanics:
- **TFE integration via the Terraform CLI `cloud {}` backend.** Each deployable
  root folder names its workspace in a `cloud {}` block; the pipeline auto-detects
  those folders from the diff (`scripts/detect-changed-dirs.sh`).
- **Speculative plan on MR** = `terraform plan` (no `-out`) → a TFE speculative run
  that never locks state or applies, with cost estimation + Sentinel run by TFE.
- **Manual apply on main** = `terraform plan -out` (saved plan) → manual GitLab job
  → `terraform apply <saved plan>`, so approval applies exactly what was reviewed.
- **Variable/input validation** uses tflint (`config/.tflint.hcl`); MR validation,
  gitleaks, and fmt-autocommit mirror the module pipeline.

Required CI/CD variables on a consumer repo: `CI_BOT_TOKEN` (Maintainer) and
`TFE_TOKEN`. Each root folder needs a TFE workspace (CLI-driven workflow) with AWS
creds as workspace env vars. See `consumer-example/infra-live/README.md`.

## Not included yet

Environment promotion (dev→staging→prod gating) and scheduled drift detection are
natural follow-ons to the consumer pipeline — ask and I'll add them.
