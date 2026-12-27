# ---------------------------------------------------------------------------
# Compute & Secrets: hardened Ubuntu 22.04 B1s VM + RBAC Key Vault
# ---------------------------------------------------------------------------

# Key Vault names are global; add a short random suffix to avoid collisions.
resource "random_string" "kv_suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_key_vault" "this" {
  name                = substr("kv-${var.name_prefix}-${random_string.kv_suffix.result}", 0, 24)
  resource_group_name = var.resource_group_name
  location            = var.location
  tenant_id           = var.tenant_id
  sku_name            = "standard"

  rbac_authorization_enabled = true # Azure RBAC instead of legacy access policies
  soft_delete_retention_days = 7
  purge_protection_enabled   = var.key_vault_purge_protection_enabled

  public_network_access_enabled = true # lab: VM reads secrets over the public endpoint with Entra ID auth

  tags = var.tags
}

# The deploying identity needs data-plane rights to write secrets when RBAC is enabled.
resource "azurerm_role_assignment" "deployer_secrets_officer" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.deployer_object_id
}

# Azure RBAC role assignments can take a short time to reach the Key Vault data plane.
# Wait after Secrets Officer is assigned so the first apply can create the secret.
resource "time_sleep" "kv_rbac_propagation" {
  depends_on      = [azurerm_role_assignment.deployer_secrets_officer]
  create_duration = "30s"
}

resource "azurerm_key_vault_secret" "app_banner" {
  name         = "app-banner"
  value        = var.app_banner
  key_vault_id = azurerm_key_vault.this.id
  content_type = "text/plain"

  depends_on = [time_sleep.kv_rbac_propagation]
}

# Records the policy assignment IDs so the VM is created only after those assignments.
resource "terraform_data" "policy_assignments_ready" {
  input = var.policy_assignment_ids
}

resource "azurerm_linux_virtual_machine" "web" {
  name                = "vm-${var.name_prefix}-web"
  resource_group_name = var.resource_group_name
  location            = var.location
  size                = var.vm_size
  admin_username      = var.admin_username

  network_interface_ids = [var.nic_id]

  # Hardening: SSH keys only, no passwords.
  disable_password_authentication = true

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [var.managed_identity_id]
  }

  os_disk {
    name                 = "osdisk-${var.name_prefix}-web"
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS" # cheapest managed disk tier
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  custom_data = base64encode(templatefile("${path.module}/cloud-init.yaml", {
    key_vault_name = azurerm_key_vault.this.name
  }))

  tags = var.tags

  depends_on = [terraform_data.policy_assignments_ready]
}
