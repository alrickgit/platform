data "azurerm_subscription" "current" {}

resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}

# ---------------------------------------------------------------------------
# Remote state storage for every other stack
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "state" {
  name     = "${var.prefix}-tfstate-rg"
  location = var.location
  tags     = var.tags
}

resource "azurerm_storage_account" "state" {
  name                            = "${var.prefix}tfstate${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.state.name
  location                        = azurerm_resource_group.state.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false # use Entra ID auth only (use_azuread_auth in the backend)
  tags                            = var.tags

  blob_properties {
    versioning_enabled = true # lets you recover an earlier state file

    delete_retention_policy {
      days = 14
    }
  }
}

resource "azurerm_storage_container" "state" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.state.id
  container_access_type = "private"
}

# ---------------------------------------------------------------------------
# GitHub Actions identity (OIDC federation, no stored secrets)
# ---------------------------------------------------------------------------
resource "azuread_application" "ci" {
  display_name = "${var.prefix}-github-ci"
}

resource "azuread_service_principal" "ci" {
  client_id = azuread_application.ci.client_id
}

# Pull requests run plan. Pushes to main run apply.
resource "azuread_application_federated_identity_credential" "main" {
  application_id = azuread_application.ci.id
  display_name   = "github-main"
  issuer         = "https://token.actions.githubusercontent.com"
  audiences      = ["api://AzureADTokenExchange"]
  subject        = "repo:${var.github_owner}/${var.github_repo}:ref:refs/heads/main"
}

resource "azuread_application_federated_identity_credential" "pull_request" {
  application_id = azuread_application.ci.id
  display_name   = "github-pull-request"
  issuer         = "https://token.actions.githubusercontent.com"
  audiences      = ["api://AzureADTokenExchange"]
  subject        = "repo:${var.github_owner}/${var.github_repo}:pull_request"
}

# State access.
resource "azurerm_role_assignment" "ci_state" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azuread_service_principal.ci.object_id
}

# LAB SIMPLIFICATION: broad subscription-level rights so the infra stack can create
# resources and role assignments (for example AcrPull). In a real organisation you
# would scope this to specific resource groups and use a custom role. Record this
# trade-off in docs/decisions.md and be ready to explain how you would tighten it.
resource "azurerm_role_assignment" "ci_contributor" {
  scope                = data.azurerm_subscription.current.id
  role_definition_name = "Contributor"
  principal_id         = azuread_service_principal.ci.object_id
}

resource "azurerm_role_assignment" "ci_rbac_admin" {
  scope                = data.azurerm_subscription.current.id
  role_definition_name = "User Access Administrator"
  principal_id         = azuread_service_principal.ci.object_id
}
