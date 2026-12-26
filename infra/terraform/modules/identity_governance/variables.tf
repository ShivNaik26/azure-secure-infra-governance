variable "resource_group_id" {
  description = "ID of the workload resource group (scope for the custom role and policy assignments)."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the workload resource group."
  type        = string
}

variable "location" {
  description = "Azure region for the managed identity."
  type        = string
}

variable "name_prefix" {
  description = "Prefix used for identity and policy names."
  type        = string
}

variable "key_vault_id" {
  description = "ID of the Key Vault on which the managed identity gets 'Key Vault Secrets User'."
  type        = string
}

variable "allowed_vm_skus" {
  description = "VM sizes allowed by the Azure Policy guardrail."
  type        = list(string)
  default     = ["Standard_B1s", "Standard_B1ls", "Standard_B2s"]
}

variable "required_tags" {
  description = "Tag names that every resource must carry (enforced by Azure Policy)."
  type        = list(string)
  default     = ["Environment", "CostCenter"]
}

variable "policy_enforcement_mode" {
  description = "true = policies enforce (Deny). false = policies only evaluate/report (DoNotEnforce), useful for a dry run."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to the managed identity."
  type        = map(string)
  default     = {}
}
