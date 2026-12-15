variable "project_name" {
  description = "Short alphanumeric project prefix used in Azure CAF resource naming."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,9}$", var.project_name))
    error_message = "project_name must be 3-10 lowercase alphanumeric characters starting with a letter."
  }
}

variable "environment" {
  description = "Deployment environment tier (dev, stg, prod)."
  type        = string

  validation {
    condition     = contains(["dev", "stg", "prod"], var.environment)
    error_message = "environment must be one of: dev, stg, prod."
  }
}

variable "location" {
  description = "Primary Azure region where Landing Zone Resource Groups are deployed."
  type        = string

  validation {
    condition     = contains(var.allowed_locations, var.location)
    error_message = "location must be included in allowed_locations."
  }
}

variable "allowed_locations" {
  description = "List of Azure regions permitted by the Allowed Locations Azure Policy guardrail."
  type        = list(string)

  validation {
    condition     = length(var.allowed_locations) > 0
    error_message = "allowed_locations must contain at least one Azure region."
  }
}

variable "required_tags" {
  description = "Set of mandatory tag keys enforced on all taggable resources via Azure Policy."
  type        = set(string)
  default     = ["Environment", "Owner", "CostCenter", "ManagedBy", "Project"]

  validation {
    condition = length(var.required_tags) > 0 && alltrue([
      for tag_key in var.required_tags : can(regex("^[A-Za-z][A-Za-z0-9_-]{0,30}$", tag_key))
    ])
    error_message = "required_tags must contain at least one valid tag key (1-31 alphanumeric, hyphen, or underscore characters)."
  }
}

variable "tags" {
  description = "Merged governance tag map applied to all Landing Zone Resource Groups."
  type        = map(string)

  validation {
    condition = alltrue([
      for tag_key in var.required_tags : trimspace(lookup(var.tags, tag_key, "")) != ""
    ])
    error_message = "tags must provide non-empty values for every key listed in required_tags."
  }
}

variable "policy_enforcement_mode" {
  description = "Controls whether Azure Policy assignments actively enforce (true) or only evaluate compliance without blocking (false)."
  type        = bool
  default     = true
}

variable "paas_public_access_effect" {
  description = "Azure Policy effect for Storage Account and Key Vault public network access guardrails on the workload Resource Group."
  type        = string
  default     = "Deny"

  validation {
    condition     = contains(["Audit", "Deny", "Disabled"], var.paas_public_access_effect)
    error_message = "paas_public_access_effect must be one of: Audit, Deny, Disabled."
  }
}