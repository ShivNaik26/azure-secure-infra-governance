<#
.SYNOPSIS
  Creates an Entra ID App Registration + Service Principal + GitHub federated credentials
  so GitHub Actions can log in to Azure with OIDC (no client secret stored in GitHub).

.EXAMPLE
  .\scripts\setup-oidc.ps1 -GitHubOrg "your-github-username" -GitHubRepo "azure-secure-infra-governance" -StateStorageAccount "sttfstateshiv001"
#>
param(
    [Parameter(Mandatory = $true)][string]$GitHubOrg,
    [Parameter(Mandatory = $true)][string]$GitHubRepo,
    [string]$AppName = "gh-azure-secure-infra-oidc",
    [string]$Branch = "main",
    [string]$EnvironmentName = "azure",
    [string]$StateResourceGroup = "rg-tfstate-secure-infra",
    [string]$StateStorageAccount = ""
)

$ErrorActionPreference = "Stop"

Write-Host "==> Checking Azure CLI login..." -ForegroundColor Cyan
$account = az account show --output json | ConvertFrom-Json
if (-not $account) { throw "Not logged in. Run 'az login' first." }
$subscriptionId = $account.id
$tenantId = $account.tenantId
Write-Host "    Subscription: $($account.name) ($subscriptionId)"

Write-Host "==> Creating App Registration '$AppName' (or reusing existing)..." -ForegroundColor Cyan
$appId = az ad app list --display-name $AppName --query "[0].appId" -o tsv
if (-not $appId) {
    $appId = az ad app create --display-name $AppName --sign-in-audience AzureADMyOrg --query appId -o tsv
}
Write-Host "    Client (app) ID: $appId"

$spId = az ad sp list --filter "appId eq '$appId'" --query "[0].id" -o tsv
if (-not $spId) {
    az ad sp create --id $appId --output none
    Start-Sleep -Seconds 15   # allow Entra ID replication
    $spId = az ad sp show --id $appId --query id -o tsv
}
Write-Host "    Service principal object ID: $spId"

function New-FederatedCredential {
    param([string]$Name, [string]$Subject, [string]$Description)
    $existing = az ad app federated-credential list --id $appId --query "[?name=='$Name'].name" -o tsv
    if ($existing) { Write-Host "    Federated credential '$Name' already exists"; return }
    $body = @{
        name        = $Name
        issuer      = "https://token.actions.githubusercontent.com"
        subject     = $Subject
        description = $Description
        audiences   = @("api://AzureADTokenExchange")
    } | ConvertTo-Json -Compress
    $tmp = New-TemporaryFile
    Set-Content -Path $tmp -Value $body -Encoding utf8
    az ad app federated-credential create --id $appId --parameters "@$tmp" --output none
    Remove-Item $tmp
    Write-Host "    Created federated credential '$Name' -> $Subject"
}

Write-Host "==> Creating federated credentials (trust GitHub OIDC tokens)..." -ForegroundColor Cyan
# Pull requests: plan job
New-FederatedCredential -Name "github-pull-request" -Subject "repo:$($GitHubOrg)/$($GitHubRepo):pull_request" -Description "GitHub Actions PR plans"
# Pushes to main branch
New-FederatedCredential -Name "github-branch-$Branch" -Subject "repo:$($GitHubOrg)/$($GitHubRepo):ref:refs/heads/$Branch" -Description "GitHub Actions on $Branch"
# Jobs that use 'environment: azure' present this subject instead
New-FederatedCredential -Name "github-env-$EnvironmentName" -Subject "repo:$($GitHubOrg)/$($GitHubRepo):environment:$EnvironmentName" -Description "GitHub Actions environment $EnvironmentName"

Write-Host "==> Assigning roles on the subscription..." -ForegroundColor Cyan
$scope = "/subscriptions/$subscriptionId"
# Lab bootstrap only. These three roles are granted on the whole subscription:
#   Contributor: create and manage the lab resources.
#   User Access Administrator: create the custom role and Key Vault role assignments.
#   Resource Policy Contributor: create the policy definitions and assignments.
# Subscription-wide Contributor is broad. It is not least privilege.
# The custom role DevOps VM & Network Operator is the narrower day-2 role, and it is scoped to the workload resource group.
foreach ($role in @("Contributor", "User Access Administrator", "Resource Policy Contributor")) {
    az role assignment create --assignee-object-id $spId --assignee-principal-type ServicePrincipal --role $role --scope $scope --output none 2>$null
    Write-Host "    $role -> subscription"
}

if ($StateStorageAccount) {
    $saScope = az storage account show --name $StateStorageAccount --resource-group $StateResourceGroup --query id -o tsv
    az role assignment create --assignee-object-id $spId --assignee-principal-type ServicePrincipal --role "Storage Blob Data Contributor" --scope $saScope --output none 2>$null
    Write-Host "    Storage Blob Data Contributor -> $StateStorageAccount (remote state via Entra ID)"
}

Write-Host ""
Write-Host "==> Add these to GitHub: Settings -> Secrets and variables -> Actions" -ForegroundColor Green
Write-Host "  Secrets:"
Write-Host "    AZURE_CLIENT_ID        = $appId"
Write-Host "    AZURE_TENANT_ID        = $tenantId"
Write-Host "    AZURE_SUBSCRIPTION_ID  = $subscriptionId"
Write-Host "  Variables:"
Write-Host "    AZURE_OIDC_CONFIGURED  = true"
Write-Host "    TFSTATE_RESOURCE_GROUP = $StateResourceGroup"
Write-Host "    TFSTATE_STORAGE_ACCOUNT= $StateStorageAccount"
Write-Host "    ALLOWED_SSH_CIDR       = <your-public-ip>/32"
Write-Host "    SSH_PUBLIC_KEY         = <contents of your .pub key>"
Write-Host '    ALERT_EMAILS_JSON      = ["you@example.com"]'
Write-Host ""
Write-Host "  Also create a GitHub Environment named '$EnvironmentName' (Settings -> Environments)."
Write-Host "  No client secret was created. Nothing secret needs to be stored in GitHub."
