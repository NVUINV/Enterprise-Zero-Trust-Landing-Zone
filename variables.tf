# ------------------------------------------------------------------------------
# Core & Governance
# ------------------------------------------------------------------------------

variable "project_name" {
  description = "Short lowercase project prefix used in Cloud Adoption Framework (CAF) resource naming."
  type        = string
  default     = "eztlz"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,9}$", var.project_name))
    error_message = "project_name must be 3-10 lowercase alphanumeric characters starting with a letter."
  }
}

variable "environment" {
  description = "Deployment environment identifier."
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "stg", "prod"], var.environment)
    error_message = "environment must be one of: dev, stg, prod."
  }
}

variable "location" {
  description = "Primary Azure region for all landing zone resources."
  type        = string
  default     = "centralindia"

  validation {
    condition     = contains(var.allowed_locations, var.location)
    error_message = "location must be included in allowed_locations so Azure Policy guardrails do not block deployment."
  }
}

variable "allowed_locations" {
  description = "List of Azure regions permitted by the Azure Policy allowed-locations guardrail."
  type        = list(string)
  default     = ["centralindia", "southindia"]

  validation {
    condition     = length(var.allowed_locations) > 0
    error_message = "allowed_locations must contain at least one Azure region."
  }
}

variable "owner" {
  description = "Mandatory Owner tag value enforced by governance policy."
  type        = string
  default     = "Platform-Engineering"

  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "owner tag cannot be empty."
  }
}

variable "cost_center" {
  description = "Mandatory CostCenter tag value enforced by governance policy."
  type        = string
  default     = "CC-1001"

  validation {
    condition     = can(regex("^CC-[0-9]{4}$", var.cost_center))
    error_message = "cost_center must follow the format CC-0000 (e.g., CC-1001)."
  }
}

variable "unique_suffix" {
  description = "Optional 4-6 char lowercase alphanumeric suffix for globally unique resources (Storage, Key Vault). If null, derived deterministically from subscription ID."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition     = var.unique_suffix == null ? true : can(regex("^[a-z0-9]{4,6}$", var.unique_suffix))
    error_message = "unique_suffix must be null or 4-6 lowercase alphanumeric characters."
  }
}

variable "additional_tags" {
  description = "Optional extra tags merged with mandatory governance tags."
  type        = map(string)
  default     = {}
}

# ------------------------------------------------------------------------------
# Networking (Hub-and-Spoke & Azure Firewall)
# ------------------------------------------------------------------------------

variable "hub_vnet_address_space" {
  description = "CIDR block for the Hub Virtual Network."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.hub_vnet_address_space, 0))
    error_message = "hub_vnet_address_space must be a valid IPv4 CIDR block."
  }
}

variable "hub_firewall_subnet_prefix" {
  description = "CIDR block for AzureFirewallSubnet inside the Hub VNet (minimum /26 required by Azure)."
  type        = string
  default     = "10.0.1.0/26"

  validation {
    condition     = can(cidrhost(var.hub_firewall_subnet_prefix, 0)) && tonumber(split("/", var.hub_firewall_subnet_prefix)[1]) <= 26
    error_message = "hub_firewall_subnet_prefix must be a valid CIDR block with prefix length /26 or larger (e.g., /26, /25, /24)."
  }
}

variable "hub_management_subnet_prefix" {
  description = "CIDR block for the Hub shared management/jump subnet."
  type        = string
  default     = "10.0.2.0/24"

  validation {
    condition     = can(cidrhost(var.hub_management_subnet_prefix, 0))
    error_message = "hub_management_subnet_prefix must be a valid IPv4 CIDR block."
  }
}

variable "spoke_vnet_address_space" {
  description = "CIDR block for the Workload Spoke Virtual Network."
  type        = string
  default     = "10.1.0.0/16"

  validation {
    condition     = can(cidrhost(var.spoke_vnet_address_space, 0))
    error_message = "spoke_vnet_address_space must be a valid IPv4 CIDR block."
  }
}

variable "spoke_app_subnet_prefix" {
  description = "CIDR block for the Spoke application workload subnet (egress forced through Hub Azure Firewall)."
  type        = string
  default     = "10.1.1.0/24"

  validation {
    condition     = can(cidrhost(var.spoke_app_subnet_prefix, 0))
    error_message = "spoke_app_subnet_prefix must be a valid IPv4 CIDR block."
  }
}

variable "spoke_private_endpoint_subnet_prefix" {
  description = "CIDR block for the dedicated Spoke Private Endpoint subnet."
  type        = string
  default     = "10.1.2.0/24"

  validation {
    condition     = can(cidrhost(var.spoke_private_endpoint_subnet_prefix, 0))
    error_message = "spoke_private_endpoint_subnet_prefix must be a valid IPv4 CIDR block."
  }
}

variable "firewall_sku_tier" {
  description = "Azure Firewall SKU tier."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium"], var.firewall_sku_tier)
    error_message = "firewall_sku_tier must be either Standard or Premium."
  }
}

variable "enable_firewall_dns_proxy" {
  description = "Enable DNS Proxy on Azure Firewall Policy so spoke workloads can resolve FQDNs and Private DNS Zones through the Hub."
  type        = bool
  default     = true
}

# ------------------------------------------------------------------------------
# Workload Data (Key Vault & Storage)
# ------------------------------------------------------------------------------

variable "storage_account_replication_type" {
  description = "Replication tier for the workload Storage Account."
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "ZRS", "GRS", "GZRS"], var.storage_account_replication_type)
    error_message = "storage_account_replication_type must be one of: LRS, ZRS, GRS, GZRS."
  }
}

variable "key_vault_sku_name" {
  description = "SKU tier for the workload Key Vault."
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "premium"], var.key_vault_sku_name)
    error_message = "key_vault_sku_name must be either standard or premium."
  }
}

variable "key_vault_soft_delete_retention_days" {
  description = "Number of days to retain soft-deleted Key Vault objects (7-90)."
  type        = number
  default     = 7

  validation {
    condition     = var.key_vault_soft_delete_retention_days >= 7 && var.key_vault_soft_delete_retention_days <= 90
    error_message = "key_vault_soft_delete_retention_days must be between 7 and 90."
  }
}