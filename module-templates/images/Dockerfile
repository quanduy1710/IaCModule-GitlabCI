# Toolbox image for the Terraform module CI/CD templates.
# Bakes in every tool the pipelines call, plus the shared configs/scripts so
# `include: project` only needs to ship YAML.
#
# Build & push (from repo root):
#   docker build -t $CI_REGISTRY/platform/gitlab-ci-iac-templates/toolbox:1.0.0 -f images/Dockerfile .
#   docker push  $CI_REGISTRY/platform/gitlab-ci-iac-templates/toolbox:1.0.0
FROM debian:bookworm-slim

ARG TERRAFORM_VERSION=1.9.5
ARG TERRAFORM_DOCS_VERSION=0.19.0
ARG GITLEAKS_VERSION=8.18.4
ARG NODE_MAJOR=20

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl git jq unzip xz-utils gnupg \
      python3 python3-pip python3-venv \
      ruby ruby-dev build-essential \
  && rm -rf /var/lib/apt/lists/*

# --- Node.js (for semantic-release) ---
RUN curl -fsSL https://deb.nodesource.com/setup_${NODE_MAJOR}.x | bash - \
  && apt-get install -y --no-install-recommends nodejs \
  && rm -rf /var/lib/apt/lists/*

# --- Terraform ---
RUN curl -fsSLo /tmp/tf.zip \
      "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip" \
  && unzip /tmp/tf.zip -d /usr/local/bin && rm /tmp/tf.zip

# --- terraform-docs ---
RUN curl -fsSLo /tmp/tfdocs.tar.gz \
      "https://github.com/terraform-docs/terraform-docs/releases/download/v${TERRAFORM_DOCS_VERSION}/terraform-docs-v${TERRAFORM_DOCS_VERSION}-linux-amd64.tar.gz" \
  && tar -xzf /tmp/tfdocs.tar.gz -C /usr/local/bin terraform-docs && rm /tmp/tfdocs.tar.gz

# --- gitleaks ---
RUN curl -fsSLo /tmp/gitleaks.tar.gz \
      "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz" \
  && tar -xzf /tmp/gitleaks.tar.gz -C /usr/local/bin gitleaks && rm /tmp/gitleaks.tar.gz

# --- checkov ---
RUN pip3 install --no-cache-dir --break-system-packages checkov

# --- danger-ruby ---
RUN gem install --no-document danger danger-gitlab

# --- semantic-release + plugins ---
RUN npm install -g \
      semantic-release \
      @semantic-release/commit-analyzer \
      @semantic-release/release-notes-generator \
      @semantic-release/changelog \
      @semantic-release/exec \
      @semantic-release/git \
      @semantic-release/gitlab \
      conventional-changelog-conventionalcommits

# --- bake in the shared configs + scripts ---
COPY config  /opt/ci/config
COPY scripts /opt/ci/scripts
RUN chmod +x /opt/ci/scripts/*.sh

WORKDIR /workspace
