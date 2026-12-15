output "workload_identity_id" {
  description = "ARM resource ID of the workload User-Assigned Managed Identity."
  value       = azurerm_user_assigned_identity.workload.id
}

output "workload_identity_name" {
  description = "Name of the workload User-Assigned Managed Identity."
  value       = azurerm_user_assigned_identity.workload.name
}

output "workload_identity_principal_id" {
  description = "Entra ID Service Principal Object ID used for least-privilege RBAC assignments."
  value       = azurerm_user_assigned_identity.workload.principal_id
}

output "workload_identity_client_id" {
  description = "Entra ID Client (Application) ID used by spoke applications to request tokens."
  value       = azurerm_user_assigned_identity.workload.client_id
}

output "workload_identity_tenant_id" {
  description = "Entra ID Tenant ID associated with the workload Managed Identity."
  value       = azurerm_user_assigned_identity.workload.tenant_id
}