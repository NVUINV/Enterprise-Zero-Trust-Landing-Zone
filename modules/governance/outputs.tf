output "resource_groups" {
  description = "Map of Landing Zone Resource Groups with their IDs, names, and locations."
  value = {
    for key, rg in azurerm_resource_group.this : key => {
      id       = rg.id
      name     = rg.name
      location = rg.location
    }
  }
}

output "resource_group_names" {
  description = "Map of Landing Zone layer keys (hub, spoke, identity, workload) to Resource Group names."
  value = {
    for key, rg in azurerm_resource_group.this : key => rg.name
  }
}

output "resource_group_ids" {
  description = "Map of Landing Zone layer keys (hub, spoke, identity, workload) to Resource Group ARM IDs."
  value = {
    for key, rg in azurerm_resource_group.this : key => rg.id
  }
}

output "policy_assignment_ids" {
  description = "IDs of all Azure Policy guardrail assignments created by the governance module."
  value = {
    allowed_locations = {
      for key, pa in azurerm_resource_group_policy_assignment.allowed_locations : key => pa.id
    }
    require_tags = {
      for key, pa in azurerm_resource_group_policy_assignment.require_tags : key => pa.id
    }
    deny_storage_public_access  = azurerm_resource_group_policy_assignment.deny_storage_public_access.id
    deny_keyvault_public_access = azurerm_resource_group_policy_assignment.deny_keyvault_public_access.id
  }
}