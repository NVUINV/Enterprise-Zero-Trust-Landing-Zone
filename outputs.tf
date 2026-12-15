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