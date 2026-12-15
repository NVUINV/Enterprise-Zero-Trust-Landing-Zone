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
  description = "Azure region where Hub and Spoke network resources are deployed."
  type        = string
}

variable "hub_resource_group_name" {
  description = "Name of the Hub Resource Group provisioned by the governance module."
  type        = string
}

variable "spoke_resource_group_name" {
  description = "Name of the Spoke Resource Group provisioned by the governance module."
  type        = string
}

variable "hub_vnet_address_space" {
  description = "CIDR address space for the Hub Virtual Network."
  type        = list(string)
  default     = ["10.0.0.0/16"]

  validation {
    condition     = length(var.hub_vnet_address_space) > 0 && alltrue([for cidr in var.hub_vnet_address_space : can(cidrhost(cidr, 0))])
    error_message = "hub_vnet_address_space must contain at least one valid CIDR block."
  }
}

variable "hub_firewall_subnet_prefix" {
  description = "CIDR prefix for AzureFirewallSubnet (must be /26 or larger)."
  type        = string
  default     = "10.0.1.0/26"

  validation {
    condition     = can(cidrnetmask(var.hub_firewall_subnet_prefix)) && tonumber(split("/", var.hub_firewall_subnet_prefix)[1]) <= 26
    error_message = "hub_firewall_subnet_prefix must be a valid CIDR block of /26 or larger (e.g., 10.0.1.0/26)."
  }
}

variable "hub_shared_subnet_prefix" {
  description = "CIDR prefix for the Hub shared infrastructure subnet."
  type        = string
  default     = "10.0.2.0/26"

  validation {
    condition     = can(cidrnetmask(var.hub_shared_subnet_prefix))
    error_message = "hub_shared_subnet_prefix must be a valid CIDR block."
  }
}

variable "spoke_vnet_address_space" {
  description = "CIDR address space for the Workload Spoke Virtual Network."
  type        = list(string)
  default     = ["10.1.0.0/16"]

  validation {
    condition     = length(var.spoke_vnet_address_space) > 0 && alltrue([for cidr in var.spoke_vnet_address_space : can(cidrhost(cidr, 0))])
    error_message = "spoke_vnet_address_space must contain at least one valid CIDR block."
  }
}

variable "spoke_workload_subnet_prefix" {
  description = "CIDR prefix for the Spoke workload compute subnet."
  type        = string
  default     = "10.1.1.0/24"

  validation {
    condition     = can(cidrnetmask(var.spoke_workload_subnet_prefix))
    error_message = "spoke_workload_subnet_prefix must be a valid CIDR block."
  }
}

variable "spoke_private_endpoints_subnet_prefix" {
  description = "CIDR prefix for the dedicated Spoke Private Endpoints subnet."
  type        = string
  default     = "10.1.2.0/24"

  validation {
    condition     = can(cidrnetmask(var.spoke_private_endpoints_subnet_prefix))
    error_message = "spoke_private_endpoints_subnet_prefix must be a valid CIDR block."
  }
}

variable "firewall_sku_tier" {
  description = "Azure Firewall SKU tier (Standard or Premium)."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium"], var.firewall_sku_tier)
    error_message = "firewall_sku_tier must be either Standard or Premium."
  }
}

variable "availability_zones" {
  description = "List of Azure Availability Zones for Azure Firewall and its Public IP."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "private_dns_zones" {
  description = "Set of Azure Private Link DNS zones to provision and link to Hub and Spoke VNets."
  type        = set(string)
  default = [
    "privatelink.blob.core.windows.net",
    "privatelink.vaultcore.azure.net",
  ]
}

variable "tags" {
  description = "Mandatory governance tags applied to all taggable networking resources."
  type        = map(string)
}