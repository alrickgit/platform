variable "subscription_id" {
  description = "Your PERSONAL Azure subscription id."
  type        = string
}

variable "tfstate_resource_group" {
  description = "Resource group of the remote state storage (bootstrap output: tfstate_resource_group). Used to read the infra stack's outputs."
  type        = string
}

variable "tfstate_storage_account" {
  description = "Remote state storage account (bootstrap output: tfstate_storage_account)."
  type        = string
}

variable "tfstate_container" {
  description = "Remote state container (bootstrap output: tfstate_container)."
  type        = string
  default     = "tfstate"
}

variable "infra_state_key" {
  description = "State file name of the infra stack."
  type        = string
  default     = "infra.tfstate"
}

variable "prefix" {
  description = "Short name prefix, the same one used by the infra stack."
  type        = string
  default     = "plab"

  validation {
    condition     = can(regex("^[a-z0-9]{2,8}$", var.prefix))
    error_message = "prefix must be 2-8 lowercase letters or digits."
  }
}

variable "github_owner" {
  description = "GitHub user or org that owns the team app repos."
  type        = string
}

variable "teams_dir" {
  description = "Folder with one YAML file per team. Files starting with an underscore are ignored."
  type        = string
  default     = "../teams"
}

variable "team_repo_revision" {
  description = "Branch or ref Argo CD tracks in each team's app repo."
  type        = string
  default     = "HEAD"
}

variable "argocd_apps_chart_version" {
  description = "argocd-apps Helm chart version (creates each team's Argo CD projects and bootstrap apps)."
  type        = string
  default     = "2.0.10"
}

variable "ingress_namespace" {
  description = "Namespace of the ingress controller. Team pods accept traffic from it."
  type        = string
  default     = "traefik"
}

variable "monitoring_namespace" {
  description = "Namespace of the monitoring stack. Team pods accept scrapes from it."
  type        = string
  default     = "monitoring"
}
