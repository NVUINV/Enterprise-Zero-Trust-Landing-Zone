# Enterprise Zero-Trust Azure Landing Zone (Terraform)

[![Terraform CI](https://github.com/NVUINV/Enterprise-Zero-Trust-Landing-Zone/actions/workflows/terraform-ci.yml/badge.svg?branch=main)](https://github.com/NVUINV/Enterprise-Zero-Trust-Landing-Zone/actions/workflows/terraform-ci.yml)
![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.10.0-7B42BC?logo=terraform&logoColor=white)
![AzureRM](https://img.shields.io/badge/AzureRM-~%3E5.15-0078D4?logo=microsoftazure&logoColor=white)
![Auth](https://img.shields.io/badge/Auth-Entra%20ID%20OIDC-00A4EF?logo=microsoft&logoColor=white)

A greenfield, modular **Enterprise Zero-Trust Landing Zone** on Microsoft Azure built using pure native **`hashicorp/azurerm` (`~> 5.15`)** resources, **Entra ID OIDC** passwordless CI/CD authentication, and **Azure Storage Blob Lease** remote state locking (`use_azuread_auth = true`).

---

## Architecture Overview

![Enterprise Zero-Trust Azure Landing Zone Architecture](docs/architecture.png)

The Landing Zone follows **Microsoft Cloud Adoption Framework (CAF)** separation of concerns across four isolated Resource Groups and four composable Terraform modules (**66 resources** total):

| Layer | Module | Resource Group(s) | Key Resources & Zero-Trust Controls |
| :--- | :--- | :--- | :--- |
| **1. Governance** | `modules/governance` | `rg-eztlz-hub-prod`<br>`rg-eztlz-spoke-prod`<br>`rg-eztlz-identity-prod`<br>`rg-eztlz-workload-prod` | 4 CAF Resource Groups and 26 built-in Azure Policy guardrails (`Allowed locations`, 5 mandatory FinOps tags across all RGs, and `Deny` public network access on Storage Accounts and Key Vaults). |
| **2. Networking** | `modules/networking` | `rg-eztlz-hub-prod`<br>`rg-eztlz-spoke-prod` | Hub (`10.0.0.0/16`) & Spoke (`10.1.0.0/16`) VNets, bidirectional VNet peering, **Azure Firewall** (DNS Proxy + Threat Intelligence `Deny`), forced-tunnel UDRs (`0.0.0.0/0` & hub routes -> Firewall, BGP propagation disabled), defense-in-depth NSGs, and **Private DNS Zones** (`privatelink.blob.core.windows.net`, `privatelink.vaultcore.azure.net`) linked to both VNets. |
| **3. Identity** | `modules/identity` | `rg-eztlz-identity-prod` | Dedicated **User-Assigned Managed Identity** (`uami-eztlz-workload-prod`) decoupled from compute lifecycles for secretless Entra ID authentication. |
| **4. Workload Data** | `modules/workload-data` | `rg-eztlz-workload-prod` | Private-only **Storage Account** (`shared_access_key_enabled = false`, `public_network_access = "Disabled"`, TLS 1.2+) and **Azure Key Vault** (`rbac_authorization_enabled = true`, `public_network_access_enabled = false`, purge protection), exposed strictly via **Private Endpoints** in `snet-eztlz-pe-prod` with least-privilege data-plane RBAC (`Storage Blob Data Contributor` and `Key Vault Secrets User`). |

---

## Security & Design Principles

- **Zero Static Credentials:** Local runs authenticate via Azure CLI (`az login`), and GitHub Actions authenticates via **Entra ID Workload Identity Federation (OIDC)**—no client secrets, SAS tokens, or storage account keys are generated or stored.
- **Zero Hardcoded Environment IDs:** Subscription IDs, Tenant IDs, and built-in Azure Policy definitions are resolved dynamically at runtime via `azurerm_client_config`, `azurerm_policy_definition_built_in`, and GitHub Secrets/Variables.
- **Explicit Egress & Lateral Inspection:** Spoke subnets disable BGP route propagation and force-tunnel all internet (`0.0.0.0/0`) and hub-bound traffic through Azure Firewall; the Private Endpoint subnet enables `private_endpoint_network_policies = "Enabled"` and restricts inbound traffic to TCP `443` from the workload subnet.
- **Control-Plane Safe CI/CD:** All workload PaaS resources use ARM control-plane provisioning so `terraform plan` and `terraform apply` succeed from GitHub-hosted runners even with public network access disabled.

---

## Repository Structure

├── docs/architecture.png

```text
├── .github/
│   └── workflows/
│       └── terraform-ci.yml         # Format, Validate & OIDC Terraform Plan pipeline
├── modules/
│   ├── governance/                  # CAF Resource Groups & Azure Policy guardrails
│   ├── networking/                  # Hub-and-Spoke VNets, Azure Firewall, UDRs, NSGs, Private DNS
│   ├── identity/                    # User-Assigned Managed Identity
│   └── workload-data/               # Private Storage Account, Key Vault, Private Endpoints & RBAC
├── scripts/
│   ├── bootstrap-state.ps1          # Provisions Entra-auth remote state Storage Account
│   └── bootstrap-oidc.ps1           # Provisions Entra ID App, SP, Federated Credentials & RBAC
├── backend.tf                       # Partial azurerm backend (use_azuread_auth = true)
├── main.tf                          # Root module orchestrator
├── outputs.tf                       # Root Landing Zone outputs
├── variables.tf                     # Validated root input variables
├── versions.tf                      # Terraform >= 1.10.0 & azurerm ~> 5.15 constraints
└── README.md
```

---

## Prerequisites & Deployment

1. **Tooling:** Terraform `>= 1.10.0`, Azure CLI (`az`), and PowerShell `7+`.
2. **Authenticate & Select Target Subscription:**
   ```powershell
   az login
   az account set --subscription "<YOUR_SUBSCRIPTION_ID>"
   ```
3. **Bootstrap Remote State (One-Time Setup):**
   ```powershell
   ./scripts/bootstrap-state.ps1
   ```
   Provisions the Entra ID RBAC-only state Storage Account (`shared_access_key_enabled = false`) and writes a gitignored `backend.tfbackend` file.
4. **Bootstrap GitHub Actions OIDC (One-Time Setup):**
   ```powershell
   ./scripts/bootstrap-oidc.ps1
   ```
   Creates the Entra ID App Registration, Service Principal, and Federated Identity Credentials, then outputs the values to configure in GitHub repository settings:
   - **Secrets:** `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`
   - **Variables:** `TF_STATE_RG`, `TF_STATE_SA`, `TF_STATE_CONTAINER`, `TF_STATE_KEY`
5. **Initialize, Validate & Plan Locally:**
   ```powershell
   terraform init -backend-config="backend.tfbackend"
   terraform fmt -check -recursive -diff
   terraform validate
   $env:ARM_SUBSCRIPTION_ID = "<YOUR_SUBSCRIPTION_ID>"
   terraform plan
   ```

---

## Cost Management Note

Running `terraform fmt`, `terraform validate`, and `terraform plan` incurs **$0.00**. If you run `terraform apply` to validate live deployment, **Azure Firewall Standard** bills hourly (~$1.25/hr while provisioned). Run `terraform destroy` after live testing if you do not intend to keep the firewall running continuously.