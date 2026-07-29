# GitHub Actions Setup

Step-by-step instructions for configuring GitHub Actions CI/CD for the GDAI DB Platform Foundation.

## Overview

The GitHub Actions workflows use OIDC (OpenID Connect) for secure, secretless authentication to Azure. This eliminates the need to store long-lived credentials.

## Prerequisites

- Admin access to the GitHub repository
- Owner or Contributor access to the Azure subscription
- Azure AD permissions to create app registrations

---

## Step 1: Create Azure AD App Registration

### 1.1 Create the App Registration

1. Go to [Azure Portal](https://portal.azure.com) > **Azure Active Directory** > **App registrations**
2. Click **New registration**
3. Configure:
   - **Name**: `sp-gdai-db-platform-dev` (or your preferred name)
   - **Supported account types**: Accounts in this organizational directory only
   - **Redirect URI**: Leave blank
4. Click **Register**
5. Note the **Application (client) ID** and **Directory (tenant) ID**
6. Create a separate Service Principal per environment for scoped deployments

### 1.2 Assign Azure RBAC Roles

1. Go to your Azure **Subscription**
2. Click **Access control (IAM)** > **Add role assignment**
3. Assign the following roles to the app registration:

| Role | Purpose |
|------|---------|
| Contributor | Create and manage resources |
| User Access Administrator | Manage RBAC assignments (Key Vault, Storage) |

### 1.3 Configure Federated Credentials

1. In the app registration, go to **Certificates & secrets** > **Federated credentials**
2. Click **Add credential**
3. Select **GitHub Actions deploying Azure resources**
4. Configure:

| Field | Value |
|-------|-------|
| Organization | Your GitHub org |
| Repository | `GDAI-DB-PLATFORM-FOUNDATION` |
| Entity type | Environment |
| Environment name | `dev` (repeat for `test`, `prod`) |
| Name | `github-env-dev` |

5. Click **Add**

!!! tip "Multiple Environments"
    Create separate federated credentials for each environment (`dev`, `test`, `prod`).

---

## Step 2: Configure GitHub Repository

### 2.1 Configure Environments

Go to **Settings** > **Environments**

Both plan and apply use the same environment per tier. Remove protection rules
from `dev` so developers can plan and apply freely; gate `test` and `prod`.

#### `dev`

1. Click **New environment** > Name: `dev`
2. No protection rules

#### `test`

1. Click **New environment** > Name: `test`
2. **Enable**: Required reviewers — gates both plan and apply

#### `prod`

1. Click **New environment** > Name: `prod`
2. **Enable**: Required reviewers
3. Add 2+ approvers for production deployments

### 2.2 Create Repository Secrets

Go to **Settings** > **Secrets and variables** > **Actions** > **Secrets**

| Secret Name | Description |
|-------------|-------------|
| `DATABRICKS_ACCOUNT_ID` | Databricks account ID |
| `DATABRICKS_METASTORE_ID` | Existing metastore ID (leave empty to create new) |

!!! note "No client secret required"
    Azure authentication uses OIDC (federated credentials) — there is no
    `CLIENT_SECRET`. If one exists from a previous setup, delete it.

### 2.3 Create Environment Variables

Configure per environment under **Settings** > **Environments** > select environment > **Environment variables**:

| Variable Name | Description | Example |
|---------------|-------------|---------|
| `ARM_CLIENT_ID` | App registration client ID | `12345678-...` |
| `ARM_SUBSCRIPTION_ID` | Target subscription ID | `abcdef12-...` |
| `ARM_TENANT_ID` | Azure AD tenant ID | `87654321-...` |
| `REGION` | Azure region | `northeurope` |
| `TARGET_ENVIRONMENT` | Target environment name | `dev` |
| `REMOTE_STATE_RESOURCE_GROUP` | State storage resource group | `rg-terraform-state` |
| `REMOTE_STATE_STORAGE_ACCOUNT` | State storage account | `stterraformstate01` |
| `REMOTE_STATE_STORAGE_CONTAINER` | State container name | `tfstate` |
| `CIDR_VNET` | VNet CIDR range | `10.0.0.0/16` |
| `CIDR_PUBLIC_SUBNET` | Public subnet CIDR | `10.0.1.0/24` |
| `CIDR_PRIVATE_SUBNET` | Private subnet CIDR | `10.0.2.0/24` |
| `CIDR_PRIVATE_ENDPOINT_SUBNET` | PE subnet CIDR (when PE enabled) | `10.0.3.0/24` |
| `PRIVATE_ENDPOINT_SETUP` | `0` (NSP) or `1` (private endpoints) | `0` |
| `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT` | `0` or `1` | `1` |

---

## Step 3: Workflow Files

### Plan Workflow (reusable)

**File**: `.github/workflows/terragrunt-plan.yml`

- **Trigger**: `workflow_call` (called by orchestrator)
- **Inputs**: `environment`, `domain`, `unit`
- **Steps**: Install tools, OIDC login, whitelist runner IP, `terragrunt run -all plan`, remove runner IP

### Apply Workflow (reusable)

**File**: `.github/workflows/terragrunt-apply.yml`

- **Trigger**: `workflow_call` (called by orchestrator)
- **Inputs**: Same as plan
- **Steps**: Same as plan but runs `terragrunt run -all apply -auto-approve`

### Main Orchestrator

**File**: `.github/workflows/terragrunt-main.yml`

- **Trigger**: `workflow_dispatch` (manual)
- **Inputs**:
  - `deploy_dev` / `deploy_test` / `deploy_prod` (boolean toggles)
  - `unit` (choice: `Metastore unit`, `Resource Group and Workspace unit`, `Workspace Config unit`, `Domain unit`, `Entire stack`)
  - `domain` (string, default: `gdai-internal`)
- **Flow**: Sequential plan/apply per environment: dev -> test -> prod

---

## Step 4: Running the Workflow

### Manual Trigger

1. Go to **Actions** > **Terragrunt Main** (or your workflow name)
2. Click **Run workflow**
3. Select:
   - **Branch**: `main`
   - **Deploy dev/test/prod**: Toggle as needed
   - **Unit**: Select infrastructure layer
   - **Domain**: `gdai-internal` (or your domain)
4. Click **Run workflow**

### Monitoring

1. Click on the running workflow to see progress
2. View **plan** job output to review changes
3. For production, approve the deployment when prompted
4. View **apply** job output for deployment results

---

## Troubleshooting

### OIDC Authentication Failures

**Error**: `AADSTS70021: No matching federated identity record found`

**Solution**: Verify federated credential configuration — organization, repository, and environment names must match exactly.

### State Lock Errors

**Error**: `Error acquiring the state lock`

**Solution**:

1. Wait for other workflows to complete
2. Check Azure Storage for stuck lease
3. Use `terragrunt force-unlock <lock-id>` if needed

---

## Next Steps

- [Azure DevOps Setup](azure-devops-setup.md) - Alternative CI/CD platform
- [Quick Reference](quick-reference.md) - Common commands and tips
