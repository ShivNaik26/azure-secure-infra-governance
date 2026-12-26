# Azure Policy reference files

These JSON files are **reference copies** of the three custom policies that Terraform creates in
`infra/terraform/modules/identity_governance/main.tf`. They are written in the Azure Policy
definition format (`properties.policyRule`) so you can read them in an interview, or create the
same policy by hand with the Azure CLI:

```powershell
az policy definition create --name require-tags --rules policies/require-environment-costcenter-tags.json
```

> Note: `az policy definition create --rules` expects only the `policyRule` object. If the CLI
> complains about the wrapper, pass the inner `policyRule` block, or use `--rules` with the file
> and `--mode Indexed`.

| File | Effect | What it checks | Why it matters |
| --- | --- | --- | --- |
| `require-environment-costcenter-tags.json` | `deny` | `tags['Environment']` or `tags['CostCenter']` does not exist | Cost allocation and ownership. `mode: Indexed` means only resource types that support tags and location are evaluated. |
| `deny-public-blob-access.json` | `deny` | Storage account `allowBlobPublicAccess` is `true` **or** not set | Stops anonymous internet reads of blobs (a common data-leak cause). |
| `allowed-vm-skus.json` | `deny` | VM `sku.name` is not in `Standard_B1s`, `Standard_B1ls`, `Standard_B2s` | Prevents someone deploying an expensive VM size in a free-tier lab. The list is a policy parameter, so it can be changed per assignment. |

## Anatomy of a policy (interview explanation)

- **mode**: `Indexed` evaluates only resources that support tags and location. `All` evaluates every resource type, including resource groups.
- **policyRule.if**: the condition. `allOf` = AND, `anyOf` = OR, `not` = negation.
- **field**: the resource property being inspected, e.g. `type` or an alias such as `Microsoft.Compute/virtualMachines/sku.name`.
- **then.effect**: `deny`, `audit`, `append`, `modify`, `deployIfNotExists`, `disabled`. `deny` blocks the request at the Azure Resource Manager layer, before the resource is created.
- **parameters**: make a definition reusable. The assignment supplies the values.
- **assignment scope**: management group, subscription, or resource group. This project assigns at the **resource group** scope so the lab cannot affect anything else in the subscription.

## Policy vs RBAC (short)

- **RBAC** answers *who* can do an action (identity -> role -> scope).
- **Azure Policy** answers *what* is allowed to exist or how it must be configured, no matter who creates it.
- An Owner can still be blocked by a Deny policy.
