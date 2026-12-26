# ---------------------------------------------------------------------------
# Remote state bootstrap
# Creates the Resource Group + Storage Account + private blob container that
# the main stack (infra/terraform) uses as its azurerm backend.
# This stack keeps its OWN state locally (terraform.tfstate) - that is normal
# for a one-time bootstrap. Do not commit that file.
# ---------------------------------------------------------------------------

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}

resource "azurerm_resource_group" "tfstate" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

resource "azurerm_storage_account" "tfstate" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.tfstate.name
  location                 = azurerm_resource_group.tfstate.location
  account_tier             = "Standard"
  account_replication_type = "LRS" # cheapest redundancy; fine for a lab

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = true # lets the Azure CLI use --auth-mode key for backend access in the lab

  blob_properties {
    versioning_enabled = true # lets you recover a previous state version if state is corrupted

    delete_retention_policy {
      days = 7
    }
  }

  tags = var.tags
}

resource "azurerm_storage_container" "tfstate" {
  name                  = var.container_name
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"
}
