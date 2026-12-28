output "argocd_namespace" {
  value = helm_release.argocd.namespace
}

output "argocd_access_hint" {
  description = "How to reach the UI and get the first admin password."
  value       = <<-EOT
    kubectl -n argocd port-forward svc/argocd-server 8080:443
    kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}"   (base64-decode it, then delete the secret)
  EOT
}
