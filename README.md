# azure-secure-infra-governance

**Secure Multi-Tier Azure Infrastructure with Identity Governance & CI/CD**

A resume-ready, free-tier-friendly Azure lab built with Terraform and deployed through GitHub Actions using OpenID Connect (OIDC), so no Azure client secret is stored anywhere.

Author: **Shivaprasad Naik** (AZ-104 certified, Junior DevOps Engineer)

---

## What this project proves

| Skill | Where it is implemented |
| --- | --- |
| Microsoft Entra ID: managed identity, app registration, federated credentials | `modules/identity_governance`, `scripts/setup-oidc.ps1` |
| Azure RBAC: custom least-privilege role, Key Vault RBAC | `modules/identity_governance`, `modules/compute_secrets` |
| Azure Policy guardrails | `modules/identity_governance`, `policies/` |
| VNet, subnets, NSGs | `modules/networking` |
| Linux VM (Ubuntu 22.04, B1s, SSH keys only, cloud-init) | `modules/compute_secrets` |
| Key Vault with RBAC authorization | `modules/compute_secrets` |
| Terraform modules + remote state in Azure Storage | `infra/bootstrap`, `infra/terraform` |
| GitHub Actions OIDC CI/CD | `.github/workflows/terraform-ci.yml` |
| Azure Monitor (Log Analytics) + Budget alerts | `modules/monitoring_budget` |

## Architecture

```mermaid
flowchart TB
    subgraph GH["GitHub"]
        DEV["Developer push / PR"] --> CI["GitHub Actions<br/>gitleaks, fmt, validate, Trivy"]
        CI --> OIDC["OIDC token<br/>id-token: write"]
    end

    OIDC -- "federated credential<br/>(no client secret)" --> ENTRA["Microsoft Entra ID<br/>App Registration + Service Principal"]
    ENTRA -- "RBAC" --> ARM["Azure Resource Manager"]

    subgraph SUB["Azure Subscription"]
        subgraph STATE["rg-tfstate-secure-infra"]
            SA["Storage Account<br/>Standard_LRS, TLS 1.2<br/>private container: tfstate"]
        end

        subgraph RG["rg-secinfra-lab"]
            POL["Azure Policy<br/>1. Require Environment + CostCenter tags<br/>2. Deny public blob access<br/>3. Allowed VM SKUs B1s/B1ls/B2s"]
            ROLE["Custom RBAC role<br/>DevOps VM & Network Operator"]
            UAMI["User-assigned<br/>Managed Identity"]

            subgraph VNET["VNet 10.0.0.0/16"]
                subgraph WEB["web-public-subnet 10.0.1.0/24<br/>NSG: SSH from admin IP only, HTTP 80"]
                    PIP["Standard Public IP"] --> NIC["NIC"] --> VM["Ubuntu 22.04 VM<br/>Standard_B1s<br/>Nginx + FastAPI /health"]
                end
                subgraph APP["app-private-subnet 10.0.2.0/24<br/>NSG: only 8080 from web subnet,<br/>deny internet inbound"]
                    FUTURE["Reserved for app tier"]
                end
            end

            KV["Key Vault<br/>RBAC authorization<br/>secret: app-banner"]
            LOG["Log Analytics<br/>daily cap 0.1 GB"]
            BUD["Budget<br/>50% / 80% email alerts"]
        end
    end

    ARM --> RG
    ARM -. "Terraform state + blob lease lock" .-> SA
    VM -- "attached identity" --> UAMI
    UAMI -- "Key Vault Secrets User" --> KV
    POL -. governs .-> RG
```

## Repository layout

```
azure-secure-infra-governance/
├── .github/workflows/terraform-ci.yml   # lint/scan, PR plan, manual apply/destroy via OIDC
├── infra/
│   ├── bootstrap/                       # state resource group + storage account + tfstate container
│   │   ├── main.tf  variables.tf  outputs.tf  versions.tf  terraform.tfvars.example
│   └── terraform/                       # main modular stack
│       ├── main.tf  providers.tf  variables.tf  outputs.tf  versions.tf
│       ├── terraform.tfvars.example  backend.hcl.example
│       └── modules/
│           ├── identity_governance/     # UAMI, custom role, KV role assignment, 3 policies
│           ├── networking/              # VNet, 2 subnets, NSGs, public IP, NIC
│           ├── compute_secrets/         # Ubuntu B1s VM, cloud-init, Key Vault + secret
│           └── monitoring_budget/       # Log Analytics (0.1 GB/day), RG budget
├── policies/                            # reference JSON of the 3 Azure Policies + explanation
├── scripts/
│   ├── setup-oidc.ps1                   # Entra app registration + federated credentials
│   ├── destroy.ps1                      # one-command teardown (Windows)
│   └── destroy.sh                       # one-command teardown (Linux/macOS/Git Bash)
├── docs/INTERVIEW_QA.md                 # 10 interview questions grounded in this repo
├── .gitignore
└── README.md
```

## AWS to Azure concept map

| AWS | Azure | In this project |
| --- | --- | --- |
| IAM users, roles, policies | Microsoft Entra ID + Azure RBAC | Custom role `DevOps VM & Network Operator`, role assignments |
| IAM role for EC2 / instance profile | Managed Identity (system- or user-assigned) | User-assigned identity on the VM reads Key Vault |
| IAM OIDC identity provider for GitHub | Entra ID App Registration + federated credential | `scripts/setup-oidc.ps1`, `azure/login@v2` |
| VPC | Virtual Network (VNet) | `10.0.0.0/16` |
| Security Group (stateful, ENI level) | Network Security Group (stateful, subnet **or** NIC level) | Web and app NSGs |
| Network ACL (stateless, subnet level) | No direct equivalent; NSG on subnet is the closest | Subnet-level NSG associations |
| EC2 | Azure Virtual Machine | Ubuntu 22.04 `Standard_B1s` |
| EC2 user data | cloud-init / custom_data | `cloud-init.yaml` installs Nginx + FastAPI |
| Key pair | SSH public key on the VM | `admin_ssh_key`, password auth disabled |
| Secrets Manager / SSM Parameter Store | Azure Key Vault | `app-banner` secret, RBAC model |
| AWS Organizations SCP / AWS Config rules | Azure Policy | Required tags, deny public blobs, allowed VM SKUs |
| CloudWatch Logs / Metrics | Azure Monitor + Log Analytics workspace | Workspace with 0.1 GB daily cap |
| AWS Budgets | Azure Cost Management Budgets | Resource group budget, 50% and 80% alerts |
| S3 backend + DynamoDB lock | Azure Storage backend + blob lease lock | `infra/bootstrap`, `backend "azurerm"` |
| CloudFormation | ARM templates / Bicep | (Terraform used here, same as on AWS) |

## Free Tier cost-safety checklist

- [ ] Use the **Azure free account** (or an existing subscription) and note the Subscription ID.
- [ ] VM size stays `Standard_B1s` (750 hours/month free for 12 months on a new free account). The Azure Policy denies larger SKUs.
- [ ] OS disk is `Standard_LRS`, 30 GB (within the free managed-disk allowance).
- [ ] No paid extras: no Bastion, Application Gateway, NAT Gateway, Firewall, or private endpoints.
- [ ] Log Analytics daily cap is `0.1` GB.
- [ ] Budget created with 50% and 80% email alerts. Budget alerts notify; they do **not** stop resources.
- [ ] SSH is limited to your own IP (`/32`).
- [ ] After the demo, run `scripts/destroy.ps1` and confirm the resource groups are gone.
- [ ] Standard public IP addresses and storage are low cost but not always free. Destroying the lab is the only guarantee of zero cost.

> Prices and free allowances change. Check the Azure pricing calculator and your Cost Management page.

## Step-by-step deployment (Windows PowerShell)

### 0. Prerequisites

```powershell
git --version
az --version
terraform -version
# If missing:
winget install -e --id Microsoft.AzureCLI
winget install -e --id Hashicorp.Terraform
winget install -e --id Git.Git
```
Close and reopen PowerShell after installing.

### 1. Log in and pick the subscription

```powershell
az login
az account show --output table
$SUB = az account show --query id -o tsv
echo $SUB
```

### 2. Create an SSH key (skip if you already have one)

```powershell
ssh-keygen -t ed25519 -f $HOME\.ssh\azure_lab -N '""'
Get-Content $HOME\.ssh\azure_lab.pub
```

### 3. Find your public IP

```powershell
(Invoke-RestMethod https://api.ipify.org) + "/32"
```

### 4. Bootstrap remote state

```powershell
cd infra\bootstrap
Copy-Item terraform.tfvars.example terraform.tfvars
notepad terraform.tfvars   # set subscription_id and a globally unique storage_account_name
terraform init
terraform plan
terraform apply
terraform output backend_hcl
```

Give your own user data-plane access to the state storage (needed because the backend uses Entra ID auth):

```powershell
$ME = az ad signed-in-user show --query id -o tsv
$SA = az storage account show --name <your-state-storage-account> --resource-group rg-tfstate-secure-infra --query id -o tsv
az role assignment create --assignee-object-id $ME --assignee-principal-type User --role "Storage Blob Data Contributor" --scope $SA
```
Role assignments can take a few minutes to apply.

### 5. Configure the main stack

```powershell
cd ..\terraform
Copy-Item backend.hcl.example backend.hcl
notepad backend.hcl          # paste the backend_hcl output from step 4
Copy-Item terraform.tfvars.example terraform.tfvars
notepad terraform.tfvars     # subscription_id, allowed_ssh_cidr = your IP/32, ssh_public_key, alert_emails
```

### 6. Deploy

```powershell
terraform init -backend-config="backend.hcl"
terraform fmt -check -recursive
terraform validate
terraform plan -out tfplan
terraform apply tfplan
terraform output
```

Open the `web_url` output in a browser. Cloud-init needs about 2 to 4 minutes after apply finishes. You should see the hostname, the Key Vault banner, and Azure instance metadata. `/health` returns JSON.

SSH (only from your allowed IP):

```powershell
ssh -i $HOME\.ssh\azure_lab azureuser@<web_public_ip>
sudo cloud-init status --long
```

### 7. Prove the guardrails (optional, good for a demo video)

- Change `vm_size` to `Standard_D2s_v3` in `terraform.tfvars` and run `terraform plan` then `apply`: the policy denies it (Terraform's own validation also rejects it first).
- Remove the `CostCenter` tag from `locals.tags` and apply: the tag policy denies the resource.

### 8. GitHub Actions with OIDC (optional)

```powershell
cd ..\..
.\scripts\setup-oidc.ps1 -GitHubOrg "<your-github-username>" -GitHubRepo "azure-secure-infra-governance" -StateStorageAccount "<your-state-storage-account>"
```

Then in GitHub: **Settings -> Secrets and variables -> Actions**
- Secrets: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID` (these are identifiers, not passwords; no client secret exists).
- Variables: `AZURE_OIDC_CONFIGURED=true`, `TFSTATE_RESOURCE_GROUP`, `TFSTATE_STORAGE_ACCOUNT`, `ALLOWED_SSH_CIDR`, `SSH_PUBLIC_KEY`, `ALERT_EMAILS_JSON` (for example `["you@example.com"]`).
- Create an Environment named `azure` under **Settings -> Environments**. Optionally add yourself as a required reviewer for manual approval.

Workflow behaviour:
- Every push and PR runs `security-and-lint`: Gitleaks, `terraform fmt -check -recursive`, `terraform validate` on both stacks, Trivy config scan.
- A PR runs `plan` only when `AZURE_OIDC_CONFIGURED` is `true`.
- `apply` runs only from **Run workflow** (`workflow_dispatch`) when you type `apply`. Typing `destroy` tears the main stack down.

### 9. Tear down (do this after the demo)

```powershell
.\scripts\destroy.ps1                 # main stack
.\scripts\destroy.ps1 -IncludeState   # also deletes the state resource group
```

## Security design notes

- **No passwords on the VM**: `disable_password_authentication = true`, plus cloud-init sets `PasswordAuthentication no` and `PermitRootLogin no`.
- **No secrets in code or GitHub**: the VM uses a managed identity to get a Key Vault token from IMDS. GitHub uses OIDC federation.
- **Least privilege**: the custom role can read, start, restart and deallocate VMs and read network resources. It explicitly lists delete, write and role-assignment actions under `not_actions`, and it is scoped to one resource group.
- **Key Vault RBAC**: `rbac_authorization_enabled = true`. The VM identity gets **Key Vault Secrets User** (read only). The deploying identity gets **Key Vault Secrets Officer** only so Terraform can create the sample secret.
- **Network**: SSH only from one IP; the private subnet denies inbound internet and has default outbound access disabled.

## Known scan findings (intentional free-tier lab exceptions)

Trivy config scan results and why they are accepted in this lab:

| Finding | Severity | Decision |
| --- | --- | --- |
| Storage account network default action is not Deny (bootstrap state account) | Critical | Accepted for the lab. Locking the state account to selected networks would block `terraform` from a home connection and from GitHub-hosted runners unless private endpoints or self-hosted runners are used. The container is private, public blob access is off, TLS 1.2 is required, and access uses Entra ID RBAC. |
| Key Vault has no network ACL block | Critical | Accepted for the lab. The VM reads the secret over the public endpoint using its managed identity. Restricting the vault needs a private endpoint or VNet service endpoints plus runner access. Access is still protected by Entra ID + RBAC. |
| NSG allows HTTP 80 from Internet | Critical | Intentional. This is the public web tier; port 80 serves the status page. SSH is restricted to one IP. |
| Key Vault purge protection disabled | Medium | Intentional so the lab can be fully deleted. Enable it in production. |
| NIC has a public IP | Medium | Intentional for the public web VM; no Bastion is used, to stay free. |
| Storage logging, CMK, geo-redundancy, infrastructure encryption | Low/Medium | Not enabled to keep cost at the free/lowest tier. |
| Key Vault secret has no expiry | Low | Sample non-sensitive value. |
| "VM not attached to network" | Medium | False positive: the NIC is created in the networking module and passed in as `nic_id`. |

## Resume bullets

- Built a modular Terraform project that deploys a secure multi-tier Azure environment (VNet with public and private subnets, NSGs, Ubuntu 22.04 B1s VM, RBAC-enabled Key Vault) with remote state in Azure Storage and blob-lease state locking.
- Implemented identity governance with Microsoft Entra ID: a user-assigned managed identity for the VM, a custom least-privilege RBAC role scoped to one resource group, and a Key Vault Secrets User assignment, removing stored credentials.
- Enforced guardrails with three custom Azure Policy definitions (required Environment and CostCenter tags, deny public blob access, allow only B1s/B1ls/B2s VM SKUs) assigned at resource-group scope.
- Built a GitHub Actions CI/CD pipeline that authenticates to Azure through OIDC federated credentials (zero stored client secrets) and runs Gitleaks, terraform fmt/validate and Trivy IaC scanning before plan and manual apply.
- Added cost controls for a free-tier lab: Log Analytics daily ingestion cap, a resource-group budget with 50% and 80% email alerts, and one-command teardown scripts.
