output "teams" {
  description = "What was built for each team. Hand the identity and vault to the team."
  value = {
    for name, t in local.teams : name => {
      namespaces         = [for env in t.environments : "${name}-${env}"]
      repo_url           = t.repo_url
      identity_client_id = azurerm_user_assigned_identity.team[name].client_id
      key_vault          = azurerm_key_vault.team[name].name
      argocd_projects    = ["${name}-bootstrap", name]
    }
  }
}
