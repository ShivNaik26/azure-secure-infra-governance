output "vnet_id" {
  description = "ID of the virtual network."
  value       = azurerm_virtual_network.this.id
}

output "vnet_name" {
  description = "Name of the virtual network."
  value       = azurerm_virtual_network.this.name
}

output "web_subnet_id" {
  description = "ID of the web-public-subnet."
  value       = azurerm_subnet.web.id
}

output "app_subnet_id" {
  description = "ID of the app-private-subnet."
  value       = azurerm_subnet.app.id
}

output "web_nsg_id" {
  description = "ID of the web subnet NSG."
  value       = azurerm_network_security_group.web.id
}

output "app_nsg_id" {
  description = "ID of the app subnet NSG."
  value       = azurerm_network_security_group.app.id
}

output "web_nic_id" {
  description = "ID of the web VM network interface."
  value       = azurerm_network_interface.web.id
}

output "web_public_ip" {
  description = "Public IP address of the web VM."
  value       = azurerm_public_ip.web.ip_address
}
