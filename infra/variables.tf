variable "subscription_id" {
  description = "Your PERSONAL Azure subscription id."
  type        = string
}

variable "location" {
  description = "Azure region. Must match a region where you have VM quota."
  type        = string
  default     = "centralindia"
}

variable "prefix" {
  description = "Short name prefix (lowercase letters and digits)."
  type        = string
  default     = "plab"

  validation {
    condition     = can(regex("^[a-z0-9]{2,8}$", var.prefix))
    error_message = "prefix must be 2-8 lowercase letters or digits."
  }
}

variable "environment" {
  description = "Environment name used in resource names and tags."
  type        = string
  default     = "dev"
}

variable "kubernetes_version" {
  description = "AKS Kubernetes version. Leave null for the region default. Keep it one minor behind latest if you want an upgrade to practise on Day 6."
  type        = string
  default     = null
}

variable "node_vm_size" {
  description = "Node size. Check availability and quota in your region first."
  type        = string
  default     = "Standard_B2s"
}

variable "node_count" {
  description = "Number of nodes in the default pool."
  type        = number
  default     = 2

  validation {
    condition     = var.node_count >= 1 && var.node_count <= 4
    error_message = "Keep node_count between 1 and 4 to protect your budget."
  }
}

variable "use_cilium" {
  description = "Use the Cilium dataplane with Azure CNI Overlay. Set false for plain Azure CNI Overlay with the Azure network policy engine."
  type        = bool
  default     = true
}

variable "vnet_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "node_subnet_cidr" {
  type    = string
  default = "10.20.1.0/24"
}

variable "pod_cidr" {
  description = "Overlay pod network. Must not overlap the VNet or service CIDR."
  type        = string
  default     = "10.244.0.0/16"
}

variable "service_cidr" {
  type    = string
  default = "10.30.0.0/16"
}

variable "dns_service_ip" {
  type    = string
  default = "10.30.0.10"
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "extra_tags" {
  description = "Extra tags merged into the standard tags."
  type        = map(string)
  default     = {}
}

# ---------------------------------------------------------------------------
# GitOps bootstrap (Argo CD)
# ---------------------------------------------------------------------------
variable "github_owner" {
  description = "GitHub user or org that owns the platform repo. Shared with the bootstrap and tenancy stacks through platform.tfvars."
  type        = string
}

variable "github_repo" {
  description = "Name of the platform repo."
  type        = string
  default     = "platform"
}

variable "gitops_repo_url" {
  description = "Git URL Argo CD reads. Leave null to use https://github.com/<github_owner>/<github_repo>.git. The repo must be PUBLIC unless you add repository credentials to Argo CD."
  type        = string
  default     = null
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
