<#
.SYNOPSIS
  One-command teardown of the lab so nothing keeps billing.
.EXAMPLE
  .\scripts\destroy.ps1                 # destroys the main stack only
  .\scripts\destroy.ps1 -IncludeState   # also deletes the remote-state resource group
#>
param(
    [switch]$IncludeState,
    [string]$StateResourceGroup = "rg-tfstate-secure-infra"
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$mainDir = Join-Path $repoRoot "infra\terraform"

Write-Host "==> Destroying main stack in $mainDir" -ForegroundColor Cyan
Push-Location $mainDir
try {
    if (-not (Test-Path "backend.hcl")) {
        throw "infra/terraform/backend.hcl is required to destroy resources stored in remote state. Copy backend.hcl.example to backend.hcl and fill in the bootstrap outputs, then rerun this script. Refusing to fall back to local state, because that would not destroy the remote-state resources."
    }
    terraform init -input=false -reconfigure "-backend-config=backend.hcl"
    terraform destroy -input=false -auto-approve
} finally {
    Pop-Location
}

if ($IncludeState) {
    Write-Host "==> Deleting remote-state resource group '$StateResourceGroup'" -ForegroundColor Yellow
    az group delete --name $StateResourceGroup --yes
}

Write-Host "==> Checking for leftover resource groups..." -ForegroundColor Cyan
az group list --query "[?starts_with(name, 'rg-secinfra') || starts_with(name, 'rg-tfstate')].{Name:name, State:properties.provisioningState}" -o table

Write-Host "Done. Verify in Azure Portal -> Cost Management that no resources remain." -ForegroundColor Green
