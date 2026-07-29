# Components

Detailed breakdown of each module and submodule in the platform.

## Metastore

**Path**: `platform-databricks/metastore/`
**State key**: `databricks/metastore/{region}/terraform.tfstate`

Creates the Unity Catalog metastore for a given Azure region. This is a one-time setup per region.

**Resources created**:

- Unity Catalog metastore
- Metastore data access configuration
- Storage credential for metastore root storage

**Providers**: Azure (`azurerm`), Databricks (account-level)

---

## RG and Workspace

**Path**: `platform-databricks/rg-and-workspace/`
**State key**: `databricks/rg-and-workspace/{env}/terraform.tfstate`

Creates all per-environment Azure infrastructure.

All resource names (resource group, workspace, storage account, key vault, access connector, network resources) are defined in the YAML config at `config/rg-and-workspace/{env}.yml` rather than derived from naming conventions.

**Resources created**:

- Azure Resource Group
- Azure Databricks Workspace
- Databricks Access Connector (managed identity for storage access)
- Storage Account (for Unity Catalog external locations)
- Key Vault (for secrets management)
- Network infrastructure (via submodule, 2 different modes)
- Azure Data Factory (optional)

**Providers**: Azure (`azurerm`)

### Network Submodule

**Path**: `platform-databricks/rg-and-workspace/network/`

Handles all networking for VNet-injected Databricks workspaces. The behaviour is controlled by the `PRIVATE_ENDPOINT_SETUP` and `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT` environment variables.

**Always created** (regardless of networking mode):

- Virtual Network (VNet)
- Public subnet (delegated to `Microsoft.Databricks/workspaces`)
- Private subnet (delegated to `Microsoft.Databricks/workspaces`)
- NAT Gateway with public IP (for outbound internet from both subnets)
- Network Security Groups for public and private subnets

**When `PRIVATE_ENDPOINT_SETUP=0`** (NSP mode — default):

- Network Security Perimeter (NSP) with profile
- NSP inbound access rule for `AzureDatabricksServerless` service tag
- NSP associations for Storage Account and Key Vault (Learning mode)
- Storage firewall allows subnet access + Azure services bypass

**When `PRIVATE_ENDPOINT_SETUP=1`** (Private Endpoints mode):

- Private endpoint subnet
- Private DNS zones (`privatelink.blob.core.windows.net`, `privatelink.dfs.core.windows.net`)
- DNS zone VNet links
- Private endpoints for Storage Account (blob and dfs)
- Databricks NCC + NCC workspace binding
- NCC private endpoint rules for Storage (blob + dfs) with auto-approval
- When `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=0`: also creates Key Vault private DNS zone, DNS link, private endpoint, and NCC PE rule
- When `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=1`: Key Vault uses Azure services firewall bypass instead of a private endpoint

See [Private Endpoints and Network Security](../getting-started/local-setup.md#private-endpoints-and-network-security) for configuration details.

---

## Workspace Config

**Path**: `platform-databricks/workspace-config/`
**State key**: `databricks/workspace-config/{env}/terraform.tfstate`

Configures the Databricks workspace after creation. This layer bridges account-level and workspace-level operations.

**Resources created**:

- Metastore-to-workspace binding
- Default catalog and schema namespace
- Workspace-level group grants (ADMIN, USER permissions)

**Providers**: Azure (`azurerm`), Databricks (account-level **and** workspace-level)

!!! info
    This module uses two Databricks providers because metastore binding requires account-level access, while workspace grants require workspace-level access.

---

## Domain Template

**Path**: `platform-databricks/_templates/databricks_domain/`

Shared Terraform template that all domains reference. Resource creation is controlled by the `enabled_resources` list in the domain's YAML config.

### Template Files

| File | Purpose |
|------|---------|
| `main.tf` | Orchestration with conditional resource creation |
| `variables.tf` | Input variables |
| `catalogs.tf` | Storage credentials, unity-catalog container, external locations, catalogs, landing zones |
| `external_locations.tf` | Standalone external locations (non-catalog) |
| `schemas.tf` | Schemas with optional custom storage roots |
| `clusters.tf` | Compute clusters |
| `pools.tf` | Instance pools |
| `warehouses.tf` | SQL warehouses |
| `secret_scopes.tf` | Secret scopes with ACLs |
| `notification_destinations.tf` | Notification destinations (e.g., Teams webhooks) |

### Available Resource Types

The `enabled_resources` list in the domain config controls which resources are created:

- `catalogs` — Unity Catalog catalogs with a shared `unity-catalog` storage container, per-catalog grants, and optional landing zone external locations
- `schemas` — Schemas within catalogs (with optional custom storage roots)
- `external_locations` — Standalone external locations for storage access outside Unity Catalog managed storage
- `grants` — Catalog, schema, and external location grants
- `clusters` — Compute clusters with auto-scaling
- `instance_pools` — Instance pools for faster cluster startup
- `sql_warehouses` — SQL warehouses for BI/SQL workloads
- `secret_scopes` — Key Vault-backed secret scopes with per-scope ACLs
- `notification_destinations` — Notification endpoints
