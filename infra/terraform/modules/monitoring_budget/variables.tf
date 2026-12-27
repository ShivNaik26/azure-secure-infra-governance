variable "resource_group_id" {
  description = "ID of the workload resource group."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the workload resource group."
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

variable "key_vault_id" {
  description = "Key Vault resource ID that sends audit logs and metrics to Log Analytics."
  type        = string
}

variable "web_nsg_id" {
  description = "Web subnet NSG resource ID that sends diagnostic logs to Log Analytics."
  type        = string
}

variable "app_nsg_id" {
  description = "App subnet NSG resource ID that sends diagnostic logs to Log Analytics."
  type        = string
}

variable "budget_amount" {
  description = "Monthly budget cap in the subscription's billing currency (e.g. 100 INR or 2 USD)."
  type        = number
  default     = 100
}

variable "budget_start_date" {
  description = "Optional budget start date. Must be the first day of a month, e.g. 2026-12-01T00:00:00Z. Null uses the first day of the current UTC month."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition     = var.budget_start_date == null || can(regex("^[0-9]{4}-[0-9]{2}-01T00:00:00Z$", var.budget_start_date))
    error_message = "budget_start_date must be null or the first day of a month in the form YYYY-MM-01T00:00:00Z."
  }
}

variable "alert_emails" {
  description = "Email addresses that receive budget alerts."
  type        = list(string)
}

variable "log_daily_quota_gb" {
  description = "Daily ingestion cap for Log Analytics in GB (keeps usage inside the free allowance)."
  type        = number
  default     = 0.1
}

variable "tags" {
  description = "Tags applied to monitoring resources."
  type        = map(string)
  default     = {}
}
