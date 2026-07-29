# Deployment Guide

Modules must be deployed in order due to dependencies between layers. Ensure you have completed the [Local Development Setup](local-setup.md) and sourced your environment variables before proceeding:

```bash
source local.tfvars.sh
```

## Deployment Order

```mermaid
flowchart LR
    A["1. Metastore"] --> B["2. RG & Workspace"]
    B --> C["3. Workspace Config"]
    C --> D["4. Domain Resources"]
```

### Step 1: Deploy Metastore (once per region)

```bash
cd platform-databricks/metastore
terragrunt init
terragrunt plan
terragrunt apply
```

!!! note
    The metastore only needs to be created once per Azure region. It can be shared across all environments and workspaces in that region.

If you already have a metastore, skip this step — see [Using an Existing Metastore](#using-an-existing-metastore) below.

### Step 2: Deploy RG and Workspace (per environment)

```bash
cd platform-databricks/rg-and-workspace
terragrunt init
terragrunt plan
terragrunt apply
```

This creates the resource group, Databricks workspace, storage account, key vault, and network infrastructure. The networking approach depends on your `PRIVATE_ENDPOINT_SETUP` setting:

- **`PRIVATE_ENDPOINT_SETUP=` (unset/0)**: Creates VNet with public and private subnets, NSGs, NAT Gateway, and a Network Security Perimeter (NSP) for Storage and Key Vault.
- **`PRIVATE_ENDPOINT_SETUP=1`**: Creates all of the above plus a private endpoint subnet, private DNS zones, private endpoints for Storage and Key Vault, and Databricks NCC configuration. See [Private Endpoints and Network Security](local-setup.md#private-endpoints-and-network-security) for the full resource breakdown.

### Step 3: Configure Workspace (per environment)

```bash
cd platform-databricks/workspace-config
terragrunt init
terragrunt plan
terragrunt apply
```

This binds the workspace to the metastore and sets up workspace-level grants. The metastore ID comes from either the Step 1 output or the `DATABRICKS_METASTORE_ID` environment variable.

### Step 4: Deploy Domain Resources

```bash
cd platform-databricks/domain/gdai-internal
terragrunt init
terragrunt plan
terragrunt apply
```

Repeat for each domain you want to deploy.

## Initial Deployment via CI

For a brand-new environment, select `unit=Entire stack`. Terragrunt applies modules in dependency order automatically, so `metastore` and `rg-and-workspace` are applied before `workspace-config` and domains — no special bootstrap step required.

!!! note "Compute resources during initial deployment"
    Cluster and instance pool configuration trigger live API calls to the Databricks workspace during plan. On a first deployment the workspace does not exist yet, so those calls fail. Add clusters and instance pools to the domain config only after the initial deployment has completed.

## Deploy All at Once (local operator)

Terragrunt can handle the full dependency chain automatically once the initial deployment has been completed:

```bash
cd platform-databricks
terragrunt run -all init
terragrunt run -all plan
terragrunt run -all apply
```

!!! warning
    `run -all` will deploy all modules in dependency order. Review the plan output carefully before applying.

## Using an Existing Metastore

If you already have a Unity Catalog metastore (e.g. from another workspace in the same region), set the environment variable to skip metastore creation:

```bash
export DATABRICKS_METASTORE_ID=44444444-4444-4444-4444-444444444444
```

This will:

- Skip the metastore module entirely (the `create_metastore` input becomes `false`)
- Skip metastore dependency outputs in `workspace-config` (`skip_outputs = true`)
- Use the provided metastore ID directly for workspace binding

You can then start deployment from Step 2:

```bash
source local.tfvars.sh

cd platform-databricks/rg-and-workspace
terragrunt init && terragrunt plan && terragrunt apply

cd ../workspace-config
terragrunt init && terragrunt plan && terragrunt apply

cd ../domain/gdai-internal
terragrunt init && terragrunt plan && terragrunt apply
```

## Deploying with Private Endpoints

To deploy with full private endpoint security, set the networking variables before deploying:

```bash
export PRIVATE_ENDPOINT_SETUP=1
export CIDR_PRIVATE_ENDPOINT_SUBNET=10.0.3.0/24
# Optionally allow Azure services to bypass Key Vault firewall:
# export AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=1

source local.tfvars.sh

cd platform-databricks/rg-and-workspace
terragrunt init
terragrunt plan   # Review: you should see PE subnet, DNS zones, PEs, NCC resources
terragrunt apply
```

!!! tip
    Review the `terragrunt plan` output carefully when enabling private endpoints. You should see the private endpoint subnet, private DNS zones, private endpoints for storage and key vault, and the Databricks NCC resources in the plan.

## Switching Between Environments

To deploy to a different environment, change `TARGET_ENVIRONMENT` and re-source:

```bash
# Deploy to dev
export TARGET_ENVIRONMENT=dev
source local.tfvars.sh
cd platform-databricks/rg-and-workspace
terragrunt init && terragrunt plan && terragrunt apply

# Deploy to prod
export TARGET_ENVIRONMENT=prod
source local.tfvars.sh
cd platform-databricks/rg-and-workspace
terragrunt init && terragrunt plan && terragrunt apply
```

Each environment has its own state file (e.g. `databricks/rg-and-workspace/dev/terraform.tfstate`) and its own config files (`config/rg-and-workspace/dev.yml`, `config/domain/gdai-internal/dev.yml`).

## Destroying Resources

To tear down resources, reverse the deployment order:

```bash
# 1. Destroy domain resources
cd platform-databricks/domain/gdai-internal
terragrunt destroy

# 2. Destroy workspace config
cd ../workspace-config
terragrunt destroy

# 3. Destroy RG and workspace
cd ../rg-and-workspace
terragrunt destroy

# 4. Destroy metastore (only if no longer needed by any workspace)
cd ../metastore
terragrunt destroy
```

Or destroy everything at once:

```bash
cd platform-databricks
terragrunt run-all destroy
```
