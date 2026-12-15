terraform {
  required_version = ">= 1.10.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.15.0"
    }
  }
}

locals {
  # CAF-aligned Resource Group map separating Connectivity, Identity, and Workload layers
  resource_groups = {
    hub = {
      name    = "rg-${var.project_name}-hub-${var.environment}"
      purpose = "Hub Networking, Azure Firewall, and Private DNS"
    }
    spoke = {
      name    = "rg-${var.project_name}-spoke-${var.environment}"
      purpose = "Spoke Networking, NSGs, and Forced-Tunnel UDRs"
    }
    identity = {
      name    = "rg-${var.project_name}-identity-${var.environment}"
      purpose = "User-Assigned Managed Identities"
    }
    workload = {
      name    = "rg-${var.project_name}-workload-${var.environment}"
      purpose = "Zero-Trust PaaS Data Services and Private Endpoints"
    }
  }

  # Flatten (Resource Groups x Required Tags) into a static plan-time map for for_each
  rg_tag_policy_pairs = {
    for pair in flatten([
      for rg_key in keys(local.resource_groups) : [
        for tag_name in var.required_tags : {
          key      = "${rg_key}-${lower(tag_name)}"
          rg_key   = rg_key
          tag_name = tag_name
        }
      ]
    ]) : pair.key => pair
  }
}

# ------------------------------------------------------------------------------
# Landing Zone Resource Groups
# ------------------------------------------------------------------------------
resource "azurerm_resource_group" "this" {
  for_each = local.resource_groups

  name     = each.value.name
  location = var.location
  tags     = merge(var.tags, { Layer = title(each.key) })
}

# ------------------------------------------------------------------------------
# Built-In Azure Policy Definitions (Zero Hardcoded GUIDs)
# ------------------------------------------------------------------------------
data "azurerm_policy_definition_built_in" "allowed_locations" {
  display_name = "Allowed locations"
}

data "azurerm_policy_definition_built_in" "require_tag_on_resources" {
  display_name = "Require a tag on resources"
}

data "azurerm_policy_definition_built_in" "deny_storage_public_access" {
  display_name = "Storage accounts should disable public network access"
}

data "azurerm_policy_definition_built_in" "deny_keyvault_public_access" {
  display_name = "Azure Key Vault should disable public network access"
}

# ------------------------------------------------------------------------------
# Guardrail 1: Geo-Compliance (Allowed Locations across all Landing Zone RGs)
# ------------------------------------------------------------------------------
resource "azurerm_resource_group_policy_assignment" "allowed_locations" {
  for_each = azurerm_resource_group.this

  name                 = "pa-allowed-locations"
  display_name         = "Enforce Allowed Locations (${title(each.key)})"
  description          = "Restricts resource deployments in ${each.value.name} to approved geo-compliance regions."
  resource_group_id    = each.value.id
  policy_definition_id = data.azurerm_policy_definition_built_in.allowed_locations.id
  enforce              = var.policy_enforcement_mode

  parameters = jsonencode({
    listOfAllowedLocations = {
      value = var.allowed_locations
    }
  })

  non_compliance_message {
    content = "Deployment blocked: resources in ${each.value.name} must be deployed only in approved regions (${join(", ", var.allowed_locations)})."
  }
}

# ------------------------------------------------------------------------------
# Guardrail 2: FinOps & Governance Tag Enforcement (all Landing Zone RGs)
# ------------------------------------------------------------------------------
resource "azurerm_resource_group_policy_assignment" "require_tags" {
  for_each = local.rg_tag_policy_pairs

  name                 = "pa-req-tag-${lower(each.value.tag_name)}"
  display_name         = "Require Tag '${each.value.tag_name}' (${title(each.value.rg_key)})"
  description          = "Denies creation of taggable resources missing the mandatory '${each.value.tag_name}' governance tag."
  resource_group_id    = azurerm_resource_group.this[each.value.rg_key].id
  policy_definition_id = data.azurerm_policy_definition_built_in.require_tag_on_resources.id
  enforce              = var.policy_enforcement_mode

  parameters = jsonencode({
    tagName = {
      value = each.value.tag_name
    }
  })

  non_compliance_message {
    content = "Deployment blocked: all resources in this Landing Zone must include the mandatory '${each.value.tag_name}' governance tag."
  }
}

# ------------------------------------------------------------------------------
# Guardrail 3: Zero-Trust PaaS Public Network Access Prevention (Workload RG)
# ------------------------------------------------------------------------------
resource "azurerm_resource_group_policy_assignment" "deny_storage_public_access" {
  name                 = "pa-deny-storage-public-access"
  display_name         = "Deny Public Network Access on Storage Accounts"
  description          = "Enforces Zero-Trust private-only access on all Storage Accounts in the workload layer."
  resource_group_id    = azurerm_resource_group.this["workload"].id
  policy_definition_id = data.azurerm_policy_definition_built_in.deny_storage_public_access.id
  enforce              = var.policy_enforcement_mode

  parameters = jsonencode({
    effect = {
      value = var.paas_public_access_effect
    }
  })

  non_compliance_message {
    content = "Deployment blocked: Storage Accounts in the Zero-Trust workload layer must disable public network access and use Private Endpoints."
  }
}

resource "azurerm_resource_group_policy_assignment" "deny_keyvault_public_access" {
  name                 = "pa-deny-keyvault-public-access"
  display_name         = "Deny Public Network Access on Key Vaults"
  description          = "Enforces Zero-Trust private-only access on all Key Vaults in the workload layer."
  resource_group_id    = azurerm_resource_group.this["workload"].id
  policy_definition_id = data.azurerm_policy_definition_built_in.deny_keyvault_public_access.id
  enforce              = var.policy_enforcement_mode

  parameters = jsonencode({
    effect = {
      value = var.paas_public_access_effect
    }
  })

  non_compliance_message {
    content = "Deployment blocked: Key Vaults in the Zero-Trust workload layer must disable public network access and use Private Endpoints."
  }
}