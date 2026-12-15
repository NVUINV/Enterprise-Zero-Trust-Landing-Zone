# Offline unit tests for root variable validation rules.
# Uses a mocked azurerm provider and in-memory state — requires zero Azure credentials.
mock_provider "azurerm" {
  mock_data "azurerm_policy_definition_built_in" {
    defaults = {
      id = "/providers/Microsoft.Authorization/policyDefinitions/00000000-0000-0000-0000-000000000000"
    }
  }
}

run "valid_default_inputs" {
  command = plan

  assert {
    condition     = var.location == "centralindia"
    error_message = "Expected default location to be centralindia."
  }

  assert {
    condition     = var.firewall_sku_tier == "Standard"
    error_message = "Expected default firewall_sku_tier to be Standard."
  }
}

run "rejects_disallowed_location" {
  command = plan

  variables {
    location = "eastus"
  }

  expect_failures = [
    var.location,
  ]
}

run "rejects_undersized_firewall_subnet" {
  command = plan

  variables {
    hub_firewall_subnet_prefix = "10.0.1.0/27"
  }

  expect_failures = [
    var.hub_firewall_subnet_prefix,
  ]
}

run "rejects_invalid_cost_center_format" {
  command = plan

  variables {
    cost_center = "1001"
  }

  expect_failures = [
    var.cost_center,
  ]
}