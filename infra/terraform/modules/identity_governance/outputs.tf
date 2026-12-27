output "managed_identity_id" {
  description = "Resource ID of the user-assigned managed identity (attached to the VM)."
  value       = azurerm_user_assigned_identity.app.id
}

output "managed_identity_principal_id" {
  description = "Object (principal) ID of the managed identity, used for RBAC assignments."
  value       = azurerm_user_assigned_identity.app.principal_id
}

output "managed_identity_client_id" {
  description = "Client ID of the managed identity, used by apps to request tokens."
  value       = azurerm_user_assigned_identity.app.client_id
}

output "custom_role_definition_id" {
  description = "ID of the custom 'DevOps VM & Network Operator' role definition."
  value       = azurerm_role_definition.devops_operator.role_definition_resource_id
}

output "custom_role_name" {
  description = "Name of the custom role definition."
  value       = azurerm_role_definition.devops_operator.name
}

output "policy_assignment_ids" {
  description = "IDs of the three Azure Policy assignments on the resource group."
  value = {
    require_tags     = azurerm_resource_group_policy_assignment.require_tags.id
    deny_public_blob = azurerm_resource_group_policy_assignment.deny_public_blob.id
    allowed_vm_skus  = azurerm_resource_group_policy_assignment.allowed_vm_skus.id
  }
}

output "custom_role_assignment_id" {
  description = "ID of the role assignment that grants DevOps VM & Network Operator."
  value       = azurerm_role_assignment.devops_operator.id
}

output "custom_role_assignment_principal_id" {
  description = "Principal ID that received the DevOps VM & Network Operator role."
  value       = azurerm_role_assignment.devops_operator.principal_id
}
