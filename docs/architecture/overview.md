# Architecture Overview

The platform follows a **4-layer deployment model** where each layer manages a specific scope of infrastructure with its own isolated Terraform state file.

## Deployment Layers

### 1. Metastore

Creates the Unity Catalog metastore for a given Azure region. Deployed **once per region** and can be shared across environments and workspaces.

!!! note
    If you already have a metastore, set the `DATABRICKS_METASTORE_ID` environment variable to skip creation. See the [Deployment Guide](../getting-started/deployment.md#using-an-existing-metastore).

### 2. RG and Workspace

Creates all per-environment Azure resources: resource group, Databricks workspace, storage account, key vault, networking, and optional Azure Data Factory. All resource names are defined explicitly in the YAML config file at `config/rg-and-workspace/{env}.yml`. The networking layer supports two modes controlled by the `PRIVATE_ENDPOINT_SETUP` environment variable:

- **NSP mode** (default) — Network Security Perimeter protects Storage and Key Vault with service tag-based access rules
- **Private Endpoints mode** — Dedicated private endpoints, DNS zones, and Databricks NCC for Storage and Key Vault connectivity

See [Components > Network Submodule](components.md#network-submodule) and [Private Endpoints and Network Security](../getting-started/local-setup.md#private-endpoints-and-network-security) for details.

### 3. Workspace Config

Binds the workspace to the metastore, sets the default catalog and schema namespace, and assigns workspace-level group grants. This layer uses **both** account-level and workspace-level Databricks providers.

### 4. Domain Resources

Creates domain-specific Databricks resources (catalogs, schemas, clusters, pools, warehouses, secret scopes, notification destinations). Each domain has **separate state per environment**, allowing independent lifecycle management.

## Dependency Graph

```mermaid
flowchart TD
    M[Metastore<br/><i>once per region</i>] --> WC[Workspace Config<br/><i>per environment</i>]
    RW[RG & Workspace<br/><i>per environment</i>] --> WC
    WC --> D1[Domain: gdai-internal<br/><i>per domain per env</i>]
    WC --> D2[Domain: other-domain<br/><i>per domain per env</i>]

    style M fill:#6B8E23,color:#fff
    style RW fill:#556B2F,color:#fff
    style WC fill:#FF6B35,color:#fff
    style D1 fill:#1a1a1a,color:#fff
    style D2 fill:#1a1a1a,color:#fff
```

## State File Layout

Each layer writes its state to a distinct key in Azure Storage:

| Module           | State Key                                              |
|------------------|--------------------------------------------------------|
| metastore        | `databricks/metastore/{region}/terraform.tfstate`      |
| rg-and-workspace | `databricks/rg-and-workspace/{env}/terraform.tfstate`  |
| workspace-config | `databricks/workspace-config/{env}/terraform.tfstate`  |
| domain           | `databricks/domain/{domain}/{env}/terraform.tfstate`   |

## Template System

Domain resources are defined in a shared template at `_templates/databricks_domain/`. Each domain's `terragrunt.hcl` references this template via `terraform.source`, passing domain-specific configuration from YAML files.

This means adding a new domain does **not** require writing any new Terraform code — only a `terragrunt.hcl` wrapper and YAML config files.

## Environment-Driven Behaviour

Several key environment variables control **what gets deployed** and **how modules connect**:

| Variable | Effect |
|----------|--------|
| `DATABRICKS_METASTORE_ID` | When set, skips metastore creation and removes the metastore dependency from workspace-config. The provided ID is used directly for workspace binding. |
| `PRIVATE_ENDPOINT_SETUP` | Switches between NSP mode (`0`, default) and private endpoints mode (`1`). Controls whether PE subnets, DNS zones, private endpoints, and Databricks NCC resources are created. |
| `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT` | When `1` (with PE mode enabled), Key Vault uses Azure services firewall bypass instead of a private endpoint — skipping Key Vault PE, DNS zone, and NCC PE rule creation. |
| `TARGET_ENVIRONMENT` | Determines which YAML configs are loaded and which state key path is used (`dev`, `test`, or `prod`). |

See the [Local Development Setup](../getting-started/local-setup.md) for the full variable reference.

## Config-as-Code

All environment-specific configuration lives in YAML files under `config/`:

- **RG and Workspace config**: `config/rg-and-workspace/{env}.yml` — resource names, key vault RBAC, storage RBAC, ADF settings, workspace grants, network resource names
- **Domain config**: `config/domain/{domain}/{env}.yml` — enabled resources, catalogs, schemas, clusters, pools, warehouses, secret scopes, notification destinations

This separation keeps the Terraform code generic and reusable while allowing per-environment and per-domain customization through simple YAML edits.
