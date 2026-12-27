output "vm_id" {
  description = "ID of the web VM."
  value       = azurerm_linux_virtual_machine.web.id
}

output "vm_name" {
  description = "Name of the web VM."
  value       = azurerm_linux_virtual_machine.web.name
}

output "vm_private_ip" {
  description = "Private IP of the web VM."
  value       = azurerm_linux_virtual_machine.web.private_ip_address
}

output "key_vault_id" {
  description = "ID of the Key Vault."
  value       = azurerm_key_vault.this.id
}

output "key_vault_name" {
  description = "Name of the Key Vault."
  value       = azurerm_key_vault.this.name
}

output "key_vault_uri" {
  description = "URI of the Key Vault."
  value       = azurerm_key_vault.this.vault_uri
}
