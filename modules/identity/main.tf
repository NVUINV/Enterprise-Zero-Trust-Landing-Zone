terraform {
  required_version = ">= 1.10.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.15.0"
    }
  }
}

# ------------------------------------------------------------------------------
# User-Assigned Managed Identity for Spoke Workloads (Zero-Secret Entra ID Auth)
# ------------------------------------------------------------------------------
resource "azurerm_user_assigned_identity" "workload" {
  name                = "uami-${var.project_name}-workload-${var.environment}"
  location            = var.location
  resource_group_name = var.identity_resource_group_name
  tags                = merge(var.tags, { Layer = "Identity" })
}