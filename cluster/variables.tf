variable "subscription_id" {
  description = "Your PERSONAL Azure subscription id."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group of the AKS cluster (infra output: resource_group)."
  type        = string
}

variable "aks_cluster_name" {
  description = "AKS cluster name (infra output: aks_name)."
  type        = string
}

variable "argocd_chart_version" {
  description = "argo-cd Helm chart version. Pinned on purpose. Upgrade deliberately, not by accident."
  type        = string
  default     = "10.20.14"
}

variable "argocd_apps_chart_version" {
  description = "argocd-apps Helm chart version (creates the root Application)."
  type        = string
  default     = "2.0.10"
}

variable "gitops_repo_url" {
  description = "Git URL of this platform repo, where gitops/addons lives. Use a PUBLIC repo, or add repository credentials to Argo CD first."
  type        = string
}

variable "gitops_revision" {
  description = "Branch, tag or commit Argo CD tracks."
  type        = string
  default     = "main"
}

variable "gitops_addons_path" {
  description = "Folder inside the repo holding the add-on Application manifests."
  type        = string
  default     = "gitops/addons"
}
