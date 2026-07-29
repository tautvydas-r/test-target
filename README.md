# GDAI DB Platform Foundation Accelerator
Terragrunt/Terraform configuration for deploying Azure Databricks resources for the GDAI DB platform. State is stored in Azure Storage. Authenticate locally via Azure CLI as your own user (`az login`); CI uses OIDC.

## Project Structure

```
platform-databricks/
├── root.hcl                          # Root terragrunt config (providers, backend, shared inputs)
├── _templates/
│   └── databricks_domain/            # Shared template for domain resources
│       ├── main.tf                   # Orchestration with conditional resource creation
│       ├── variables.tf              # Input variables
│       ├── catalogs.tf               # Storage credentials, catalogs, landing zone external locations
│       ├── external_locations.tf     # Standalone external locations
│       ├── schemas.tf                # Schemas with optional custom storage roots
│       ├── clusters.tf              # Compute clusters
│       ├── pools.tf                  # Instance pools
│       ├── warehouses.tf             # SQL warehouses
│       ├── secret_scopes.tf          # Secret scopes
│       └── notification_destinations.tf
├── metastore/                        # Unity Catalog metastore (isolated, per-region state)
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── terragrunt.hcl
├── rg-and-workspace/                 # RG, workspace, storage, key vault, access connector, network, ADF
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── terragrunt.hcl
│   └── network/                      # VNet, subnets, NSGs, NAT gateway, NSP or private endpoints
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
├── workspace-config/                 # Metastore binding, default namespace, workspace grants
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── terragrunt.hcl
├── domain/                           # Domain-specific resources (separate state per domain per env)
│   └── gdai-internal/
│       └── terragrunt.hcl            # References _templates/databricks_domain
└── config/
    ├── rg-and-workspace/
    │   ├── _example.yml              # Full reference with all possible fields
    │   ├── dev.yml
    │   └── prod.yml
    └── domain/
        ├── _example.yml              # Full reference with all possible fields
        └── gdai-internal/            # Domain configs - one file per environment
            ├── dev.yml
            └── prod.yml
```

### Key Concepts

- **Metastore**: Created once per region with isolated state. Can be shared across environments/workspaces. Skippable via `DATABRICKS_METASTORE_ID` env var.
- **RG and Workspace**: Created once per environment (RG, Databricks workspace, storage account, key vault, access connector, optional network with private endpoints or NSP, optional ADF with git integration).
- **Workspace Config**: Binds the workspace to the metastore, sets the default namespace, and assigns workspace-level group grants. Uses both account-level and workspace-level Databricks providers.
- **Domain resources**: Created per domain per environment with separate state files. Each domain manages its own catalogs, schemas, external locations, clusters, pools, warehouses, secret scopes, and notification destinations.
- **Templates**: Shared Terraform code in `_templates/` that domains reference via `terraform.source`. Resource creation is controlled by `enabled_resources` in the domain config.
- **Config per environment**: Workspace config is a single `{env}.yml` per environment under `config/rg-and-workspace/`. Each domain has one YAML config file per environment containing all resource definitions. Example configs (`_example.yml`) document all available fields.

### Deployment Order

1. **Metastore** (once per region) - `platform-databricks/metastore/`
2. **RG and Workspace** (per environment) - `platform-databricks/rg-and-workspace/`
3. **Workspace Config** (per environment) - `platform-databricks/workspace-config/`
4. **Domains** (per domain per environment) - `platform-databricks/domain/{domain}/`

### State File Layout

| Module           | State key                                              |
|------------------|--------------------------------------------------------|
| metastore        | `databricks/metastore/{region}/terraform.tfstate`      |
| rg-and-workspace | `databricks/rg-and-workspace/{env}/terraform.tfstate`  |
| workspace-config | `databricks/workspace-config/{env}/terraform.tfstate`  |
| domain           | `databricks/domain/{domain}/{env}/terraform.tfstate`   |

## Prerequisites

**All developers** (plan via CI):
- [GitHub CLI](https://cli.github.com/) — for `make plan-gh` / `make get-plan-gh`
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) + `az extension add --name azure-devops` — for `make plan-ado` / `make get-plan-ado`
- [Make](https://www.gnu.org/software/make/) — `winget install GnuWin32.Make` on Windows

**Platform operators / admins** (direct local execution, in addition to above):
- Terraform >= 1.14.7
- Terragrunt >= 0.99.1
- Access to module repo `Twoday-GDAI/GDAI-TERRAFORM-MODULES`

## Environment variables
Copy `local.tfvars.sh.template` to `local.tfvars.sh` and fill in values:

```bash
cp local.tfvars.sh.template local.tfvars.sh
source local.tfvars.sh
```

Required variables:
```bash
# Authentication (local dev uses your own identity via `az login`)
export ARM_TENANT_ID=
export ARM_SUBSCRIPTION_ID=

# Remote State Configuration
export REMOTE_STATE_RESOURCE_GROUP=
export REMOTE_STATE_STORAGE_ACCOUNT=
export REMOTE_STATE_STORAGE_CONTAINER=tfstate

# Deployment Configuration
export TARGET_ENVIRONMENT=dev          # dev, test, or prod
export REGION=northeurope

# Databricks
export DATABRICKS_ACCOUNT_ID=
export DATABRICKS_METASTORE_ID=        # Optional: set to use existing metastore, leave empty to create new

# Network Configuration
export CIDR_VNET=10.0.0.0/16
export CIDR_PUBLIC_SUBNET=10.0.1.0/24
export CIDR_PRIVATE_SUBNET=10.0.2.0/24

# Private Endpoints (optional)
export PRIVATE_ENDPOINT_SETUP=                 # Set to 1 to enable private endpoints
export CIDR_PRIVATE_ENDPOINT_SUBNET=10.0.3.0/24
export AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=    # Set to 1 to allow Azure services to bypass Key Vault firewall
```

### Resource naming

All Azure and Databricks resource names are defined in the YAML config files under `config/`, not derived from environment variables. The `_example.yml` files document naming conventions and all available fields. This covers resource groups, key vaults, storage accounts, workspaces, network resources, ADF, access connectors, and all domain resources.

## Azure CLI login (local)
```bash
az login --tenant "$ARM_TENANT_ID"

az account set --subscription "$ARM_SUBSCRIPTION_ID"
```

You authenticate as yourself — no service principal or client secret. Ensure your identity has Storage Blob Data Contributor on the remote state account and the required roles in the target subscription.

## Running Terragrunt

### 1. Deploy metastore (once per region)
```bash
cd platform-databricks/metastore
terragrunt init
terragrunt plan
terragrunt apply
```

### 2. Deploy workspace resources (per environment)
```bash
cd platform-databricks/rg-and-workspace
terragrunt init
terragrunt plan
terragrunt apply
```

### 3. Configure workspace (per environment)
```bash
cd platform-databricks/workspace-config
terragrunt init
terragrunt plan
terragrunt apply
```

### 4. Deploy domain resources
```bash
cd platform-databricks/domain/gdai-internal
terragrunt init
terragrunt plan
terragrunt apply
```

### Deploy all at once
```bash
cd platform-databricks
terragrunt run-all init
terragrunt run-all plan
terragrunt run-all apply
```

## Using an existing metastore

If you have an existing Unity Catalog metastore, set the `DATABRICKS_METASTORE_ID` environment variable:

```bash
export DATABRICKS_METASTORE_ID=abc123-your-metastore-id
```

This will skip metastore creation and the metastore module dependency. The existing metastore ID will be used for workspace binding in `workspace-config`.

## Adding a new domain

### Option A: Use the `domain-scaffolder` Claude Code skill (recommended)

The repo ships with a Claude Code skill that walks you through scaffolding or updating a domain interactively. It prompts for environments, groups, catalogs, schemas, clusters, warehouses, secret scopes, and notification destinations, then generates the `config/domain/<domain>/<env>.yml` files and `domain/<domain>/terragrunt.hcl` in one pass.

In a Claude Code session at the repo root, invoke:

```
/domain-scaffolder
```

Or, to skip straight to updating an existing domain:

```
/domain-scaffolder update <domain>
```

The skill definition lives at `.claude/skills/domain-scaffolder/` — see `SKILL.md` there for the full interaction script.

### Option B: Manual scaffold

1. Create domain folder: `mkdir -p platform-databricks/domain/mydomain`
2. Copy an existing terragrunt.hcl: `cp platform-databricks/domain/gdai-internal/terragrunt.hcl platform-databricks/domain/mydomain/`
3. Update the `domain` local in the new `terragrunt.hcl`
4. Create domain config directory: `mkdir -p platform-databricks/config/domain/mydomain`
5. Copy the example config: `cp platform-databricks/config/domain/_example.yml platform-databricks/config/domain/mydomain/dev.yml`
6. Edit the config file. Key sections:
   - `enabled_resources` - list of resource types to create (e.g. `catalogs`, `schemas`, `clusters`, `instance_pools`, `sql_warehouses`, `secret_scopes`, `notification_destinations`, `external_locations`, `grants`)
   - `catalogs` - catalog definitions with optional landing zone external locations, grants, and schemas (each with optional `storage_root` and grants)
   - `external_locations` - standalone external locations for data outside UC-managed storage
   - `clusters` - cluster definitions (spark version, node type, workers, data security mode, grants)
   - `instance_pools` - instance pool definitions (node type, capacity, idle timeout, spot/on-demand, grants)
   - `sql_warehouses` - SQL warehouse definitions (cluster size, serverless, auto-stop, grants)
   - `secret_scopes` - Key Vault-backed secret scopes with ACL grants
   - `notification_destinations` - notification destinations (Teams, Slack, email, PagerDuty, webhook)

## Local plan workflow (developers)

Developers trigger plan-only CI runs from their branch and view structured per-unit summaries locally — no Azure credentials or state access required.

Copy `.env.example` to `.env` and fill in your CI config (gitignored):

```bash
cp .env.example .env
# edit .env: set AZDO_ORG, AZDO_PROJECT, AZDO_PIPELINE
```

Then use Make to trigger and retrieve plans:

```bash
# GitHub Actions
make plan-gh env=dev                                      # default: Domain unit, gdai-internal
make plan-gh env=dev unit="Entire stack"
make get-plan-gh run=<run-id>                             # prints per-unit summary

# Azure DevOps
make plan-ado env=dev
make plan-ado env=dev unit="Entire stack"
make get-plan-ado run=<build-id>
```

Each `make get-plan-*` command prints a per-unit summary in dependency order — no need to navigate CI logs.

## CI/CD

Pipeline configuration is in `.azuredevops/` (Azure DevOps) and `.github/workflows/` (GitHub Actions). Both support:
- Plan-only runs (no apply) for developer review before merge
- Manual trigger with selectable environments (dev, test, prod), units, and domains
- Per-unit plan summaries printed in Terragrunt dependency order
- Automatic executor IP whitelisting/removal via `scripts/add-executor-ip.sh` and `scripts/remove-executor-ip.sh`
- GitHub Actions uses OIDC for Azure authentication; Azure DevOps uses service connections and variable groups
- Azure DevOps pipeline has a `Plan only (skip apply)` parameter to safely review without applying

### Service principal permissions (CI/CD only)
The CI/CD deployment service principal (used via OIDC, not for local development) needs:
- **Storage Blob Data Contributor** on the remote state storage account
- **User Access Administrator** (scoped to the subscription) with a condition limiting assignable roles to:
  - Key Vault Administrator
  - Key Vault Secrets Officer
  - Key Vault Secrets User
  - Storage Blob Data Contributor
- **Account Admin** on the Databricks account (for metastore assignment and workspace grants)

## Documentation

Documentation is in `docs/` and built with [Zensical](https://github.com/zensical/zensical). It deploys to GitHub Pages on push to `main` when docs files change. To build locally:

```bash
pip install -r docs/requirements.txt
zensical build
```
