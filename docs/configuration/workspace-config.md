# Workspace Configuration

Workspace and resource-level settings are defined in `platform-databricks/config/rg-and-workspace/{env}.yml`. Each environment has its own configuration file. See `config/rg-and-workspace/_example.yml` for a fully commented reference.

## Config Structure

The config file defines explicit resource names and settings for all Azure resources created by the rg-and-workspace module.

```yaml
# Resource names
resource_group:
  name: "rg-myproject-dev-01"

key_vault:
  name: "kv-myproject-dev-01"
  rbac_assignments:
    - display_name: "Group Name"
      role: "Key Vault Administrator"
  ip_rules:
    - "1.2.3.4"

storage_account:
  name: "stmyprojectdev01"
  ip_rules:
    - "1.2.3.4"

databricks_workspace:
  name: "dbw-myproject-dev-01"
  managed_rg_name: "rg-mng-myproject-dev-01"
  ncc: "ncc-myproject-dev-01"  # optional, for private endpoints
  workspace_grants:
    GroupName:
      permissions: ["ADMIN"]

databricks_access_connector:
  name: "dbac-myproject-dev-01"

# Azure Data Factory (optional)
adf:
  deploy_adf: false

# Network resource names
network:
  core:
    virtual_network:
      name: "vnet-myproject-dev"
    public_ip:
      name: "pip-myproject-dev"
    nat_gateway:
      name: "ngw-myproject-dev"
    public_subnet:
      name: "sn-myproject-dev-public"
    private_subnet:
      name: "sn-myproject-dev-private"
    public_nsg:
      name: "nsg-myproject-dev-public"
    private_nsg:
      name: "nsg-myproject-dev-private"
  nsp:
    perimeter:
      name: "nsp-myproject-dev"
    profile:
      name: "nspp-myproject-dev"
    access_rule:
      name: "nsp-access-rule-myproject-dev"
```

## Resource Names

All Azure resource names are defined explicitly in the config file rather than derived from naming conventions. This gives full control over naming and avoids the need to adhere to any predefined naming conventions enforced via environment variables.

| Config Key | Description |
|------------|-------------|
| `resource_group.name` | Azure Resource Group name |
| `key_vault.name` | Azure Key Vault name |
| `storage_account.name` | Azure Storage Account name |
| `databricks_workspace.name` | Databricks workspace name |
| `databricks_workspace.managed_rg_name` | Databricks managed resource group name |
| `databricks_access_connector.name` | Databricks access connector name |
| `network.core.*` | Network resource names (VNet, subnets, NSGs, NAT gateway) |
| `network.nsp.*` | Network Security Perimeter resource names |

## Key Vault RBAC

Assigns Azure Key Vault roles to Azure AD groups. Available roles:

| Role | Description |
|------|-------------|
| `Key Vault Administrator` | Full management of key vault and all contents |
| `Key Vault Secrets Officer` | Create, read, update, delete secrets |
| `Key Vault Secrets User` | Read secret contents |

The `ip_rules` list allows network access from specific IP addresses when the Key Vault firewall is enabled.

### Example

```yaml
key_vault:
  name: "kv-gdaidb-twoday-dev-01"
  rbac_assignments:
    - display_name: "T3-U-GDAI-All-Admins"
      role: "Key Vault Administrator"
    - display_name: "T3-U-GDAI-DB-Developers"
      role: "Key Vault Secrets Officer"
    - display_name: "T3-U-GDAI-All-Stakeholders"
      role: "Key Vault Secrets User"
  ip_rules:
    - "37.35.101.16"
```

## Storage Account RBAC

Assigns Azure Storage roles to Azure AD groups. The `ip_rules` list controls storage account firewall rules.

```yaml
storage_account:
  name: "stgdaidbtwodaydev01"
  ip_rules:
    - "37.35.101.16"
```

## Azure Data Factory

Controls whether ADF is deployed and its Azure DevOps Git integration:

| Field | Description |
|-------|-------------|
| `deploy_adf` | `true` or `false` — whether to create an ADF instance |
| `adf_vsts_configuration` | Azure DevOps Git integration settings (optional) |

```yaml
adf:
  deploy_adf: true
  name: "adf-myproject-dev-01"
  adf_vsts_configuration:
    azure_devops_org_name: "OrgName"
    azure_devops_project_name: "Project"
    azure_devops_repository_name: "Repo"
    collaboration_branch_name: "main"
    root_folder: "datafactory"
    publishing_enabled: "false"
```

## Workspace Grants

Assigns Databricks workspace-level permissions to groups. Defined under the `databricks_workspace` key:

```yaml
databricks_workspace:
  name: "dbw-gdaidb-twoday-dev-01"
  managed_rg_name: "rg-mng-gdaidb-twoday-dev-01"
  workspace_grants:
    T3-U-GDAI-All-Admins:
      permissions: ["ADMIN"]
    T3-U-GDAI-DB-Developers:
      permissions: ["ADMIN"]
    T3-U-GDAI-All-Stakeholders:
      permissions: ["USER"]
```

Available permission levels:

- `ADMIN` — Full workspace administration
- `USER` — Standard workspace access
