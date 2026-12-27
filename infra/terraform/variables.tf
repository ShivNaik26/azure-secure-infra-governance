variable "subscription_id" {
  description = "Azure subscription ID to deploy into."
  type        = string
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "centralindia"
}

variable "project_name" {
  description = "Short project name used as a prefix (lowercase letters, numbers, hyphens)."
  type        = string
  default     = "secinfra"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,12}$", var.project_name))
    error_message = "project_name must be 3-12 lowercase letters, numbers or hyphens."
  }
}

variable "environment" {
  description = "Environment name; also written to the Environment tag."
  type        = string
  default     = "lab"
}

variable "cost_center" {
  description = "Value of the CostCenter tag required by Azure Policy."
  type        = string
  default     = "devops-portfolio"
}

variable "allowed_ssh_cidr" {
  description = "Your public IP in CIDR form (e.g. 203.0.113.10/32). Find it with: (Invoke-RestMethod https://api.ipify.org) + '/32'."
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key for the VM admin user."
  type        = string
}

variable "admin_username" {
  description = "Admin username on the Linux VM."
  type        = string
  default     = "azureuser"
}

variable "vm_size" {
  description = "VM size (Standard_B1s is free-tier eligible for 12 months on new accounts). Must match the Azure Policy allowed SKUs."
  type        = string
  default     = "Standard_B1s"

  validation {
    condition     = contains(["Standard_B1s", "Standard_B1ls", "Standard_B2s"], var.vm_size)
    error_message = "vm_size must be Standard_B1s, Standard_B1ls or Standard_B2s (Free-Tier / low-cost)."
  }
}

variable "alert_emails" {
  description = "Emails that receive budget alerts at 50% and 80%."
  type        = list(string)
}

variable "budget_amount" {
  description = "Monthly budget in billing currency (100 INR ~ $1-2)."
  type        = number
  default     = 100
}

variable "budget_start_date" {
  description = "Optional first day of the month the budget starts, YYYY-MM-01T00:00:00Z. Null uses the first day of the current UTC month."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition     = var.budget_start_date == null || can(regex("^[0-9]{4}-[0-9]{2}-01T00:00:00Z$", var.budget_start_date))
    error_message = "budget_start_date must be null or the first day of a month in the form YYYY-MM-01T00:00:00Z."
  }
}

variable "operator_principal_id" {
  description = "Optional object ID that receives the DevOps VM & Network Operator custom role. Null assigns the role to the identity running Terraform."
  type        = string
  default     = null
  nullable    = true
}

variable "key_vault_purge_protection_enabled" {
  description = "Enable Key Vault purge protection (false for easy lab teardown)."
  type        = bool
  default     = false
}

variable "policy_enforcement_mode" {
  description = "true = Azure Policies enforce Deny; false = report only."
  type        = bool
  default     = true
}
