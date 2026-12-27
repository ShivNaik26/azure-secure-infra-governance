# ---------------------------------------------------------------------------
# Monitoring & cost guardrail: Log Analytics workspace, diagnostic settings,
# and resource group budget
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = var.log_daily_quota_gb # hard daily cap so ingestion cannot run up a bill
  tags                = var.tags
}

# Key Vault audit logs and metrics. Without a diagnostic setting the workspace stays empty.
resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  name                       = "diag-${var.name_prefix}-kv"
  target_resource_id         = var.key_vault_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category_group = "allLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}

# NSG flow and rule-counter logs. NSGs do not emit platform metrics.
resource "azurerm_monitor_diagnostic_setting" "web_nsg" {
  name                       = "diag-${var.name_prefix}-web-nsg"
  target_resource_id         = var.web_nsg_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "NetworkSecurityGroupEvent"
  }

  enabled_log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}

resource "azurerm_monitor_diagnostic_setting" "app_nsg" {
  name                       = "diag-${var.name_prefix}-app-nsg"
  target_resource_id         = var.app_nsg_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "NetworkSecurityGroupEvent"
  }

  enabled_log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}

locals {
  # Azure budgets must start on the first day of a month.
  # Null means the first day of the current UTC month, so the default does not expire.
  budget_start_date = var.budget_start_date != null ? var.budget_start_date : formatdate("YYYY-MM-01'T'00:00:00Z", timestamp())
}

resource "azurerm_consumption_budget_resource_group" "this" {
  name              = "budget-${var.name_prefix}"
  resource_group_id = var.resource_group_id

  amount     = var.budget_amount
  time_grain = "Monthly"

  time_period {
    start_date = local.budget_start_date
  }

  notification {
    enabled        = true
    threshold      = 50
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_emails = var.alert_emails
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_emails = var.alert_emails
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThan"
    threshold_type = "Forecasted"
    contact_emails = var.alert_emails
  }

  lifecycle {
    # timestamp() changes every plan. Keep the start date chosen on the first apply.
    ignore_changes = [time_period[0].start_date]
  }
}
