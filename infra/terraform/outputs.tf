output "resource_group_name" {
  description = "Workload resource group."
  value       = azurerm_resource_group.main.name
}

output "web_public_ip" {
  description = "Public IP of the web VM."
  value       = module.networking.web_public_ip
}

output "web_url" {
  description = "Open this in a browser after cloud-init finishes (2-4 minutes)."
  value       = "http://${module.networking.web_public_ip}"
}

output "ssh_command" {
  description = "SSH command (only works from allowed_ssh_cidr)."
  value       = "ssh ${var.admin_username}@${module.networking.web_public_ip}"
}

output "vm_name" {
  description = "Web VM name."
  value       = module.compute_secrets.vm_name
}

output "key_vault_name" {
  description = "Key Vault name."
  value       = module.compute_secrets.key_vault_name
}

output "managed_identity_client_id" {
  description = "Client ID of the VM's user-assigned managed identity."
  value       = module.identity_governance.managed_identity_client_id
}

output "custom_role_name" {
  description = "Custom RBAC role for day-2 VM and network operations."
  value       = module.identity_governance.custom_role_name
}

output "policy_assignment_ids" {
  description = "Azure Policy assignments applied to the resource group."
  value       = module.identity_governance.policy_assignment_ids
}

output "log_analytics_workspace_name" {
  description = "Log Analytics workspace."
  value       = module.monitoring_budget.log_analytics_workspace_name
}

output "custom_role_assignment_principal_id" {
  description = "Principal ID that received the DevOps VM & Network Operator role."
  value       = module.identity_governance.custom_role_assignment_principal_id
}
