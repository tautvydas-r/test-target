# CI/CD Quick Reference

Quick reference for common CI/CD operations and configurations.

## Make Commands (local)

The Makefile wraps all CI plan operations.

### GitHub Actions

```bash
# Trigger a plan-only run (defaults: Domain unit, gdai-internal)
make plan-gh env=dev
make plan-gh env=dev unit="Entire stack"
make plan-gh env=dev unit="Domain unit" domain=my-domain

# Fetch plan summary once run completes
make get-plan-gh run=<run-id>
```

### Azure DevOps
Requires a .env file with the following variables added:

    AZDO_ORG=https://dev.azure.com/<YOUR_ORG>
    AZDO_PROJECT=YOUR_PROJECT
    AZDO_PIPELINE=YOUR_PIPELINE

```bash
# Trigger a plan-only run (defaults: Domain unit, gdai-internal)
make plan-ado env=dev
make plan-ado env=dev unit="Entire stack"
make plan-ado env=dev unit="Domain unit" domain=my-domain

# Fetch plan summary once run completes
make get-plan-ado run=<build-id>
```

Prereqs: `gh auth login` (GitHub) · `az login` + `az extension add --name azure-devops` (DevOps).

---

## GitHub Actions

### Trigger Workflow (UI)

1. Go to **Actions** > Select workflow > **Run workflow**
2. Select branch, environment toggles, unit, and domain
3. Click **Run workflow**

### GitHub CLI Commands

```bash
# List workflows
gh workflow list

# Trigger plan-only workflow
gh workflow run terragrunt-plan.yml \
  --ref my-feature-branch \
  -f environment=dev \
  -f unit="Domain unit" \
  -f domain=gdai-internal

# Trigger full apply workflow (requires approval by maintainers)
gh workflow run terragrunt-main.yml \
  -f deploy_dev=true \
  -f unit="Entire stack" \
  -f domain=gdai-internal

# View run status
gh run list --workflow=terragrunt-plan.yml

# Watch run in progress
gh run watch --exit-status

# View full log of completed run
gh run view --log
```

### Common Operations

| Action | How |
|--------|-----|
| View logs | Actions > Select run > Click job |
| Re-run failed | Actions > Select run > Re-run failed jobs |
| Cancel run | Actions > Select run > Cancel workflow |
| Approve deployment | Actions > Select run > Review pending deployments |

---

## Azure DevOps

### Trigger Pipeline (UI)

1. Go to **Pipelines** > Select pipeline > **Run pipeline**
2. Configure parameters (environment toggles, unit, domain, plan_only)
3. Click **Run**

Set **Plan only (skip apply)** to `true` for a plan-only review run.

### Common Operations

| Action | How |
|--------|-----|
| View logs | Click pipeline run > Click stage > Click job |
| Re-run | Click run > Rerun |
| Cancel | Click run > Cancel |
| Approve | Click run > Review > Approve |

---

## Authentication Setup Checklists

### GitHub OIDC

- Create Azure AD App Registration (per environment)
- Add federated credential for GitHub (per environment)
- Assign Azure RBAC roles (Contributor, User Access Admin)
- Grant Storage Blob Data Contributor on state storage account
- Add `ARM_CLIENT_ID` variable per environment in GitHub
- Add `ARM_TENANT_ID` repository variable
- Add `ARM_SUBSCRIPTION_ID` variable per environment
- Configure environment variables (CIDR, Databricks, etc.)

### Azure DevOps

- Create Azure AD App Registration (per environment)
- Create Service Connection (federated, per environment)
- Create Variable Group per environment (`GDAI-DB-PLATFORM-{ENV}`)
- Create Environments (dev, test, prod)
- Configure approvals for prod or other desired environments
- Authorize pipeline access to service connections and variable groups

---

## Environment Configuration Guidelines

### GitHub Environments

| Environment | Protection | Reviewers |
|-------------|------------|-----------|
| `dev` | None | None |
| `test` | Required | Team leads |
| `prod` | Required | 2+ approvers |

### Azure DevOps Environments

| Environment | Approvals | Notes |
|-------------|-----------|-------|
| dev | None | — |
| test | 1 approver | Optional |
| prod | 2 approvers | Required |

---

## Secrets & Variables Reference

### GitHub Secrets

| Secret | Description | Rotation |
|--------|-------------|----------|
| `DATABRICKS_ACCOUNT_ID` | Databricks account ID | — |
| `DATABRICKS_METASTORE_ID` | Metastore ID (optional, set to skip metastore creation) | — |

### GitHub Variables

All set per-environment under **Settings > Environments > Environment variables**:

| Variable | Description |
|----------|-------------|
| `ARM_TENANT_ID` | Azure AD tenant ID |
| `ARM_CLIENT_ID` | App registration client ID |
| `ARM_SUBSCRIPTION_ID` | Target subscription ID |
| `TARGET_ENVIRONMENT` | Environment name (`dev`, `test`, `prod`) |
| `REGION` | Azure region |
| `REMOTE_STATE_RESOURCE_GROUP` | State storage resource group |
| `REMOTE_STATE_STORAGE_ACCOUNT` | State storage account |
| `REMOTE_STATE_STORAGE_CONTAINER` | State container name |
| `CIDR_VNET` | VNet CIDR range |
| `CIDR_PUBLIC_SUBNET` | Public subnet CIDR |
| `CIDR_PRIVATE_SUBNET` | Private subnet CIDR |
| `CIDR_PRIVATE_ENDPOINT_SUBNET` | PE subnet CIDR (when PE enabled) |
| `PRIVATE_ENDPOINT_SETUP` | `0` (NSP) or `1` (private endpoints) |
| `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT` | `0` or `1` |

### Azure DevOps Variable Groups

| Variable | Secret | Description |
|----------|--------|-------------|
| `ARM_CLIENT_ID` | No | App client ID |
| `ARM_TENANT_ID` | No | Tenant ID |
| `ARM_SUBSCRIPTION_ID` | No | Subscription ID |
| `REMOTE_STATE_RESOURCE_GROUP` | No | State storage RG |
| `REMOTE_STATE_STORAGE_ACCOUNT` | No | State storage account |
| `REMOTE_STATE_STORAGE_CONTAINER` | No | State container |
| `REGION` | No | Azure region |
| `DATABRICKS_ACCOUNT_ID` | Yes | Databricks account ID |
| `DATABRICKS_METASTORE_ID` | Yes | Metastore ID |

---

## Terragrunt Commands

All commands should be run from the appropriate directory (e.g., `platform-databricks/domain/gdai-internal` for domain resources).

### Plan

```bash
# Single module
cd platform-databricks/domain/gdai-internal
terragrunt plan

# With lock timeout
terragrunt plan -lock-timeout=5m

# Entire stack (all modules in dependency order)
cd platform-databricks
terragrunt run -all plan
```

### Apply

```bash
# Single module
cd platform-databricks/domain/gdai-internal
terragrunt apply

# Auto-approve (CI/CD)
terragrunt apply -auto-approve -lock-timeout=5m

# Entire stack
cd platform-databricks
terragrunt run -all apply
```

### State

```bash
# List resources
terragrunt state list

# Show specific resource
terragrunt state show module.databricks_catalog[\"gdai_domain\"]

# Force unlock (use carefully, only in cases where lock is placed by yourself and really needs to be removed)
terragrunt force-unlock <lock-id>
```

---

## Troubleshooting Quick Fixes

### OIDC Token Issues

```bash
# Verify federated credential in Azure Portal
# Check: Organization, Repository, Environment names match exactly
```

### State Lock Issues

```bash
# Check lease status
az storage blob show \
  --account-name $REMOTE_STATE_STORAGE_ACCOUNT \
  --container-name tfstate \
  --name "databricks/domain/gdai-internal/dev/terraform.tfstate" \
  --query properties.lease

# Break lease (emergency only)
az storage blob lease break \
  --account-name $REMOTE_STATE_STORAGE_ACCOUNT \
  --container-name tfstate \
  --blob-name "databricks/domain/gdai-internal/dev/terraform.tfstate"
```

---

## Tool Versions

| Tool | Version |
|------|---------|
| Terraform | 1.14.7 |
| Terragrunt | 0.99.1 |
| Azure CLI | Latest |
| azurerm provider | 4.59.0 |
| databricks provider | 1.53.0 |
