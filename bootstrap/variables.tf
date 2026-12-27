variable "subscription_id" {
  description = "Your PERSONAL Azure subscription id. Never an employer subscription."
  type        = string
}

variable "location" {
  description = "Azure region. Pick one with quota for small VMs (check before running)."
  type        = string
  default     = "centralindia"
}

variable "prefix" {
  description = "Short name prefix for resources (lowercase letters and digits)."
  type        = string
  default     = "plab"

  validation {
    condition     = can(regex("^[a-z0-9]{2,8}$", var.prefix))
    error_message = "prefix must be 2-8 lowercase letters or digits."
  }
}

variable "github_owner" {
  description = "GitHub user or org that owns the platform repo (for OIDC federation)."
  type        = string
}

variable "github_repo" {
  description = "Name of the platform repo."
  type        = string
  default     = "platform"
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default = {
    project = "platform-lab"
    owner   = "personal"
    purpose = "learning"
  }
}
