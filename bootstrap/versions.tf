terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # The bootstrap stack uses LOCAL state on purpose: it creates the remote state
  # storage that every other stack uses, so it cannot store its own state there.
  # Keep this state file safe and out of git (it is in .gitignore).
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
  storage_use_azuread = true
}

provider "azuread" {}
