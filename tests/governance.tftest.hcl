# Offline unit tests for root governance wiring and modules/governance guardrails.
# Uses a mocked azurerm provider and in-memory state — requires zero Azure credentials.
mock_provider "azurerm" {
  mock_data "azurerm_policy_definition_built_in" {
    defaults = {
      id = "/providers/Microsoft.Authorization/policyDefinitions/00000000-0000-0000-0000-000000000000"
    }
  }

  mock_resource "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-mock"
    }
  }
}

run "root_wires_governance_module" {
  command = plan

  assert {
    condition     = length(keys(output.governance_resource_group_names)) == 4
    error_message = "Expected root module to provision exactly 4 CAF Resource Groups."
  }

  assert {
    condition     = output.governance_resource_group_names["hub"] == "rg-eztlz-hub-prod"
    error_message = "Expected hub Resource Group name to follow CAF convention (rg-eztlz-hub-prod)."
  }

  assert {
    condition     = output.governance_resource_group_names["workload"] == "rg-eztlz-workload-prod"
    error_message = "Expected workload Resource Group name to follow CAF convention (rg-eztlz-workload-prod)."
  }
}

run "governance_module_creates_guardrails" {
  command = plan

  module {
    source = "./modules/governance"
  }

  variables {
    project_name      = "eztlz"
    environment       = "prod"
    location          = "centralindia"
    allowed_locations = ["centralindia", "southindia"]
    tags = {
      Environment = "prod"
      Owner       = "Platform-Engineering"
      CostCenter  = "CC-1001"
      ManagedBy   = "Terraform"
      Project     = "eztlz"
    }
  }

  assert {
    condition     = length(azurerm_resource_group.this) == 4
    error_message = "Expected governance module to create 4 Resource Groups."
  }

  assert {
    condition     = length(azurerm_resource_group_policy_assignment.allowed_locations) == 4
    error_message = "Expected Allowed Locations policy to be assigned to all 4 Resource Groups."
  }

  assert {
    condition     = length(azurerm_resource_group_policy_assignment.require_tags) == 20
    error_message = "Expected 20 tag policy assignments (4 Resource Groups x 5 mandatory tags)."
  }

  assert {
    condition     = azurerm_resource_group_policy_assignment.deny_storage_public_access.enforce == true
    error_message = "Expected Storage public access policy to be actively enforced."
  }

  assert {
    condition     = jsondecode(azurerm_resource_group_policy_assignment.deny_storage_public_access.parameters).effect.value == "Deny"
    error_message = "Expected Storage public access policy effect to be Deny."
  }

  assert {
    condition     = jsondecode(azurerm_resource_group_policy_assignment.deny_keyvault_public_access.parameters).effect.value == "Deny"
    error_message = "Expected Key Vault public access policy effect to be Deny."
  }

  assert {
    condition     = azurerm_resource_group.this["workload"].tags["Layer"] == "Workload"
    error_message = "Expected each Resource Group to receive its Layer tag."
  }
}

run "rejects_missing_mandatory_tag" {
  command = plan

  module {
    source = "./modules/governance"
  }

  variables {
    project_name      = "eztlz"
    environment       = "prod"
    location          = "centralindia"
    allowed_locations = ["centralindia", "southindia"]
    tags = {
      Environment = "prod"
      Owner       = "Platform-Engineering"
      ManagedBy   = "Terraform"
      Project     = "eztlz"
    }
  }

  expect_failures = [
    var.tags,
  ]
}

run "rejects_invalid_paas_policy_effect" {
  command = plan

  module {
    source = "./modules/governance"
  }

  variables {
    project_name              = "eztlz"
    environment               = "prod"
    location                  = "centralindia"
    allowed_locations         = ["centralindia", "southindia"]
    paas_public_access_effect = "Allow"
    tags = {
      Environment = "prod"
      Owner       = "Platform-Engineering"
      CostCenter  = "CC-1001"
      ManagedBy   = "Terraform"
      Project     = "eztlz"
    }
  }

  expect_failures = [
    var.paas_public_access_effect,
  ]
}