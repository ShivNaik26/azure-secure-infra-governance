variable "resource_group_name" {
  description = "Resource group for the VM and Key Vault."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "tenant_id" {
  description = "Entra ID tenant ID for the Key Vault."
  type        = string
}

variable "deployer_object_id" {
  description = "Object ID of the user or service principal running Terraform; granted Key Vault Secrets Officer so it can create the sample secret under RBAC."
  type        = string
}

variable "nic_id" {
  description = "Network interface ID for the web VM."
  type        = string
}

variable "managed_identity_id" {
  description = "Resource ID of the user-assigned managed identity attached to the VM."
  type        = string
}

variable "vm_size" {
  description = "VM size. Must be one of the SKUs allowed by the Azure Policy guardrail."
  type        = string
  default     = "Standard_B1s"

  validation {
    condition     = contains(["Standard_B1s", "Standard_B1ls", "Standard_B2s"], var.vm_size)
    error_message = "vm_size must be Standard_B1s, Standard_B1ls or Standard_B2s (Free-Tier / low-cost)."
  }
}

variable "admin_username" {
  description = "Admin username for the Linux VM."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key" {
  description = "SSH public key (contents of id_ed25519.pub / id_rsa.pub). Password login is disabled."
  type        = string

  validation {
    condition     = can(regex("^(ssh-rsa|ssh-ed25519|ecdsa-sha2-) ", var.ssh_public_key))
    error_message = "ssh_public_key must be an OpenSSH public key starting with ssh-rsa, ssh-ed25519 or ecdsa-sha2-."
  }
}

variable "key_vault_purge_protection_enabled" {
  description = "Purge protection on Key Vault. Keep false for a lab so destroy can fully clean up; enable in production."
  type        = bool
  default     = false
}

variable "app_banner" {
  description = "Non-sensitive sample value stored as the 'app-banner' Key Vault secret."
  type        = string
  default     = "Hello from Azure Key Vault - served via Managed Identity"
}

variable "tags" {
  description = "Tags applied to compute and Key Vault resources."
  type        = map(string)
  default     = {}
}

variable "policy_assignment_ids" {
  description = "Azure Policy assignment IDs that must exist before the VM and its OS disk are created."
  type        = list(string)
  default     = []
}
