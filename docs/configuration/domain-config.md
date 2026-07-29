# Domain Configuration

Each domain has a YAML configuration file per environment at `platform-databricks/config/domain/{domain}/{env}.yml`. These files define all resources the domain manages. See `config/domain/_example.yml` for a fully commented reference.

## Adding a New Domain

### Option A: `domain-scaffolder` Claude Code skill (recommended)

A Claude Code skill is bundled with the repo to scaffold a domain interactively. It asks for environments, Entra ID groups, catalogs/schemas, clusters, warehouses, secret scopes and notification destinations, then writes the `config/domain/<domain>/<env>.yml` files and `domain/<domain>/terragrunt.hcl` for you.

From a Claude Code session at the repo root:

```
/domain-scaffolder
```

To update an existing domain instead of creating one:

```
/domain-scaffolder update <domain>
```

The skill definition lives at `.claude/skills/domain-scaffolder/` — its `SKILL.md` documents the full interaction and all prompts.

### Option B: Manual scaffold

1. **Create the domain folder**:
    ```bash
    mkdir -p platform-databricks/domain/mydomain
    ```

2. **Copy an existing `terragrunt.hcl`**:
    ```bash
    cp platform-databricks/domain/gdai-internal/terragrunt.hcl \
       platform-databricks/domain/mydomain/
    ```

3. **Update the `domain` local** in the new `terragrunt.hcl` to match your domain name.

4. **Create the config directory**:
    ```bash
    mkdir -p platform-databricks/config/domain/mydomain
    ```

5. **Create environment config files** (`dev.yml`, `test.yml`, `prod.yml`) following the structure below. You can copy `config/domain/_example.yml` as a starting point.

## Config Structure

### Enabled Resources

The `enabled_resources` list controls which resource types are created for this domain:

```yaml
enabled_resources:
  - catalogs
  - schemas
  - external_locations
  - grants
  - clusters
  - instance_pools
  - sql_warehouses
  - secret_scopes
  - notification_destinations
```

Only resource types listed here will be provisioned. Remove entries to skip resource creation.

### Catalog Configuration

All catalogs share a single `unity-catalog` storage container with a corresponding external location. Each catalog's `storage_root` is a subfolder within this container (`unity-catalog/{catalog_name}`).

Catalogs with `landing_zone_external_location: true` additionally get a dedicated storage container and external location for user file access.

```yaml
catalogs:
  - name: "my_catalog"
    comment: "Description of the catalog"
    landing_zone_external_location: true
    landing_zone_external_location_grants:
      - principal: "GroupName"
        privileges: ["ALL PRIVILEGES"]
      - principal: "GroupName"
        privileges: ["READ FILES", "WRITE FILES"]
    grants:
      - principal: "GroupName"
        privileges: ["ALL PRIVILEGES", "MANAGE"]
      - principal: "GroupName"
        privileges: ["USE CATALOG", "USE SCHEMA", "SELECT", "CREATE SCHEMA", "CREATE TABLE", "MODIFY"]
    schemas:
      - name: bronze
        comment: "Raw data landing zone"
        grants:
          - principal: "GroupName"
            privileges: ["USE SCHEMA", "SELECT", "MODIFY", "CREATE TABLE"]
        storage_root: "abfss://container@storageaccount.dfs.core.windows.net/bronze"
      - name: silver
        comment: "Cleansed and conformed data"
      - name: gold
        comment: "Business-ready aggregated data"
```

Key fields:

| Field | Description |
|-------|-------------|
| `name` | Catalog name (appended with `_{env}` at creation) |
| `comment` | Catalog description |
| `landing_zone_external_location` | When `true`, creates a dedicated storage container and external location for this catalog |
| `landing_zone_external_location_grants` | Grants on the landing zone external location |
| `grants` | Catalog-level grants |
| `schemas` | List of schemas within the catalog |
| `schemas[].storage_root` | Optional external storage root for the schema |

### External Location Configuration

Standalone external locations for accessing data outside the Unity Catalog managed storage (e.g., cross-account access, shared data lakes). These use the domain's shared storage credential.

```yaml
external_locations:
  - name: "landing-zone-raw"
    url: "abfss://raw@stlandingzonedev01.dfs.core.windows.net/"
    comment: "Landing zone for raw data files"
    read_only: false
    grants:
      - principal: "GroupName"
        privileges: ["ALL PRIVILEGES"]
      - principal: "GroupName"
        privileges: ["READ FILES", "WRITE FILES"]
```

### Cluster Configuration

```yaml
clusters:
  - name: "default_cluster"
    spark_version:
      latest: true
      long_term_support: true
    node_type:
      min_cores: 4
      gb_per_core: 4
      category: "General Purpose"
    autotermination_minutes: 10
    min_workers: 1
    max_workers: 4
    data_security_mode: "USER_ISOLATION"
    wait_for_cluster_startup: false
    grants:
      - group_name: "GroupName"
        permission_level: "CAN_MANAGE"
```

The `spark_version` and `node_type` blocks use dynamic lookups — you specify constraints and the module selects the best match from available options.

### Instance Pool Configuration

```yaml
instance_pools:
  - name: "default_pool"
    spark_version:
      latest: true
      long_term_support: true
    node_type:
      min_cores: 4
      gb_per_core: 14
      category: "General Purpose"
    min_idle_instances: 0
    max_capacity: 15
    availability: "ON_DEMAND_AZURE"
    idle_instance_autotermination_minutes: 15
    grants:
      - group_name: "GroupName"
        permission_level: "CAN_MANAGE"
```

### SQL Warehouse Configuration

```yaml
sql_warehouses:
  - name: "SQL Warehouse"
    cluster_size: "2X-Small"
    min_num_clusters: 1
    max_num_clusters: 2
    enable_serverless_compute: true
    auto_stop_mins: 1
    grants:
      - group_name: "GroupName"
        permission_level: "CAN_MANAGE"
```

### Secret Scope Configuration

Key Vault-backed secret scopes with per-scope ACLs. Each scope is backed by the Key Vault from the rg-and-workspace module.

```yaml
secret_scopes:
  - name: "my-domain-secret-scope"
    acls:
      - principal: "GroupName"
        permission: "MANAGE"
      - principal: "GroupName"
        permission: "READ"
```

Available ACL permissions: `READ`, `WRITE`, `MANAGE`.

### Notification Destinations

```yaml
notification_destinations:
  - name: "Team Alerts - Teams"
    destination_kind: "MICROSOFT_TEAMS"
    teams_url: "https://outlook.office.com/webhook/..."
```

## Full Example

See the actual dev environment config for reference:

??? example "gdai-internal/dev.yml"

    ```yaml
    enabled_resources:
      - catalogs
      - schemas
      - external_locations
      - grants
      - clusters
      - instance_pools
      - sql_warehouses
      - secret_scopes
      - notification_destinations

    catalogs:
      - name: "gdai_domain"
        comment: "Domain based catalog for GDAI internal domain data"
        landing_zone_external_location: true
        landing_zone_external_location_grants:
          - principal: "T3-U-GDAI-All-Admins"
            privileges: ["ALL PRIVILEGES"]
          - principal: "T3-U-GDAI-DB-Developers"
            privileges: ["READ FILES", "WRITE FILES"]
        grants:
          - principal: "T3-U-GDAI-All-Admins"
            privileges: ["ALL PRIVILEGES", "MANAGE"]
          - principal: "T3-U-GDAI-DB-Developers"
            privileges: ["USE CATALOG", "USE SCHEMA", "SELECT", "CREATE SCHEMA", "CREATE TABLE", "MODIFY"]
          - principal: "T3-U-GDAI-All-Stakeholders"
            privileges: ["USE CATALOG", "USE SCHEMA", "SELECT"]

      - name: "gdai_raw"
        comment: "Layer based catalog for raw data"
        landing_zone_external_location: false
        grants:
          - principal: "T3-U-GDAI-All-Admins"
            privileges: ["ALL PRIVILEGES", "MANAGE"]

    clusters:
      - name: "default_cluster"
        spark_version:
          latest: true
          long_term_support: true
        node_type:
          min_cores: 4
          gb_per_core: 4
          category: "General Purpose"
        autotermination_minutes: 10
        min_workers: 1
        max_workers: 4
        data_security_mode: "USER_ISOLATION"

    instance_pools:
      - name: "default_pool"
        spark_version:
          latest: true
          long_term_support: true
        node_type:
          min_cores: 4
          gb_per_core: 14
          category: "General Purpose"
        min_idle_instances: 0
        max_capacity: 15
        availability: "ON_DEMAND_AZURE"
        idle_instance_autotermination_minutes: 15

    sql_warehouses:
      - name: "SQL Warehouse"
        cluster_size: "2X-Small"
        enable_serverless_compute: true
        auto_stop_mins: 1

    secret_scopes:
      - name: "twoday-gdai-internal-secret-scope"
        acls:
          - principal: "T3-U-GDAI-All-Admins"
            permission: "MANAGE"
          - principal: "T3-U-GDAI-DB-Developers"
            permission: "READ"
    ```
