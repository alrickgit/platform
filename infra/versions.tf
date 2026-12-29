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
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
  }

  # Partial backend config: the storage account name is passed at init time
  # (see ../backend.hcl.example and the CI workflow), so nothing account-specific is committed.
  # State key: infra.tfstate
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

# Configured from the cluster this same stack creates, so a single apply can build the
# cluster and install Argo CD. The values are unknown until the cluster exists, which the
# helm provider tolerates at plan time. Never replace the cluster without first removing
# the helm releases from state, because the provider would still point at the old API server.
# LAB SHORTCUT: uses the cluster's local admin certificate. Later, switch to Entra ID auth
# (kubelogin) and set local_account_disabled = true on the cluster.
provider "helm" {
  kubernetes = {
    host                   = azurerm_kubernetes_cluster.main.kube_config[0].host
    client_certificate     = base64decode(azurerm_kubernetes_cluster.main.kube_config[0].client_certificate)
    client_key             = base64decode(azurerm_kubernetes_cluster.main.kube_config[0].client_key)
    cluster_ca_certificate = base64decode(azurerm_kubernetes_cluster.main.kube_config[0].cluster_ca_certificate)
  }
}
