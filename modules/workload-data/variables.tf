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
  description = "Azure region where workload data services and Private Endpoints are deployed."
  type        = string
}

variable "workload_resource_group_name" {
  description = "Name of the Workload Resource Group provisioned by the governance module."
  type        = string
}

variable "private_endpoints_subnet_id" {
  description = "ARM resource ID of the dedicated Spoke Private Endpoints subnet."
  type        = string
}

variable "private_dns_zone_ids" {
  description = "Map of Private Link DNS zone names to their ARM resource IDs from the networking module."
  type        = map(string)

  validation {
    condition = (
      contains(keys(var.private_dns_zone_ids), "privatelink.blob.core.windows.net") &&
      contains(keys(var.private_dns_zone_ids), "privatelink.vaultcore.azure.net")
    )
    error_message = "private_dns_zone_ids must include both privatelink.blob.core.windows.net and privatelink.vaultcore.azure.net."
  }
}

variable "workload_identity_principal_id" {
  description = "Entra ID Service Principal Object ID of the workload User-Assigned Managed Identity."
  type        = string
}

variable "storage_replication_type" {
  description = "Replication tier for the workload Storage Account (LRS, ZRS, GRS)."
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "ZRS", "GRS"], var.storage_replication_type)
    error_message = "storage_replication_type must be one of: LRS, ZRS, GRS."
  }
}

variable "tags" {
  description = "Mandatory governance tags applied to all workload data resources."
  type        = map(string)
}