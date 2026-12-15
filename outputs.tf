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