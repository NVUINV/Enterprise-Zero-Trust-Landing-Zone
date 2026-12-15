output "governance_resource_group_names" {
  description = "Map of Landing Zone layer keys (hub, spoke, identity, workload) to CAF Resource Group names."
  value       = module.governance.resource_group_names
}

output "governance_resource_group_ids" {
  description = "Map of Landing Zone layer keys (hub, spoke, identity, workload) to Resource Group ARM IDs."
  value       = module.governance.resource_group_ids
}

output "governance_policy_assignment_ids" {
  description = "IDs of all Azure Policy guardrail assignments created in the governance layer."
  value       = module.governance.policy_assignment_ids
}

output "networking_vnet_ids" {
  description = "ARM resource IDs of the Hub and Spoke Virtual Networks."
  value = {
    hub   = module.networking.hub_vnet_id
    spoke = module.networking.spoke_vnet_id
  }
}

output "networking_subnet_ids" {
  description = "Map of subnet keys to ARM resource IDs across Hub and Spoke VNets."
  value       = module.networking.subnet_ids
}

output "networking_firewall_private_ip" {
  description = "Private IP address of the Hub Azure Firewall used as the forced-tunnel next hop."
  value       = module.networking.firewall_private_ip
}

output "networking_private_dns_zone_ids" {
  description = "Map of Private Link DNS zone names to their ARM resource IDs."
  value       = module.networking.private_dns_zone_ids
}

output "identity_workload_uami" {
  description = "Identifiers for the workload User-Assigned Managed Identity."
  value = {
    id           = module.identity.workload_identity_id
    name         = module.identity.workload_identity_name
    principal_id = module.identity.workload_identity_principal_id
    client_id    = module.identity.workload_identity_client_id
  }
}

output "workload_data_endpoints" {
  description = "Private endpoint FQDNs and private IP addresses for workload Storage and Key Vault."
  value = {
    storage_account_name          = module.workload_data.storage_account_name
    storage_primary_blob_endpoint = module.workload_data.storage_primary_blob_endpoint
    storage_private_endpoint_ip   = module.workload_data.storage_private_endpoint_ip
    key_vault_name                = module.workload_data.key_vault_name
    key_vault_uri                 = module.workload_data.key_vault_uri
    key_vault_private_endpoint_ip = module.workload_data.key_vault_private_endpoint_ip
  }
}