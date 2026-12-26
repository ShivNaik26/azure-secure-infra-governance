# ---------------------------------------------------------------------------
# Identity & Governance
#  - User-assigned managed identity for the app VM (no passwords / secrets)
#  - Custom least-privilege RBAC role definition
#  - Key Vault Secrets User role assignment for the managed identity
#  - Azure Policy guardrails: required tags, no public blobs, allowed VM SKUs
# ---------------------------------------------------------------------------

# User-assigned managed identity: created independently of the VM, so it can be
# granted permissions BEFORE the VM exists and reused if the VM is rebuilt.
resource "azurerm_user_assigned_identity" "app" {
  name                = "id-${var.name_prefix}-app"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

# Custom RBAC role: day-2 operations on VMs and networks only.
# No delete rights, no role assignment rights, no subscription-wide Owner/Contributor.
resource "azurerm_role_definition" "devops_operator" {
  name        = "${var.name_prefix}-devops-vm-network-operator"
  scope       = var.resource_group_id
  description = "Least-privilege DevOps VM & Network Operator: read, start, restart and deallocate VMs and read network resources. No delete or RBAC rights."

  permissions {
    actions = [
      "Microsoft.Resources/subscriptions/resourceGroups/read",
      "Microsoft.Compute/virtualMachines/read",
      "Microsoft.Compute/virtualMachines/instanceView/read",
      "Microsoft.Compute/virtualMachines/start/action",
      "Microsoft.Compute/virtualMachines/restart/action",
      "Microsoft.Compute/virtualMachines/deallocate/action",
      "Microsoft.Compute/disks/read",
      "Microsoft.Network/networkInterfaces/read",
      "Microsoft.Network/networkSecurityGroups/read",
      "Microsoft.Network/virtualNetworks/read",
      "Microsoft.Network/virtualNetworks/subnets/read",
      "Microsoft.Network/publicIPAddresses/read",
    ]
    not_actions = [
      "Microsoft.Compute/virtualMachines/delete",
      "Microsoft.Compute/virtualMachines/write",
      "Microsoft.Network/networkSecurityGroups/write",
      "Microsoft.Network/networkSecurityGroups/delete",
      "Microsoft.Authorization/roleAssignments/write",
      "Microsoft.Authorization/roleAssignments/delete",
    ]
  }

  assignable_scopes = [
    var.resource_group_id,
  ]
}

# Data-plane read access to Key Vault secrets for the VM identity (RBAC model).
resource "azurerm_role_assignment" "kv_secrets_user" {
  scope                = var.key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
  principal_type       = "ServicePrincipal"
  description          = "App VM managed identity can read (not write) Key Vault secrets."
}

# ---------------------------------------------------------------------------
# Azure Policy 1: require Environment and CostCenter tags
# ---------------------------------------------------------------------------
resource "azurerm_policy_definition" "require_tags" {
  name         = "${var.name_prefix}-require-tags"
  policy_type  = "Custom"
  mode         = "Indexed" # only evaluates resource types that support tags
  display_name = "Require Environment and CostCenter tags on resources"
  description  = "Denies creation or update of any taggable resource that is missing the Environment or CostCenter tag."

  metadata = jsonencode({
    category = "Tags"
    version  = "1.0.0"
  })

  policy_rule = jsonencode({
    if = {
      anyOf = [
        for t in var.required_tags : {
          field  = "tags['${t}']"
          exists = "false"
        }
      ]
    }
    then = {
      effect = "deny"
    }
  })
}

resource "azurerm_resource_group_policy_assignment" "require_tags" {
  name                 = "require-tags"
  display_name         = "Require Environment and CostCenter tags"
  resource_group_id    = var.resource_group_id
  policy_definition_id = azurerm_policy_definition.require_tags.id
  enforce              = var.policy_enforcement_mode
}

# ---------------------------------------------------------------------------
# Azure Policy 2: deny public blob access on storage accounts
# ---------------------------------------------------------------------------
resource "azurerm_policy_definition" "deny_public_blob" {
  name         = "${var.name_prefix}-deny-public-blob-access"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Deny public blob access on Storage Accounts"
  description  = "Denies storage accounts that allow anonymous (public) blob access, or that do not explicitly disable it."

  metadata = jsonencode({
    category = "Storage"
    version  = "1.0.0"
  })

  policy_rule = jsonencode({
    if = {
      allOf = [
        {
          field  = "type"
          equals = "Microsoft.Storage/storageAccounts"
        },
        {
          anyOf = [
            {
              field  = "Microsoft.Storage/storageAccounts/allowBlobPublicAccess"
              equals = "true"
            },
            {
              field  = "Microsoft.Storage/storageAccounts/allowBlobPublicAccess"
              exists = "false"
            }
          ]
        }
      ]
    }
    then = {
      effect = "deny"
    }
  })
}

resource "azurerm_resource_group_policy_assignment" "deny_public_blob" {
  name                 = "deny-public-blob"
  display_name         = "Deny public blob access on Storage Accounts"
  resource_group_id    = var.resource_group_id
  policy_definition_id = azurerm_policy_definition.deny_public_blob.id
  enforce              = var.policy_enforcement_mode
}

# ---------------------------------------------------------------------------
# Azure Policy 3: restrict VM SKUs to free-tier / low-cost sizes
# ---------------------------------------------------------------------------
resource "azurerm_policy_definition" "allowed_vm_skus" {
  name         = "${var.name_prefix}-allowed-vm-skus"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Restrict VM SKUs to Free-Tier / low-cost sizes"
  description  = "Denies virtual machines whose size is not in the allowed list, preventing surprise bills from large SKUs."

  metadata = jsonencode({
    category = "Compute"
    version  = "1.0.0"
  })

  parameters = jsonencode({
    allowedSkus = {
      type = "Array"
      metadata = {
        displayName = "Allowed VM SKUs"
        description = "List of VM sizes that may be deployed."
      }
      defaultValue = var.allowed_vm_skus
    }
  })

  policy_rule = jsonencode({
    if = {
      allOf = [
        {
          field  = "type"
          equals = "Microsoft.Compute/virtualMachines"
        },
        {
          not = {
            field = "Microsoft.Compute/virtualMachines/sku.name"
            in    = "[parameters('allowedSkus')]"
          }
        }
      ]
    }
    then = {
      effect = "deny"
    }
  })
}

resource "azurerm_resource_group_policy_assignment" "allowed_vm_skus" {
  name                 = "allowed-vm-skus"
  display_name         = "Restrict VM SKUs to Free-Tier / low-cost sizes"
  resource_group_id    = var.resource_group_id
  policy_definition_id = azurerm_policy_definition.allowed_vm_skus.id
  enforce              = var.policy_enforcement_mode

  parameters = jsonencode({
    allowedSkus = {
      value = var.allowed_vm_skus
    }
  })
}
