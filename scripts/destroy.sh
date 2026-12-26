#!/usr/bin/env bash
# One-command teardown of the lab so nothing keeps billing.
# Usage:
#   ./scripts/destroy.sh                 # destroys the main stack only
#   ./scripts/destroy.sh --include-state # also deletes the remote-state resource group
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAIN_DIR="${REPO_ROOT}/infra/terraform"
STATE_RG="${STATE_RG:-rg-tfstate-secure-infra}"

echo "==> Destroying main stack in ${MAIN_DIR}"
cd "${MAIN_DIR}"
if [[ -f backend.hcl ]]; then
  terraform init -input=false -reconfigure -backend-config="backend.hcl"
else
  terraform init -input=false -reconfigure -backend=false
fi
terraform destroy -input=false -auto-approve

if [[ "${1:-}" == "--include-state" ]]; then
  echo "==> Deleting remote-state resource group '${STATE_RG}'"
  az group delete --name "${STATE_RG}" --yes
fi

echo "==> Checking for leftover resource groups..."
az group list --query "[?starts_with(name, 'rg-secinfra') || starts_with(name, 'rg-tfstate')].{Name:name, State:properties.provisioningState}" -o table

echo "Done. Verify in Azure Portal -> Cost Management that no resources remain."
