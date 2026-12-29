# The infra stack's outputs, read straight from its remote state. This replaces copying the
# resource group, cluster name and OIDC issuer into a second variables file by hand.
# Apply infra first. Until it has been applied, this stack cannot plan.
data "terraform_remote_state" "infra" {
  backend = "azurerm"

  config = {
    resource_group_name  = var.tfstate_resource_group
    storage_account_name = var.tfstate_storage_account
    container_name       = var.tfstate_container
    key                  = var.infra_state_key
    use_azuread_auth     = true
  }
}

locals {
  infra = data.terraform_remote_state.infra.outputs

  resource_group_name = local.infra.resource_group
  aks_cluster_name    = local.infra.aks_name
  oidc_issuer_url     = local.infra.aks_oidc_issuer_url
}
