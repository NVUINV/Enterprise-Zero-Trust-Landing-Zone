# Copilot Instructions — Enterprise Zero-Trust Landing Zone

## Architecture & Repository Layout
- `modules/governance`: Resource Groups, Azure Policy guardrails, mandatory tag enforcement.
- `modules/networking`: Hub-and-Spoke VNets, bi-directional VNet Peering, NSGs, UDR forced tunneling (`0.0.0.0/0` -> Azure Firewall private IP), Azure Firewall + Firewall Policy, Private DNS Zones + VNet Links.
- `modules/identity`: User-Assigned Managed Identities and least-privilege Azure RBAC role assignments.
- `modules/workload-data`: Hardened Storage Account and Key Vault with public network access disabled, Private Endpoints, and Private DNS Zone Groups.
- `tests/`: Native offline Terraform unit tests (`*.tftest.hcl`) using `mock_provider "azurerm" {}`.
- `scripts/`: PowerShell / Azure CLI scripts for greenfield remote state and OIDC bootstrapping.
- `.github/workflows/`: CI validation, unit testing, and plan automation using Entra ID OIDC.

## Strict Constraints (Never Violate)
1. **Zero External Terraform Modules or Extra Providers**: Use only native `hashicorp/azurerm` (`~> 5.15`) resources and data sources. Do not introduce Terraform Registry modules (e.g., AVM, community modules) or additional providers (`random`, `azuread`, `null`, etc.).
2. **Greenfield Only**: Never hardcode Azure Subscription IDs, Tenant IDs, Object IDs, Resource Group names, or existing resource IDs. Wire all cross-module dependencies strictly through `variables.tf` and `outputs.tf`.
3. **Zero Static Credentials**:
   - Never generate Storage Account access keys, SAS tokens, Key Vault access policies, or client secrets.
   - Always enforce Entra ID RBAC (`rbac_authorization_enabled = true` on Key Vault, `shared_access_key_enabled = false` on Storage Account, `storage_use_azuread = true` on provider, `use_azuread_auth = true` on backend).
4. **Zero-Trust Network Posture**:
   - Disable public network access (`public_network_access_enabled = false`) on all PaaS data services (`Storage`, `Key Vault`).
   - Route spoke egress traffic (`0.0.0.0/0`) to the Hub Azure Firewall private IP via User Defined Routes (UDRs).
   - Attach explicit deny-by-default NSGs to workload subnets.
   - Expose all PaaS services exclusively through Private Endpoints backed by Azure Private DNS Zones.

## HCL & Code Quality Standards
- Target Terraform `>= 1.10.0` and `hashicorp/azurerm ~> 5.15` (no deprecated v3/v4 arguments such as `skip_provider_registration` or `enable_rbac_authorization`).
- Follow Azure Cloud Adoption Framework (CAF) naming prefixes: `rg-`, `vnet-`, `snet-`, `nsg-`, `rt-`, `afw-`, `afwp-`, `pip-`, `id-`, `kv-`, `st`, `pe-`.
- Every taggable resource must apply the merged governance tag map (`Environment`, `Owner`, `CostCenter`, `ManagedBy = "Terraform"`, `Project`).
- Every input variable must define `description`, `type`, and a `validation` block where applicable.
- Keep code formatted to `terraform fmt -recursive` standards and add offline `.tftest.hcl` checks in `tests/` for new guardrails.