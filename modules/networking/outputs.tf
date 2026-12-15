output "hub_vnet_id" {
  description = "ARM resource ID of the Hub Virtual Network."
  value       = azurerm_virtual_network.hub.id
}

output "hub_vnet_name" {
  description = "Name of the Hub Virtual Network."
  value       = azurerm_virtual_network.hub.name
}

output "spoke_vnet_id" {
  description = "ARM resource ID of the Workload Spoke Virtual Network."
  value       = azurerm_virtual_network.spoke.id
}

output "spoke_vnet_name" {
  description = "Name of the Workload Spoke Virtual Network."
  value       = azurerm_virtual_network.spoke.name
}

output "subnet_ids" {
  description = "Map of subnet keys to ARM resource IDs across Hub and Spoke VNets."
  value = {
    hub_firewall            = azurerm_subnet.hub_firewall.id
    hub_shared              = azurerm_subnet.hub_shared.id
    spoke_workload          = azurerm_subnet.spoke_workload.id
    spoke_private_endpoints = azurerm_subnet.spoke_private_endpoints.id
  }
}

output "firewall_id" {
  description = "ARM resource ID of the Hub Azure Firewall."
  value       = azurerm_firewall.this.id
}

output "firewall_private_ip" {
  description = "Private IP address of the Hub Azure Firewall used as the forced-tunnel next hop."
  value       = azurerm_firewall.this.ip_configuration[0].private_ip_address
}

output "firewall_public_ip" {
  description = "Static Standard Public IP address of the Hub Azure Firewall."
  value       = azurerm_public_ip.firewall.ip_address
}

output "private_dns_zone_ids" {
  description = "Map of Private Link DNS zone names to their ARM resource IDs."
  value = {
    for zone_name, zone in azurerm_private_dns_zone.this : zone_name => zone.id
  }
}