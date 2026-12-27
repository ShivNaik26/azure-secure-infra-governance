output "resource_group_name" {
  description = "Resource group holding the Terraform state."
  value       = azurerm_resource_group.tfstate.name
}

output "storage_account_name" {
  description = "Storage account holding the Terraform state."
  value       = azurerm_storage_account.tfstate.name
}

output "container_name" {
  description = "Blob container holding the Terraform state."
  value       = azurerm_storage_container.tfstate.name
}

output "backend_hcl" {
  description = "Paste this into infra/terraform/backend.hcl (uses Azure AD auth, no storage keys)."
  value       = <<-EOT
    resource_group_name  = "${azurerm_resource_group.tfstate.name}"
    storage_account_name = "${azurerm_storage_account.tfstate.name}"
    container_name       = "${azurerm_storage_container.tfstate.name}"
    key                  = "secure-infra.tfstate"
    use_azuread_auth     = true
  EOT
}
