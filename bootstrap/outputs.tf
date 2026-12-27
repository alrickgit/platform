output "tfstate_resource_group" {
  value = azurerm_resource_group.state.name
}

output "tfstate_storage_account" {
  value = azurerm_storage_account.state.name
}

output "tfstate_container" {
  value = azurerm_storage_container.state.name
}

output "ci_client_id" {
  description = "Set as the GitHub repo variable AZURE_CLIENT_ID."
  value       = azuread_application.ci.client_id
}

output "tenant_id" {
  description = "Set as the GitHub repo variable AZURE_TENANT_ID."
  value       = data.azurerm_subscription.current.tenant_id
}

output "subscription_id" {
  description = "Set as the GitHub repo variable AZURE_SUBSCRIPTION_ID."
  value       = data.azurerm_subscription.current.subscription_id
}
