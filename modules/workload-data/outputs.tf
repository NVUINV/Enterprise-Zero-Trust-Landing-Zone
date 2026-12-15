output "storage_account_id" {
  description = "ARM resource ID of the private workload Storage Account."
  value       = azurerm_storage_account.workload.id
}

output "storage_account_name" {
  description = "Globally unique name of the private workload Storage Account."
  value       = azurerm_storage_account.workload.name
}

output "storage_primary_blob_endpoint" {
  description = "Primary HTTPS Blob endpoint FQDN resolved via Private DNS."
  value       = azurerm_storage_account.workload.primary_blob_endpoint
}

output "storage_private_endpoint_ip" {
  description = "Private IP address assigned to the Storage Blob Private Endpoint in the Spoke PE subnet."
  value       = azurerm_private_endpoint.storage_blob.private_service_connection[0].private_ip_address
}

output "key_vault_id" {
  description = "ARM resource ID of the private workload Azure Key Vault."
  value       = azurerm_key_vault.workload.id
}

output "key_vault_name" {
  description = "Globally unique name of the private workload Azure Key Vault."
  value       = azurerm_key_vault.workload.name
}

output "key_vault_uri" {
  description = "HTTPS vault URI resolved via Private DNS."
  value       = azurerm_key_vault.workload.vault_uri
}

output "key_vault_private_endpoint_ip" {
  description = "Private IP address assigned to the Key Vault Private Endpoint in the Spoke PE subnet."
  value       = azurerm_private_endpoint.key_vault.private_service_connection[0].private_ip_address
}