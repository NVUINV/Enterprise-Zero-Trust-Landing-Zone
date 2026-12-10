<#
.SYNOPSIS
    Bootstraps passwordless Entra ID OIDC Workload Identity Federation for GitHub Actions.
.DESCRIPTION
    Greenfield, idempotent script using Azure CLI. Creates an Entra ID App Registration,
    Service Principal, GitHub OIDC Federated Identity Credentials (main + pull_request),
    pre-registers required Azure Resource Providers, and assigns least-privilege RBAC.
#>

[CmdletBinding()]
param(
    [ValidatePattern("^[a-z][a-z0-9]{2,9}$")]
    [string]$ProjectName = "eztlz",

    [ValidateSet("dev", "stg", "prod")]
    [string]$Environment = "prod",

    [string]$GitHubOwner = "NVUINV",

    [string]$GitHubRepo = "Enterprise-Zero-Trust-Landing-Zone",

    [string]$ContainerName = "tfstate",

    [string]$StateKey = "prod.terraform.tfstate",

    [ValidateSet("Reader", "Contributor")]
    [string]$SubscriptionRole = "Reader"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Assert-AzSuccess {
    param([string]$StepName)
    if ($LASTEXITCODE -ne 0) {
        throw "Azure CLI step failed: $StepName (exit code $LASTEXITCODE)"
    }
}

function Ensure-FederatedCredential {
    param(
        [string]$AppObjectId,
        [string]$CredentialName,
        [string]$Subject,
        [string]$Description
    )

    $ExistingCreds = @(az ad app federated-credential list --id $AppObjectId --query "[].name" -o tsv)
    Assert-AzSuccess "list federated credentials"

    if ($ExistingCreds -contains $CredentialName) {
        Write-Host "    Federated credential '$CredentialName' already exists. Skipping." -ForegroundColor DarkGray
        return
    }

    $Payload = @{
        name        = $CredentialName
        issuer      = "https://token.actions.githubusercontent.com"
        subject     = $Subject
        description = $Description
        audiences   = @("api://AzureADTokenExchange")
    } | ConvertTo-Json -Depth 3

    # Write JSON to a temp file to avoid Windows PowerShell quote-stripping with az.exe
    $TempFile = [System.IO.Path]::GetTempFileName()
    try {
        Set-Content -Path $TempFile -Value $Payload -Encoding Ascii
        az ad app federated-credential create --id $AppObjectId --parameters "@$TempFile" --output none
        Assert-AzSuccess "create federated credential $CredentialName"
        Write-Host "    Created federated credential '$CredentialName' ($Subject)" -ForegroundColor Green
    }
    finally {
        if (Test-Path $TempFile) {
            Remove-Item -Path $TempFile -Force
        }
    }
}

Write-Host "==> [1/6] Verifying active Azure CLI session and state storage account..." -ForegroundColor Cyan
$SubscriptionId = ((az account show --query id -o tsv) | Out-String).Trim()
Assert-AzSuccess "az account show (run 'az login' first)"

$TenantId = ((az account show --query tenantId -o tsv) | Out-String).Trim()
Assert-AzSuccess "read tenantId"

# Derive the exact same deterministic 6-char hex suffix used by scripts/bootstrap-state.ps1
$sha256 = [System.Security.Cryptography.SHA256]::Create()
try {
    $hashBytes = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($SubscriptionId.ToLower()))
    $SubHash = ([System.BitConverter]::ToString($hashBytes).Replace("-", "").ToLower()).Substring(0, 6)
}
finally {
    $sha256.Dispose()
}

$StateResourceGroup = "rg-$ProjectName-tfstate-$Environment"
$StateStorageAcct   = "st${ProjectName}tf${SubHash}"
$AppDisplayName     = "sp-$ProjectName-github-oidc-$Environment"

$StorageAccountId = ((az storage account show --name $StateStorageAcct --resource-group $StateResourceGroup --query id -o tsv) | Out-String).Trim()
Assert-AzSuccess "locate state storage account '$StateStorageAcct' (run scripts/bootstrap-state.ps1 first)"

Write-Host "    Subscription : $SubscriptionId"
Write-Host "    Tenant       : $TenantId"
Write-Host "    App Name     : $AppDisplayName"

Write-Host "==> [2/6] Ensuring required Azure Resource Providers are registered..." -ForegroundColor Cyan
$RequiredProviders = @(
    "Microsoft.Authorization",
    "Microsoft.KeyVault",
    "Microsoft.ManagedIdentity",
    "Microsoft.Network",
    "Microsoft.PolicyInsights",
    "Microsoft.Resources",
    "Microsoft.Storage"
)

foreach ($Namespace in $RequiredProviders) {
    $State = ((az provider show --namespace $Namespace --query registrationState -o tsv) | Out-String).Trim()
    Assert-AzSuccess "check provider $Namespace"
    if ($State -ne "Registered") {
        Write-Host "    Registering $Namespace..." -ForegroundColor DarkGray
        az provider register --namespace $Namespace --wait | Out-Null
        Assert-AzSuccess "register provider $Namespace"
    }
}

Write-Host "==> [3/6] Creating or locating Entra ID App Registration..." -ForegroundColor Cyan
$AppId = ((az ad app list --display-name $AppDisplayName --query "[0].appId" -o tsv) | Out-String).Trim()
Assert-AzSuccess "lookup App Registration"

if ([string]::IsNullOrWhiteSpace($AppId)) {
    $AppId = ((az ad app create --display-name $AppDisplayName --query appId -o tsv) | Out-String).Trim()
    Assert-AzSuccess "create App Registration"
    Write-Host "    Created App Registration (Client ID: $AppId)" -ForegroundColor Green
}
else {
    Write-Host "    Reusing existing App Registration (Client ID: $AppId)" -ForegroundColor DarkGray
}

$AppObjectId = ((az ad app show --id $AppId --query id -o tsv) | Out-String).Trim()
Assert-AzSuccess "read App Registration Object ID"

Write-Host "==> [4/6] Creating or locating Service Principal..." -ForegroundColor Cyan
$SpObjectId = ((az ad sp list --filter "appId eq '$AppId'" --query "[0].id" -o tsv) | Out-String).Trim()
Assert-AzSuccess "lookup Service Principal"

if ([string]::IsNullOrWhiteSpace($SpObjectId)) {
    $SpObjectId = ((az ad sp create --id $AppId --query id -o tsv) | Out-String).Trim()
    Assert-AzSuccess "create Service Principal"
    Write-Host "    Created Service Principal (Object ID: $SpObjectId)" -ForegroundColor Green
}
else {
    Write-Host "    Reusing existing Service Principal (Object ID: $SpObjectId)" -ForegroundColor DarkGray
}

Write-Host "==> [5/6] Configuring GitHub Actions OIDC Federated Identity Credentials..." -ForegroundColor Cyan
Ensure-FederatedCredential `
    -AppObjectId $AppObjectId `
    -CredentialName "github-main-branch" `
    -Subject "repo:${GitHubOwner}/${GitHubRepo}:ref:refs/heads/main" `
    -Description "GitHub Actions OIDC trust for main branch pushes and workflow_dispatch"

Ensure-FederatedCredential `
    -AppObjectId $AppObjectId `
    -CredentialName "github-pull-request" `
    -Subject "repo:${GitHubOwner}/${GitHubRepo}:pull_request" `
    -Description "GitHub Actions OIDC trust for Pull Request Terraform plans"

Write-Host "==> [6/6] Assigning least-privilege RBAC roles to Service Principal..." -ForegroundColor Cyan
az role assignment create `
    --assignee-object-id $SpObjectId `
    --assignee-principal-type ServicePrincipal `
    --role $SubscriptionRole `
    --scope "/subscriptions/$SubscriptionId" `
    --output none
Assert-AzSuccess "assign $SubscriptionRole on subscription"

az role assignment create `
    --assignee-object-id $SpObjectId `
    --assignee-principal-type ServicePrincipal `
    --role "Storage Blob Data Contributor" `
    --scope $StorageAccountId `
    --output none
Assert-AzSuccess "assign Storage Blob Data Contributor on state storage account"

Write-Host ""
Write-Host "OIDC Bootstrap complete!" -ForegroundColor Green
Write-Host ""
Write-Host "Add these 3 GitHub Repository SECRETS (Settings -> Secrets and variables -> Actions -> Secrets):" -ForegroundColor Yellow
Write-Host "  AZURE_CLIENT_ID       = $AppId"
Write-Host "  AZURE_TENANT_ID       = $TenantId"
Write-Host "  AZURE_SUBSCRIPTION_ID = $SubscriptionId"
Write-Host ""
Write-Host "Add these 4 GitHub Repository VARIABLES (Settings -> Secrets and variables -> Actions -> Variables):" -ForegroundColor Yellow
Write-Host "  TF_STATE_RG           = $StateResourceGroup"
Write-Host "  TF_STATE_SA           = $StateStorageAcct"
Write-Host "  TF_STATE_CONTAINER    = $ContainerName"
Write-Host "  TF_STATE_KEY          = $StateKey"