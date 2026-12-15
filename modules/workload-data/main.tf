terraform {
  required_version = ">= 1.10.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.15.0"
    }
  }
}

data "azurerm_client_config" "current" {}

locals {
  # Deterministic, greenfield suffix derived from active subscription context (globally unique & <= 24 chars)
  unique_suffix        = substr(sha256("${data.azurerm_client_config.current.subscription_id}-${var.project_name}-${var.environment}"), 0, 6)
  storage_account_name = "st${var.project_name}${var.environment}${local.unique_suffix}"
  key_vault_name       = "kv-${var.project_name}-${var.environment}-${substr(local.unique_suffix, 0, 5)}"
}

# ==============================================================================
# 1. Hardened Zero-Trust Storage Account (Entra ID RBAC Only, Private-Only)
# ==============================================================================
resource "azurerm_storage_account" "workload" {
  name                            = local.storage_account_name
  resource_group_name             = var.workload_resource_group_name
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = var.storage_replication_type
  account_kind                    = "StorageV2"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  public_network_access           = "Disabled"
  tags                            = merge(var.tags, { Layer = "Workload-Data" })

  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 7
    }

    container_delete_retention_policy {
      days = 7
    }
  }
}

resource "azurerm_private_endpoint" "storage_blob" {
  name                = "pe-${var.project_name}-st-blob-${var.environment}"
  location            = var.location
  resource_group_name = var.workload_resource_group_name
  subnet_id           = var.private_endpoints_subnet_id
  tags                = merge(var.tags, { Layer = "Workload-Data" })

  private_service_connection {
    name                           = "psc-${var.project_name}-st-blob-${var.environment}"
    private_connection_resource_id = azurerm_storage_account.workload.id
    is_manual_connection           = false
    subresource_names              = ["blob"]
  }

  private_dns_zone_group {
    name                 = "pdzg-blob"
    private_dns_zone_ids = [var.private_dns_zone_ids["privatelink.blob.core.windows.net"]]
  }
}

# ==============================================================================
# 2. Hardened Zero-Trust Azure Key Vault (RBAC-Only, Private-Only)
# ==============================================================================
resource "azurerm_key_vault" "workload" {
  name                          = local.key_vault_name
  location                      = var.location
  resource_group_name           = var.workload_resource_group_name
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  sku_name                      = "standard"
  rbac_authorization_enabled    = true
  public_network_access_enabled = false
  purge_protection_enabled      = true
  soft_delete_retention_days    = 7
  tags                          = merge(var.tags, { Layer = "Workload-Data" })

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }
}

resource "azurerm_private_endpoint" "key_vault" {
  name                = "pe-${var.project_name}-kv-${var.environment}"
  location            = var.location
  resource_group_name = var.workload_resource_group_name
  subnet_id           = var.private_endpoints_subnet_id
  tags                = merge(var.tags, { Layer = "Workload-Data" })

  private_service_connection {
    name                           = "psc-${var.project_name}-kv-${var.environment}"
    private_connection_resource_id = azurerm_key_vault.workload.id
    is_manual_connection           = false
    subresource_names              = ["vault"]
  }

  private_dns_zone_group {
    name                 = "pdzg-vault"
    private_dns_zone_ids = [var.private_dns_zone_ids["privatelink.vaultcore.azure.net"]]
  }
}

# ==============================================================================
# 3. Least-Privilege Data-Plane RBAC Assignments (Workload Managed Identity)
# ==============================================================================
resource "azurerm_role_assignment" "workload_storage_blob_contributor" {
  scope                = azurerm_storage_account.workload.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.workload_identity_principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "workload_key_vault_secrets_user" {
  scope                = azurerm_key_vault.workload.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = var.workload_identity_principal_id
  principal_type       = "ServicePrincipal"
}