#!/usr/bin/env bash
# Only invoked in a branch-restricted GitHub Environment. Detailed output stays in HCP.
set -euo pipefail
target=$1
operation=$2
[[ "$GITHUB_REF" == refs/heads/main ]] || exit 1
case "$GITHUB_EVENT_NAME:$target:$operation" in
  workflow_dispatch:prod:plan) args=(plan -input=false) ;;
  workflow_dispatch:prod:apply|workflow_dispatch:dev:apply|workflow_dispatch:qa:apply|push:dev:apply|push:qa:apply)
    args=(apply -input=false -auto-approve) ;;
  *) echo "::error::Unsupported Terraform operation"; exit 1 ;;
esac
: "${TF_CLOUD_ORGANIZATION:?Set the repository variable TF_CLOUD_ORGANIZATION}"
: "${TF_TOKEN_app_terraform_io:?Set TF_API_TOKEN in the GitHub Environment}"
if ! terraform -chdir="envs/$target" init -input=false -lockfile=readonly >/dev/null 2>&1; then
  echo "::error::Terraform init failed. Check the workspace, provider lockfile and environment token."
  exit 1
fi
if ! terraform -chdir="envs/$target" "${args[@]}" >/dev/null 2>&1; then
  echo "::error::Terraform $operation failed. Review the private mentroo-$target workspace in HCP Terraform."
  exit 1
fi
echo "Terraform $operation succeeded. Review mentroo-$target in HCP Terraform."
