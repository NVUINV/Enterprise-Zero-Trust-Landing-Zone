<#
.SYNOPSIS
    Bootstraps a hardened, passwordless Azure Storage remote backend for Terraform state.
.DESCRIPTION
    Greenfield, idempotent script using Azure CLI. Provisions a Resource Group, a Storage Account
    with Shared Key access disabled (Entra ID RBAC only), Blob Versioning/Soft Delete, a tfstate
    container, least-privilege RBAC for the signed-in user, and a gitignored backend.tfbackend file.
#>

[CmdletBinding()]
param(
    [ValidatePattern("^[a-z][a-z0-9]{2,9}$")]
    [string]$ProjectName = "eztlz",

    [ValidateSet("dev", "stg", "prod")]
    [string]$Environment = "prod",

    [string]$Location = "centralindia",

    [string]$ContainerName = "tfstate",

    [string]$StateKey = "prod.terraform.tfstate",

    [string]$Owner = "Platform-Engineering",

    [ValidatePattern("^CC-[0-9]{4}$")]
    [string]$CostCenter = "CC-1001"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Assert-AzSuccess {
    param([string]$StepName)
    if ($LASTEXITCODE -ne 0) {
        throw "Azure CLI step failed: $StepName (exit code $LASTEXITCODE)"
    }
}

Write-Host "==> [1/7] Verifying active Azure CLI session..." -ForegroundColor Cyan
$SubscriptionId = (az account show --query id -o tsv).Trim()
Assert-AzSuccess "az account show (run 'az login' first)"

$TenantId = (az account show --query tenantId -o tsv).Trim()
Assert-AzSuccess "read tenantId"

$UserObjectId = (az ad signed-in-user show --query id -o tsv).Trim()
Assert-AzSuccess "az ad signed-in-user show"

# Derive a deterministic 6-char hex suffix from SubscriptionId (globally unique & idempotent)
$sha256 = [System.Security.Cryptography.SHA256]::Create()
try {
    $hashBytes = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($SubscriptionId.ToLower()))
    $SubHash = ([System.BitConverter]::ToString($hashBytes).Replace("-", "").ToLower()).Substring(0, 6)
}
finally {
    $sha256.Dispose()
}

$ResourceGroupName  = "rg-$ProjectName-tfstate-$Environment"
$StorageAccountName = "st${ProjectName}tf${SubHash}"

Write-Host "    Subscription : $SubscriptionId"
Write-Host "    ResourceGroup: $ResourceGroupName"
Write-Host "    StorageAcct  : $StorageAccountName"

Write-Host "==> [2/7] Ensuring Microsoft.Storage resource provider is registered..." -ForegroundColor Cyan
az provider register --namespace Microsoft.Storage --wait | Out-Null
Assert-AzSuccess "register Microsoft.Storage"

Write-Host "==> [3/7] Creating state Resource Group ($ResourceGroupName)..." -ForegroundColor Cyan
az group create `
    --name $ResourceGroupName `
    --location $Location `
    --tags "Environment=$Environment" "Owner=$Owner" "CostCenter=$CostCenter" "ManagedBy=BootstrapScript" "Project=$ProjectName" `
    --output none
Assert-AzSuccess "create resource group"

Write-Host "==> [4/7] Creating hardened Storage Account ($StorageAccountName)..." -ForegroundColor Cyan
az storage account create `
    --name $StorageAccountName `
    --resource-group $ResourceGroupName `
    --location $Location `
    --sku Standard_LRS `
    --kind StorageV2 `
    --min-tls-version TLS1_2 `
    --https-only true `
    --allow-blob-public-access false `
    --allow-shared-key-access false `
    --tags "Environment=$Environment" "Owner=$Owner" "CostCenter=$CostCenter" "ManagedBy=BootstrapScript" "Project=$ProjectName" `
    --output none
Assert-AzSuccess "create storage account"

az storage account update `
    --name $StorageAccountName `
    --resource-group $ResourceGroupName `
    --set defaultToOAuthAuthentication=true `
    --output none
Assert-AzSuccess "enable default OAuth authentication"

Write-Host "==> [5/7] Enabling Blob Versioning and 7-day Soft Delete..." -ForegroundColor Cyan
az storage account blob-service-properties update `
    --account-name $StorageAccountName `
    --resource-group $ResourceGroupName `
    --enable-versioning true `
    --enable-delete-retention true `
    --delete-retention-days 7 `
    --output none
Assert-AzSuccess "configure blob versioning and soft delete"

Write-Host "==> [6/7] Creating state container ($ContainerName) and assigning RBAC..." -ForegroundColor Cyan
az storage container-rm create `
    --storage-account $StorageAccountName `
    --resource-group $ResourceGroupName `
    --name $ContainerName `
    --public-access off `
    --output none
Assert-AzSuccess "create tfstate container"

$StorageAccountId = (az storage account show --name $StorageAccountName --resource-group $ResourceGroupName --query id -o tsv).Trim()
Assert-AzSuccess "get storage account ID"

az role assignment create `
    --assignee-object-id $UserObjectId `
    --assignee-principal-type User `
    --role "Storage Blob Data Contributor" `
    --scope $StorageAccountId `
    --output none
Assert-AzSuccess "assign Storage Blob Data Contributor to current user"

Write-Host "==> [7/7] Writing local gitignored backend.tfbackend file..." -ForegroundColor Cyan
$RepoRoot        = Split-Path -Parent $PSScriptRoot
$BackendFilePath = Join-Path $RepoRoot "backend.tfbackend"

$BackendContent = @"
resource_group_name  = "$ResourceGroupName"
storage_account_name = "$StorageAccountName"
container_name       = "$ContainerName"
key                  = "$StateKey"
"@

Set-Content -Path $BackendFilePath -Value $BackendContent -Encoding Ascii

Write-Host ""
Write-Host "Bootstrap complete!" -ForegroundColor Green
Write-Host "Generated local config : $BackendFilePath (gitignored)"
Write-Host ""
Write-Host "Next local Terraform command (wait ~30s for Azure RBAC propagation if first run):" -ForegroundColor Yellow
Write-Host "  `$env:ARM_SUBSCRIPTION_ID = `"$SubscriptionId`""
Write-Host "  terraform init -reconfigure -backend-config=`"backend.tfbackend`""
Write-Host ""
Write-Host "GitHub Repository Variables to configure for CI/CD:" -ForegroundColor Yellow
Write-Host "  TF_STATE_RG        = $ResourceGroupName"
Write-Host "  TF_STATE_SA        = $StorageAccountName"
Write-Host "  TF_STATE_CONTAINER = $ContainerName"
Write-Host "  TF_STATE_KEY       = $StateKey"