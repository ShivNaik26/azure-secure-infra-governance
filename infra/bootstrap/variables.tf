variable "subscription_id" {
  description = "Azure subscription ID that will hold the Terraform remote state."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group for the Terraform state storage."
  type        = string
  default     = "rg-tfstate-secure-infra"
}

variable "location" {
  description = "Azure region for the state storage."
  type        = string
  default     = "centralindia"
}

variable "storage_account_name" {
  description = "Globally unique storage account name (3-24 lowercase letters and numbers)."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "storage_account_name must be 3-24 characters, lowercase letters and numbers only."
  }
}

variable "container_name" {
  description = "Blob container that stores the Terraform state files."
  type        = string
  default     = "tfstate"
}

variable "tags" {
  description = "Tags applied to the state resource group and storage account."
  type        = map(string)
  default = {
    Environment = "lab"
    CostCenter  = "devops-portfolio"
    ManagedBy   = "terraform"
    Project     = "azure-secure-infra-governance"
  }
}
