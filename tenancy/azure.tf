# Names come from the infra stack's outputs (see remote.tf).
data "azurerm_kubernetes_cluster" "main" {
  name                = local.aks_cluster_name
  resource_group_name = local.resource_group_name
}

data "azurerm_resource_group" "main" {
  name = local.resource_group_name
}

data "azurerm_client_config" "current" {}

# Guard rails on the YAML. The JSON Schema in CI catches most mistakes with friendlier
# messages. These checks are the backstop if someone runs Terraform by hand.
resource "terraform_data" "team_checks" {
  for_each = local.teams

  lifecycle {
    precondition {
      condition     = can(regex("^[a-z][a-z0-9]{2,9}$", each.key))
      error_message = "Team '${each.key}': name must be 3-10 lowercase letters or digits, starting with a letter."
    }
    precondition {
      condition     = length(each.value.owners) > 0
      error_message = "Team '${each.key}': list at least one owner."
    }
    precondition {
      condition     = length(each.value.environments) > 0 && alltrue([for e in each.value.environments : contains(["dev", "prod"], e)])
      error_message = "Team '${each.key}': environments must be a non-empty list drawn from dev and prod."
    }
  }
}

# ---------------------------------------------------------------------------
# One managed identity and one Key Vault per team. A vault per team gives real isolation,
# because Key Vault RBAC cannot grant access to "secrets starting with payments-".
# ---------------------------------------------------------------------------
resource "azurerm_user_assigned_identity" "team" {
  for_each = local.teams

  name                = "${var.prefix}-${each.key}-id"
  resource_group_name = data.azurerm_resource_group.main.name
  location            = data.azurerm_resource_group.main.location
  tags                = merge(local.common_tags, { team = each.key })

  depends_on = [terraform_data.team_checks]
}

resource "random_string" "vault_suffix" {
  for_each = local.teams

  length  = 5
  upper   = false
  special = false
}

resource "azurerm_key_vault" "team" {
  for_each = local.teams

  # Vault names are limited to 24 characters, so the readable part is truncated, never the suffix.
  name                       = "${substr("${var.prefix}${each.key}", 0, 17)}kv${random_string.vault_suffix[each.key].result}"
  location                   = data.azurerm_resource_group.main.location
  resource_group_name        = data.azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
  purge_protection_enabled   = false # lab only. Turn on in anything real.
  tags                       = merge(local.common_tags, { team = each.key })
}

resource "azurerm_role_assignment" "team_reads_own_secrets" {
  for_each = local.teams

  scope                = azurerm_key_vault.team[each.key].id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.team[each.key].principal_id
}

# Lets pods using the "workload" service account in a team namespace act as that team's identity.
resource "azurerm_federated_identity_credential" "team_env" {
  for_each = local.team_envs

  name                = each.key
  resource_group_name = data.azurerm_resource_group.main.name
  parent_id           = azurerm_user_assigned_identity.team[each.value.team].id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = local.oidc_issuer_url
  subject             = "system:serviceaccount:${each.value.namespace}:workload"
}
