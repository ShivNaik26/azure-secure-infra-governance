# Azure Policy reference files

These JSON files are reference copies of the three custom policies that Terraform creates in
`infra/terraform/modules/identity_governance/main.tf`. They use the Azure Policy definition
format (`properties.policyRule`). The same policies can be created by hand with the Azure CLI.

`az policy definition create --rules` expects only the `policyRule` object, not the full
wrapper document. Extract that object first:

```powershell
$rule = (Get-Content policies/require-environment-costcenter-tags.json -Raw | ConvertFrom-Json).properties.policyRule | ConvertTo-Json -Depth 20
$rule | Set-Content -Encoding utf8 require-tags-rule.json
az policy definition create --name require-tags --mode Indexed --rules require-tags-rule.json
```

On Linux, macOS, or Git Bash:

```bash
jq '.properties.policyRule' policies/require-environment-costcenter-tags.json > require-tags-rule.json
az policy definition create --name require-tags --mode Indexed --rules require-tags-rule.json
```

| File | Effect | What it checks | Why it matters |
| --- | --- | --- | --- |
| `require-environment-costcenter-tags.json` | `deny` | `tags['Environment']` or `tags['CostCenter']` does not exist, except on `Microsoft.Compute/disks` | Cost allocation and ownership. `mode: Indexed` means only resource types that support tags and location are evaluated. Disks are excluded because Azure creates the VM OS disk without inheriting the VM tags, which would otherwise fail `terraform apply` with `RequestDisallowedByPolicy`. |
| `deny-public-blob-access.json` | `deny` | Storage account `allowBlobPublicAccess` is `true` **or** not set | Stops anonymous internet reads of blobs. Terraform assigns this policy on the workload resource group only. It blocks a future public storage account in that group. The bootstrap state storage account lives in `rg-tfstate-secure-infra`, which is outside this assignment. |
| `allowed-vm-skus.json` | `deny` | VM `sku.name` is not in `Standard_B1s`, `Standard_B1ls`, `Standard_B2s` | Prevents someone deploying an expensive VM size in a free-tier lab. The list is a policy parameter, so it can be changed per assignment. Terraform also rejects any other `vm_size` before the request is sent. |

## Policy structure

- **mode**: `Indexed` evaluates only resources that support tags and location. `All` evaluates every resource type, including resource groups.
- **policyRule.if**: the condition. `allOf` = AND, `anyOf` = OR, `not` = negation.
- **field**: the resource property being inspected, e.g. `type` or an alias such as `Microsoft.Compute/virtualMachines/sku.name`.
- **then.effect**: `deny`, `audit`, `append`, `modify`, `deployIfNotExists`, `disabled`. `deny` blocks the request at the Azure Resource Manager layer, before the resource is created. It does not run during `terraform plan`.
- **parameters**: make a definition reusable. The assignment supplies the values.
- **assignment scope**: management group, subscription, or resource group. This project assigns at the **workload resource group** scope so the lab cannot affect anything else in the subscription.

## Policy vs RBAC

- **RBAC** answers *who* can do an action (identity -> role -> scope).
- **Azure Policy** answers *what* is allowed to exist or how it must be configured, no matter who creates it.
- An Owner can still be blocked by a Deny policy.
