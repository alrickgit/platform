terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Partial backend config: the storage account name is passed at init time
  # (see backend.hcl.example and the CI workflow), so nothing account-specific is committed.
  backend "azurerm" {}
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false # lab: lets terraform destroy clean up
    }
    key_vault {
      purge_soft_delete_on_destroy = true # lab only: allows rebuilding with the same name
    }
  }
  subscription_id = var.subscription_id
  # Authentication comes from the environment: az login locally, ARM_USE_OIDC in CI.
}
