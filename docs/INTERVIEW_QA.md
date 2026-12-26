# Interview Q&A: azure-secure-infra-governance

Ten questions grounded in this repository, written for AZ-104 and junior DevOps interviews.

---

### 1. What is the difference between a Managed Identity and a Service Principal?

A **service principal** is an identity in Microsoft Entra ID for an application. Traditionally you create an app registration and give it a credential (client secret or certificate) that someone must store and rotate.

A **managed identity** is a service principal that Azure creates and manages for an Azure resource. Azure rotates its credentials automatically, and nobody ever sees a password.

In this repo:
- The VM uses a **user-assigned managed identity** (`azurerm_user_assigned_identity.app`) to read the `app-banner` secret from Key Vault. See `cloud-init.yaml`, function `vault_banner()`, which asks IMDS (`169.254.169.254`) for a token.
- GitHub Actions uses an **app registration with a federated credential** (created by `scripts/setup-oidc.ps1`), which is a service principal that trusts GitHub's OIDC tokens instead of using a secret.

**System-assigned vs user-assigned:** system-assigned is tied to one resource and deleted with it. User-assigned is a standalone resource that can be attached to several resources and can be granted permissions before the VM exists. This project uses user-assigned so the Key Vault role can be ready independently of the VM lifecycle.

---

### 2. How does GitHub Actions OIDC login to Azure work, and why is it safer than a client secret?

1. The workflow has `permissions: id-token: write`, which lets the job ask GitHub for a short-lived OIDC JWT.
2. `azure/login@v2` sends that token to Entra ID along with the client ID, tenant ID and subscription ID.
3. Entra ID checks the token signature against GitHub's issuer (`https://token.actions.githubusercontent.com`) and checks that the token's **subject** matches a federated credential on the app registration, for example `repo:ORG/REPO:pull_request` or `repo:ORG/REPO:environment:azure`.
4. If it matches, Entra ID returns an Azure access token that expires quickly.

It is safer because there is no long-lived secret in GitHub to leak or rotate, and the trust is limited to a specific repository and context (branch, pull request, or environment).

The client ID, tenant ID and subscription ID are identifiers, not credentials. Access still depends on the federated credential match and the RBAC roles assigned to the service principal.

---

### 3. What is the difference between Azure Policy and Azure RBAC?

- **RBAC** controls **who** can perform actions: a security principal is assigned a role at a scope (management group, subscription, resource group, or resource).
- **Azure Policy** controls **what** resources are allowed and how they must be configured, regardless of who deploys them.

Example from this repo: an Owner of the subscription can create resources, but if the **allowed VM SKUs** policy is assigned, even that Owner cannot create a `Standard_D4s_v5` VM in the resource group. The request is denied by Azure Resource Manager.

They work together: RBAC decides whether you may try; Policy decides whether the requested configuration is compliant.

---

### 4. Explain the three Azure Policies in this project.

1. **Require tags** (`policies/require-environment-costcenter-tags.json`): `mode: Indexed`. If `tags['Environment']` or `tags['CostCenter']` does not exist, effect `deny`. Indexed mode evaluates only resource types that support tags and location.
2. **Deny public blob access** (`policies/deny-public-blob-access.json`): if the resource type is a storage account and `allowBlobPublicAccess` is `true` or missing, effect `deny`.
3. **Allowed VM SKUs** (`policies/allowed-vm-skus.json`): if the resource is a VM and `sku.name` is **not in** the `allowedSkus` parameter (`Standard_B1s`, `Standard_B1ls`, `Standard_B2s`), effect `deny`.

All three are assigned at **resource group** scope with `azurerm_resource_group_policy_assignment`, so the lab does not affect other resource groups. `enforce = false` (`policy_enforcement_mode`) switches an assignment to report-only, which is useful for a dry run.

---

### 5. How are NSG rules evaluated, and what happens when an NSG is on both the subnet and the NIC?

NSG rules are evaluated by **priority**, lowest number first (100 to 4096). The first matching rule wins, and evaluation stops.

Inbound defaults that always exist:
- 65000 Allow VNet inbound
- 65001 Allow Azure Load Balancer inbound
- 65500 Deny all inbound

In this repo the web NSG has:
- 100 Allow SSH from `allowed_ssh_cidr` only
- 110 Allow HTTP 80 from Internet
- 4000 Deny all other inbound

The app (private) NSG allows TCP 8080 only from the web subnet (`10.0.1.0/24`) and denies inbound traffic from the Internet.

If an NSG is attached to **both** the subnet and the NIC, inbound traffic must be allowed by **both** NSGs (subnet first, then NIC). Outbound is the reverse (NIC first, then subnet). In this project the web NIC and the web subnet share the same web NSG, which is defence in depth without conflicting rules.

NSGs are stateful: return traffic for an allowed flow is allowed automatically.

---

### 6. How does Terraform remote state work in Azure, and how is state locked?

`infra/bootstrap` creates a resource group, a Standard_LRS storage account (TLS 1.2, `allow_nested_items_to_be_public = false`, blob versioning) and a private container named `tfstate`.

The main stack uses:
```hcl
backend "azurerm" {}
```
and `terraform init -backend-config=backend.hcl`. The state file is the blob `secure-infra.tfstate`.

**Locking:** the azurerm backend takes a **blob lease** on the state blob while an operation runs. A second `apply` waits or fails until the lease is released. Unlike the older AWS S3 backend, no separate lock table (DynamoDB) is needed.

**Authentication to state:** `use_azuread_auth = true` uses Entra ID instead of the storage account key. The identity needs **Storage Blob Data Contributor** on the storage account.

The bootstrap stack itself keeps local state, which is normal for a one-time bootstrap. Versioning lets you restore an earlier state if it gets corrupted.

---

### 7. Why enable RBAC authorization on Key Vault instead of access policies?

Legacy **access policies** are configured on the vault itself and are separate from Azure RBAC. The **Azure RBAC** permission model (`rbac_authorization_enabled = true`) uses the same role assignments, scopes, PIM and audit model as the rest of Azure, so permissions can be granted at management group, subscription, resource group, vault, or even individual secret scope.

In this repo:
- The deploying identity gets **Key Vault Secrets Officer** on the vault so Terraform can create the secret.
- The VM's managed identity gets **Key Vault Secrets User** (read secret values only).

Note: control-plane rights (Owner/Contributor on the vault resource) do not automatically grant data-plane access to secret values when RBAC authorization is enabled.

---

### 8. What does the custom role "DevOps VM & Network Operator" allow, and why use a custom role?

Defined in `modules/identity_governance/main.tf` with `azurerm_role_definition`.

It allows reading resource groups, reading VM and instance view, **start**, **restart**, **deallocate**, reading disks, NICs, NSGs, VNets, subnets and public IPs.

`not_actions` explicitly excludes VM delete/write, NSG write/delete, and role assignment write/delete.

A custom role is used because built-in roles such as Contributor or Virtual Machine Contributor are broader than day-2 operations need. The role is scoped and assignable only at the lab resource group, so it cannot grant rights across the subscription. It follows least privilege.

---

### 9. How is the Linux VM hardened, and how does the status page work?

- Size `Standard_B1s`, Ubuntu 22.04 LTS.
- `disable_password_authentication = true` and an `admin_ssh_key` block, so only SSH keys work.
- cloud-init writes `/etc/ssh/sshd_config.d/60-hardening.conf`: `PasswordAuthentication no`, `PermitRootLogin no`, `X11Forwarding no`.
- NSG allows port 22 only from the administrator's IP.
- The user-assigned managed identity is attached, so the app needs no stored credentials.

cloud-init installs Nginx and a small FastAPI service run by systemd on `127.0.0.1:8000`. Nginx listens on port 80 and proxies to it.
- `/health` returns `{"status": "ok", "hostname": ...}`.
- `/` shows the hostname, Azure instance metadata from IMDS (VM name, location, size, resource group), and the `app-banner` value read from Key Vault with the managed identity.

---

### 10. How do you keep this lab within the free tier, and what are the limits of budget alerts?

Cost controls in the repo:
- `Standard_B1s` VM and `Standard_LRS` 30 GB OS disk.
- No Bastion, NAT Gateway, Application Gateway or private endpoints.
- Log Analytics `daily_quota_gb = 0.1`.
- Azure Policy denies larger VM SKUs.
- `azurerm_consumption_budget_resource_group` with notifications at 50% and 80% of actual spend and 100% of forecasted spend.
- Teardown scripts `scripts/destroy.ps1` and `scripts/destroy.sh`.

Limits:
- A budget **alerts**; it does not stop or delete resources. You must act on the email, or add an action group automation separately.
- Cost data can lag by several hours, so a budget is not real-time protection.
- The budget amount is in the subscription's billing currency.
- Key Vault purge protection is left off so the lab can be deleted completely; in production it should be on.

---

### Bonus: why is `terraform validate` not enough to prove a deployment works?

`validate` checks syntax, types, and references. It does not call Azure, so it cannot catch missing permissions, policy denials, quota limits, unavailable VM sizes in a region, or globally taken names (storage account, Key Vault). Those appear at `plan` or `apply`. This repo passes `fmt` and `validate`; the real deployment still needs an Azure subscription.
