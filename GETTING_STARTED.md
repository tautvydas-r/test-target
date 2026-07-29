# Getting Started

Welcome to the Databricks Platform Foundation. This distribution contains everything needed to deploy and manage a production-ready Databricks workspace on Azure, including Unity Catalog, networking, compute, and domain-level resources.

Terraform modules are bundled in the `_modules/` folder — no external module repository access is required.

## 1. Prerequisites

- Azure subscription with Owner or Contributor + User Access Administrator rights
- Databricks account-level admin access
- Terraform >= 1.4.5 and Terragrunt installed
- Azure CLI installed and authenticated

## 2. Configure your environment

### Platform tags

Copy `platform-databricks/config/tags/_example.yml` to `platform-databricks/config/tags/{env}.yml` for each environment (e.g. `dev.yml`, `prod.yml`) and fill in your tag values:

```yaml
tags:
  Environment:  { env: "TARGET_ENVIRONMENT" }
  ProjectId:    "your-project-id"
  ProjectName:  "Your Project Name"
  Owner:        "owner@yourorg.com"
```

### Workspace configuration

Copy `platform-databricks/config/rg-and-workspace/_example.yml` to `platform-databricks/config/rg-and-workspace/{env}.yml` and fill in resource names, RBAC assignments, and network configuration for your environment.

### Remote state backend

Update the backend variables (`REMOTE_STATE_RESOURCE_GROUP`, `REMOTE_STATE_STORAGE_ACCOUNT`, `REMOTE_STATE_STORAGE_CONTAINER`) in your CI environment or local `.env` file.

## 3. Create your first domain

Copy `platform-databricks/domain/_example_domain/` to `platform-databricks/domain/{your-domain}/` and update the `domain` local in `terragrunt.hcl` to match your folder name.

Copy `platform-databricks/config/domain/_example.yml` directory as `platform-databricks/config/domain/{your-domain}/{env}.yml` and configure your catalogs, schemas, clusters, and grants.

## 4. Set up CI/CD

### GitHub Actions

Set the following repository secrets:

| Secret | Description |
|--------|-------------|
| `ARM_TENANT_ID` | Azure AD tenant ID |
| `ARM_CLIENT_ID` | Service principal client ID |
| `ARM_CLIENT_SECRET` | Service principal client secret (or use OIDC) |
| `ARM_SUBSCRIPTION_ID` | Azure subscription ID |
| `DATABRICKS_ACCOUNT_ID` | Databricks account ID |
| `REMOTE_STATE_RESOURCE_GROUP` | Resource group containing the Terraform state storage account |
| `REMOTE_STATE_STORAGE_ACCOUNT` | Storage account name for Terraform state |
| `REMOTE_STATE_STORAGE_CONTAINER` | Container name for Terraform state |

### Azure DevOps

Update `.azuredevops/terragrunt-main.yml` with your service connection names and variable group names, then import the pipeline.

## 5. Deploy

Run the deployment pipeline for each unit in order:

1. **Metastore** — one-time per region, skip if using an existing metastore (set `DATABRICKS_METASTORE_ID`)
2. **Resource Group and Workspace** — core Azure resources and Databricks workspace
3. **Workspace Config** — Unity Catalog setup, storage credentials
4. **Domain** — catalogs, schemas, compute, and grants per domain

Refer to `docs/getting-started/deployment.md` for detailed deployment steps.
