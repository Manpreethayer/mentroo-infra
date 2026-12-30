#!/usr/bin/env bash
# Local and CI checks. Never call a provider, even when credentials are present.
set -euo pipefail
cd "$(dirname "$0")/.."
check_mode() {
  [[ $(TF_ENVIRONMENTS="$1" bash scripts/targets.sh) == "mode=$2" ]]
}
check_mode '' validate
check_mode ' [ "prod" ] ' direct
check_mode '["dev"]' dev
check_mode '["dev","qa"]' qa
check_mode '["dev","qa","prod"]' staged
for bad in '["prod","dev"]' '["qa"]' '["prod","prod"]' '[] ["prod"]' 'prod' 'null'; do
  if TF_ENVIRONMENTS="$bad" bash scripts/targets.sh >/dev/null 2>&1; then exit 1; fi
done

# Fail the test if even a failed command's output appears in a public log.
terraform() {
  echo private-output
  echo private-diagnostic >&2
  [[ "$1" == "-chdir=envs/$EXPECTED" ]] || return 1
  case "$2" in
    init) [[ "$*" == *'-lockfile=readonly'* ]] ;;
    plan) [[ "$ACTION" == plan && "$*" != *auto-approve* ]] ;;
    apply) [[ "$ACTION" == apply && "$*" == *'-auto-approve'* && "$FAIL" == no ]] ;;
    *) return 1 ;;
  esac
}
export -f terraform
export TF_CLOUD_ORGANIZATION=test TF_TOKEN_app_terraform_io=mock
check_run() {
  local result=0 output
  output=$(GITHUB_EVENT_NAME="$1" GITHUB_REF="refs/heads/$2" EXPECTED="$3" ACTION="$4" FAIL="${6:-no}" \
    bash scripts/terraform-run.sh "$3" "$4" 2>&1) || result=$?
  [[ "$result" == "$5" && "$output" != *private-* ]]
}
check_run workflow_dispatch main prod plan 0
check_run workflow_dispatch main prod apply 0
check_run workflow_dispatch main prod apply 1 yes
check_run push main prod apply 1
check_run pull_request main prod apply 1
check_run workflow_dispatch topic prod apply 1
check_run workflow_dispatch main prod destroy 1
check_run push main dev apply 0
check_run push main qa apply 0
echo "Terraform workflow checks passed."
