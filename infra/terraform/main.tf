# ---------------------------------------------------------------------------
# Secure Multi-Tier Azure Infrastructure with Identity Governance & CI/CD
# Root module: wires networking, compute/secrets, identity/governance, monitoring.
# ---------------------------------------------------------------------------

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  tags = {
    Environment = var.environment
    CostCenter  = var.cost_center
    ManagedBy   = "terraform"
    Project     = "azure-secure-infra-governance"
    Owner       = "Shivaprasad Naik"
  }
}

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = local.tags
}

module "networking" {
  source = "./modules/networking"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name_prefix         = local.name_prefix
  allowed_ssh_cidr    = var.allowed_ssh_cidr
  tags                = local.tags
}

module "compute_secrets" {
  source = "./modules/compute_secrets"

  resource_group_name                = azurerm_resource_group.main.name
  location                           = azurerm_resource_group.main.location
  name_prefix                        = local.name_prefix
  tenant_id                          = data.azurerm_client_config.current.tenant_id
  deployer_object_id                 = data.azurerm_client_config.current.object_id
  nic_id                             = module.networking.web_nic_id
  managed_identity_id                = module.identity_governance.managed_identity_id
  vm_size                            = var.vm_size
  admin_username                     = var.admin_username
  ssh_public_key                     = var.ssh_public_key
  key_vault_purge_protection_enabled = var.key_vault_purge_protection_enabled
  tags                               = local.tags
}

module "identity_governance" {
  source = "./modules/identity_governance"

  resource_group_id       = azurerm_resource_group.main.id
  resource_group_name     = azurerm_resource_group.main.name
  location                = azurerm_resource_group.main.location
  name_prefix             = local.name_prefix
  key_vault_id            = module.compute_secrets.key_vault_id
  policy_enforcement_mode = var.policy_enforcement_mode
  tags                    = local.tags

  # The VM must exist only after the SKU/tag policies are assigned, otherwise a
  # first apply could race past the guardrails. (Policies do not block creation
  # of compliant resources, so this only orders evaluation.)
}

module "monitoring_budget" {
  source = "./modules/monitoring_budget"

  resource_group_id   = azurerm_resource_group.main.id
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name_prefix         = local.name_prefix
  budget_amount       = var.budget_amount
  budget_start_date   = var.budget_start_date
  alert_emails        = var.alert_emails
  tags                = local.tags
}
