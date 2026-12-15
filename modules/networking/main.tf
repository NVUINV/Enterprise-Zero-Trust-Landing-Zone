terraform {
  required_version = ">= 1.10.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.15.0"
    }
  }
}

# ==============================================================================
# 1. Hub & Spoke Virtual Networks and Subnets
# ==============================================================================
resource "azurerm_virtual_network" "hub" {
  name                = "vnet-${var.project_name}-hub-${var.environment}"
  location            = var.location
  resource_group_name = var.hub_resource_group_name
  address_space       = var.hub_vnet_address_space
  tags                = merge(var.tags, { Layer = "Hub-Network" })
}

# Azure mandates the exact subnet name 'AzureFirewallSubnet' and forbids NSGs on it
resource "azurerm_subnet" "hub_firewall" {
  name                 = "AzureFirewallSubnet"
  resource_group_name  = var.hub_resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.hub_firewall_subnet_prefix]
}

resource "azurerm_subnet" "hub_shared" {
  name                 = "snet-${var.project_name}-hub-shared-${var.environment}"
  resource_group_name  = var.hub_resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.hub_shared_subnet_prefix]
}

resource "azurerm_virtual_network" "spoke" {
  name                = "vnet-${var.project_name}-spoke-${var.environment}"
  location            = var.location
  resource_group_name = var.spoke_resource_group_name
  address_space       = var.spoke_vnet_address_space
  tags                = merge(var.tags, { Layer = "Spoke-Network" })
}

resource "azurerm_subnet" "spoke_workload" {
  name                 = "snet-${var.project_name}-workload-${var.environment}"
  resource_group_name  = var.spoke_resource_group_name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [var.spoke_workload_subnet_prefix]
}

resource "azurerm_subnet" "spoke_private_endpoints" {
  name                              = "snet-${var.project_name}-pe-${var.environment}"
  resource_group_name               = var.spoke_resource_group_name
  virtual_network_name              = azurerm_virtual_network.spoke.name
  address_prefixes                  = [var.spoke_private_endpoints_subnet_prefix]
  private_endpoint_network_policies = "Enabled"
}

# ==============================================================================
# 2. Bidirectional Hub <-> Spoke VNet Peering
# ==============================================================================
resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  name                         = "peer-${var.project_name}-hub-to-spoke-${var.environment}"
  resource_group_name          = var.hub_resource_group_name
  virtual_network_name         = azurerm_virtual_network.hub.name
  remote_virtual_network_id    = azurerm_virtual_network.spoke.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = false
  use_remote_gateways          = false
}

resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                         = "peer-${var.project_name}-spoke-to-hub-${var.environment}"
  resource_group_name          = var.spoke_resource_group_name
  virtual_network_name         = azurerm_virtual_network.spoke.name
  remote_virtual_network_id    = azurerm_virtual_network.hub.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = false
  use_remote_gateways          = false
}

# ==============================================================================
# 3. Azure Firewall, Firewall Policy & Standard Static Public IP
# ==============================================================================
resource "azurerm_public_ip" "firewall" {
  name                = "pip-${var.project_name}-afw-${var.environment}"
  location            = var.location
  resource_group_name = var.hub_resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.availability_zones
  tags                = merge(var.tags, { Layer = "Hub-Network" })
}

resource "azurerm_firewall_policy" "this" {
  name                     = "afwp-${var.project_name}-hub-${var.environment}"
  resource_group_name      = var.hub_resource_group_name
  location                 = var.location
  sku                      = var.firewall_sku_tier
  threat_intelligence_mode = "Deny"
  tags                     = merge(var.tags, { Layer = "Hub-Network" })

  dns {
    proxy_enabled = true
  }
}

resource "azurerm_firewall_policy_rule_collection_group" "zero_trust_baseline" {
  name               = "rcg-zero-trust-baseline"
  firewall_policy_id = azurerm_firewall_policy.this.id
  priority           = 100

  network_rule_collection {
    name     = "nrc-core-infrastructure"
    priority = 100
    action   = "Allow"

    rule {
      name                  = "allow-spoke-dns-resolution"
      protocols             = ["UDP", "TCP"]
      source_addresses      = var.spoke_vnet_address_space
      destination_addresses = concat(["168.63.129.16"], var.hub_vnet_address_space)
      destination_ports     = ["53"]
    }

    rule {
      name                  = "allow-spoke-ntp-time-sync"
      protocols             = ["UDP"]
      source_addresses      = var.spoke_vnet_address_space
      destination_addresses = ["*"]
      destination_ports     = ["123"]
    }
  }

  application_rule_collection {
    name     = "arc-curated-https-egress"
    priority = 200
    action   = "Allow"

    rule {
      name = "allow-azure-platform-endpoints"
      protocols {
        type = "Https"
        port = 443
      }
      source_addresses = var.spoke_vnet_address_space
      destination_fqdns = [
        "*.microsoft.com",
        "*.windows.net",
        "*.azure.com",
        "*.login.microsoftonline.com",
      ]
    }
  }
}

resource "azurerm_firewall" "this" {
  name                = "afw-${var.project_name}-hub-${var.environment}"
  location            = var.location
  resource_group_name = var.hub_resource_group_name
  sku_name            = "AZFW_VNet"
  sku_tier            = var.firewall_sku_tier
  firewall_policy_id  = azurerm_firewall_policy.this.id
  zones               = var.availability_zones
  tags                = merge(var.tags, { Layer = "Hub-Network" })

  ip_configuration {
    name                 = "ipconfig-hub"
    subnet_id            = azurerm_subnet.hub_firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }
}

# ==============================================================================
# 4. Defense-in-Depth Network Security Groups (NSGs)
# ==============================================================================
resource "azurerm_network_security_group" "hub_shared" {
  name                = "nsg-${var.project_name}-hub-shared-${var.environment}"
  location            = var.location
  resource_group_name = var.hub_resource_group_name
  tags                = merge(var.tags, { Layer = "Hub-Network" })

  security_rule {
    name                       = "deny-inbound-internet"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "hub_shared" {
  subnet_id                 = azurerm_subnet.hub_shared.id
  network_security_group_id = azurerm_network_security_group.hub_shared.id
}

resource "azurerm_network_security_group" "spoke_workload" {
  name                = "nsg-${var.project_name}-workload-${var.environment}"
  location            = var.location
  resource_group_name = var.spoke_resource_group_name
  tags                = merge(var.tags, { Layer = "Spoke-Network" })

  security_rule {
    name                       = "deny-inbound-internet"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "spoke_workload" {
  subnet_id                 = azurerm_subnet.spoke_workload.id
  network_security_group_id = azurerm_network_security_group.spoke_workload.id
}

resource "azurerm_network_security_group" "spoke_private_endpoints" {
  name                = "nsg-${var.project_name}-pe-${var.environment}"
  location            = var.location
  resource_group_name = var.spoke_resource_group_name
  tags                = merge(var.tags, { Layer = "Spoke-Network" })

  security_rule {
    name                       = "allow-workload-https-to-pe"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = var.spoke_workload_subnet_prefix
    destination_address_prefix = var.spoke_private_endpoints_subnet_prefix
  }

  security_rule {
    name                       = "deny-all-other-inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "spoke_private_endpoints" {
  subnet_id                 = azurerm_subnet.spoke_private_endpoints.id
  network_security_group_id = azurerm_network_security_group.spoke_private_endpoints.id
}

# ==============================================================================
# 5. Forced-Tunnel User-Defined Routes (UDRs -> Hub Azure Firewall)
# ==============================================================================
resource "azurerm_route_table" "spoke" {
  name                          = "rt-${var.project_name}-spoke-${var.environment}"
  location                      = var.location
  resource_group_name           = var.spoke_resource_group_name
  bgp_route_propagation_enabled = false
  tags                          = merge(var.tags, { Layer = "Spoke-Network" })
}

resource "azurerm_route" "spoke_default_to_firewall" {
  name                   = "udr-default-internet-to-hub-afw"
  resource_group_name    = var.spoke_resource_group_name
  route_table_name       = azurerm_route_table.spoke.name
  address_prefix         = "0.0.0.0/0"
  next_hop_type          = "VirtualAppliance"
  next_hop_in_ip_address = azurerm_firewall.this.ip_configuration[0].private_ip_address
}

resource "azurerm_route" "spoke_to_hub_via_firewall" {
  name                   = "udr-hub-vnet-to-hub-afw"
  resource_group_name    = var.spoke_resource_group_name
  route_table_name       = azurerm_route_table.spoke.name
  address_prefix         = var.hub_vnet_address_space[0]
  next_hop_type          = "VirtualAppliance"
  next_hop_in_ip_address = azurerm_firewall.this.ip_configuration[0].private_ip_address
}

resource "azurerm_subnet_route_table_association" "spoke_workload" {
  subnet_id      = azurerm_subnet.spoke_workload.id
  route_table_id = azurerm_route_table.spoke.id
}

resource "azurerm_subnet_route_table_association" "spoke_private_endpoints" {
  subnet_id      = azurerm_subnet.spoke_private_endpoints.id
  route_table_id = azurerm_route_table.spoke.id
}

# ==============================================================================
# 6. Private DNS Zones & Hub/Spoke VNet Links (Zero-Trust PaaS Name Resolution)
# ==============================================================================
resource "azurerm_private_dns_zone" "this" {
  for_each = var.private_dns_zones

  name                = each.value
  resource_group_name = var.hub_resource_group_name
  tags                = merge(var.tags, { Layer = "Hub-DNS" })
}

resource "azurerm_private_dns_zone_virtual_network_link" "hub" {
  for_each = azurerm_private_dns_zone.this

  name                 = "link-hub-${replace(each.key, ".", "-")}"
  private_dns_zone_id  = each.value.id
  virtual_network_id   = azurerm_virtual_network.hub.id
  registration_enabled = false
  tags                 = merge(var.tags, { Layer = "Hub-DNS" })
}

resource "azurerm_private_dns_zone_virtual_network_link" "spoke" {
  for_each = azurerm_private_dns_zone.this

  name                 = "link-spoke-${replace(each.key, ".", "-")}"
  private_dns_zone_id  = each.value.id
  virtual_network_id   = azurerm_virtual_network.spoke.id
  registration_enabled = false
  tags                 = merge(var.tags, { Layer = "Hub-DNS" })
}