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
  description = "Azure region where Managed Identities are deployed."
  type        = string
}

variable "identity_resource_group_name" {
  description = "Name of the Identity Resource Group provisioned by the governance module."
  type        = string
}

variable "tags" {
  description = "Mandatory governance tags applied to all identity resources."
  type        = map(string)
}