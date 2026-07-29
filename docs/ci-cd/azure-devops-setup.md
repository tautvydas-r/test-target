# Azure DevOps Setup

Step-by-step instructions for configuring Azure DevOps pipelines for the GDAI DB Platform Foundation.

## Overview

Azure DevOps pipelines use federated service connections for secure authentication to Azure. The apply stage uses a `deployment` job type, enabling environment-level approval gates.

## Prerequisites

- [x] Project Administrator access in Azure DevOps
- [x] Owner or Contributor access to the Azure subscription
- [x] Azure AD permissions to create app registrations

---

## Step 1: Create Azure AD App Registration

### 1.1 Create the App Registration

1. Go to [Azure Portal](https://portal.azure.com) > **Azure Active Directory** > **App registrations**
2. Click **New registration**
3. Configure:
   - **Name**: `sp-gdai-db-platform-dev` (or your preferred name)
   - **Supported account types**: Accounts in this organizational directory only
4. Click **Register**
5. Note the **Application (client) ID** and **Directory (tenant) ID**
6. Create a separate Service Principal per environment

### 1.2 Assign Azure RBAC Roles

| Role | Purpose |
|------|---------|
| Contributor | Create and manage resources |
| User Access Administrator | Manage RBAC assignments (Key Vault, Storage) |

---

## Step 2: Create Azure DevOps Service Connection

### 2.1 Using Workload Identity Federation (Recommended)

1. Go to **Project settings** > **Service connections**
2. Click **New service connection** > **Azure Resource Manager**
3. Select **App registration or managed identity (manual)** as Identity type
4. Select **Workload identity federation** as Credential
5. Define **Service Connection Name**
6. Note the **Issuer** and **Subject identifier** values
7. Go to Azure Portal > App Registration > **Certificates & secrets** > **Federated credentials**
8. Select **Other Issuer** and add a credential with the issuer/subject from Azure DevOps
9. Return to Azure DevOps and complete with **Subscription ID**, **Subscription name**, and **Application (client) ID**
10. Click **Verify and save**

!!! tip "Per-Environment Connections"
    Create separate service connections:

    - `GDAI-DB-DEV-SERVICE-CONNECTION`
    - `GDAI-DB-TEST-SERVICE-CONNECTION`
    - `GDAI-DB-PROD-SERVICE-CONNECTION`

---

## Step 3: Configure Variable Groups

1. Go to **Pipelines** > **Library** > **Variable groups**
2. Create a group per environment: `GDAI-DB-PLATFORM-DEV`, `GDAI-DB-PLATFORM-TEST`, `GDAI-DB-PLATFORM-PROD`
3. Add variables:

| Variable | Secret | Description |
|----------|--------|-------------|
| `ARM_TENANT_ID` | No | Azure AD tenant ID |
| `ARM_SUBSCRIPTION_ID` | No | Target subscription ID |
| `ARM_CLIENT_ID` | No | App registration client ID |
| `REMOTE_STATE_RESOURCE_GROUP` | No | State storage resource group |
| `REMOTE_STATE_STORAGE_ACCOUNT` | No | State storage account |
| `REMOTE_STATE_STORAGE_CONTAINER` | No | `tfstate` |
| `REGION` | No | Azure region |
| `DATABRICKS_ACCOUNT_ID` | Yes | Databricks account ID |
| `DATABRICKS_METASTORE_ID` | Yes | Metastore ID (optional) |
| `CIDR_VNET` | No | VNet CIDR |
| `CIDR_PUBLIC_SUBNET` | No | Public subnet CIDR |
| `CIDR_PRIVATE_SUBNET` | No | Private subnet CIDR |
| `CIDR_PRIVATE_ENDPOINT_SUBNET` | No | PE subnet CIDR |
| `PRIVATE_ENDPOINT_SETUP` | No | `0` or `1` |
| `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT` | No | `0` or `1` |

---

## Step 4: Create Environments

1. Go to **Pipelines** > **Environments**
2. Create environments: `dev`, `test`, `prod`
3. For `prod` (and optionally `test`), configure **Approvals and checks**:
   - Add **Approvals** check
   - Set minimum approvers
   - Uncheck "Allow approvers to approve their own runs"

---

## Step 5: Pipeline Files

### Main Pipeline

**File**: `.azuredevops/terragrunt-main.yml`

- **Trigger**: Manual only (`trigger: none`)
- **Parameters**:
  - `deploy_dev` / `deploy_test` / `deploy_prod` (boolean toggles)
  - `unit` (choice: `Metastore unit`, `Resource Group and Workspace unit`, `Workspace Config unit`, `Domain unit`, `Entire stack`)
  - `plan_only` (boolean, default: `false`) — when `true`, skips all apply stages; use for developer plan review
  - `domain` (string, default: `gdai-internal`)
- **Stages**: Sequential plan/apply per environment
- **Auto-configured**: Variable groups (`GDAI-DB-PLATFORM-{ENV}`) and service connections (`GDAI-DB-{ENV}-SERVICE-CONNECTION`) are resolved from the environment parameter

### Plan Template

**File**: `.azuredevops/templates/terragrunt-plan.yml`

Regular `job` that runs `terragrunt run -all plan` with domain folder validation.

### Apply Template

**File**: `.azuredevops/templates/terragrunt-apply.yml`

`deployment` job (enables environment approval gates) that runs `terragrunt run -all apply -auto-approve`.

---

## Step 6: Create Pipeline in Azure DevOps

1. Go to **Pipelines** > **New pipeline**
2. Select your repository source
3. Select **Existing Azure Pipelines YAML file**
4. Select `.azuredevops/terragrunt-main.yml`
5. Click **Save** (not Run)
6. Authorize service connections and variable groups when prompted

---

## Step 7: Running the Pipeline

1. Go to **Pipelines** > Select your pipeline > **Run pipeline**
2. Configure parameters:
   - **Deploy dev/test/prod**: Toggle as needed
   - **Unit**: Select infrastructure layer
   - **Domain**: `gdai-internal` (or your domain)
3. Click **Run**
4. For production, approve when prompted in the environment gate

!!! note "Smart Dependencies"
    The Azure DevOps pipeline has flexible environment chaining. PROD can depend directly on DEV if TEST is not deployed, avoiding unnecessary blocking.

---

## Troubleshooting

### Service Connection Errors

**Error**: `Failed to authorize resources`

**Solution**: Go to **Project settings** > **Service connections** > click connection > **Security** > ensure pipeline has access.

### Variable Group Access

**Error**: `Variable group not found or not authorized`

**Solution**: Go to **Pipelines** > **Library** > click variable group > **Pipeline permissions** > add your pipeline.

### Federated Identity Errors

**Error**: `AADSTS70021: No matching federated identity record found`

**Solution**: Verify the federated credential issuer URL and subject identifier match the Azure DevOps service connection.

---

## Next Steps

- [GitHub Actions Setup](github-actions-setup.md) - Alternative CI/CD platform
- [Quick Reference](quick-reference.md) - Common commands and tips
