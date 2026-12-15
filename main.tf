locals {
  common_tags = {
    Environment = var.environment
    Owner       = var.owner
    CostCenter  = var.cost_center
    ManagedBy   = "Terraform"
    Project     = var.project_name
  }
}

# ------------------------------------------------------------------------------
# Layer 1: Governance (CAF Resource Groups & Azure Policy Guardrails)
# ------------------------------------------------------------------------------
module "governance" {
  source = "./modules/governance"

  project_name              = var.project_name
  environment               = var.environment
  location                  = var.location
  allowed_locations         = var.allowed_locations
  tags                      = local.common_tags
  policy_enforcement_mode   = true
  paas_public_access_effect = "Deny"
}

# ------------------------------------------------------------------------------
# Layer 2: Hub-and-Spoke Networking, Azure Firewall, UDRs & Private DNS
# ------------------------------------------------------------------------------
module "networking" {
  source = "./modules/networking"

  project_name               = var.project_name
  environment                = var.environment
  location                   = var.location
  hub_resource_group_name    = module.governance.resource_group_names["hub"]
  spoke_resource_group_name  = module.governance.resource_group_names["spoke"]
  hub_firewall_subnet_prefix = var.hub_firewall_subnet_prefix
  firewall_sku_tier          = var.firewall_sku_tier
  tags                       = local.common_tags
}

# ------------------------------------------------------------------------------
# Layer 3: Workload Identity (User-Assigned Managed Identity)
# ------------------------------------------------------------------------------
module "identity" {
  source = "./modules/identity"

  project_name                 = var.project_name
  environment                  = var.environment
  location                     = var.location
  identity_resource_group_name = module.governance.resource_group_names["identity"]
  tags                         = local.common_tags
}

# ------------------------------------------------------------------------------
# Layer 4: Zero-Trust Workload PaaS Services, Private Endpoints & RBAC
# ------------------------------------------------------------------------------
module "workload_data" {
  source = "./modules/workload-data"

  project_name                   = var.project_name
  environment                    = var.environment
  location                       = var.location
  workload_resource_group_name   = module.governance.resource_group_names["workload"]
  private_endpoints_subnet_id    = module.networking.subnet_ids["spoke_private_endpoints"]
  private_dns_zone_ids           = module.networking.private_dns_zone_ids
  workload_identity_principal_id = module.identity.workload_identity_principal_id
  tags                           = local.common_tags
}