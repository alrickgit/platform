output "resource_group" {
  value = azurerm_resource_group.main.name
}

output "aks_name" {
  value = azurerm_kubernetes_cluster.main.name
}

output "aks_oidc_issuer_url" {
  description = "Used later to create federated credentials for workload identity."
  value       = azurerm_kubernetes_cluster.main.oidc_issuer_url
}

output "acr_name" {
  value = azurerm_container_registry.main.name
}

output "acr_login_server" {
  value = azurerm_container_registry.main.login_server
}

output "key_vault_name" {
  value = azurerm_key_vault.main.name
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

output "argocd_namespace" {
  description = "Namespace Argo CD runs in. The tenancy stack creates its per-team projects and Applications here."
  value       = helm_release.argocd.namespace
}

output "argocd_access_hint" {
  description = "How to reach the UI and get the first admin password."
  value       = <<-EOT
    kubectl -n argocd port-forward svc/argocd-server 8080:443
    kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}"   (base64-decode it, then delete the secret)
  EOT
}

output "get_credentials_command" {
  description = "Run this to point kubectl at the cluster."
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.main.name} --name ${azurerm_kubernetes_cluster.main.name}"
}
