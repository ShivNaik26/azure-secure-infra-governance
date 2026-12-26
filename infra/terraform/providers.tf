provider "azurerm" {
  subscription_id = var.subscription_id

  features {
    key_vault {
      # Lab convenience: purge soft-deleted vaults on destroy so names can be reused.
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}
