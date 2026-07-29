---
name: domain-scaffolder
description: Interactive wizard to scaffold or update a Databricks domain — generates config YAML files and terragrunt.hcl for new domains, or modifies existing domain configs with consistent cross-environment changes and destructiveness warnings.
argument-hint: "[optional: domain name, e.g. 'sales' or 'marketing', or 'update sales' to modify existing]"
---

# Domain Scaffolder

You are scaffolding or updating a Databricks domain for the GDAI DB Platform Foundation. This is an interactive wizard — collect information one phase at a time, then generate/modify files at the end.

## Reference Files (read these before generating)

- `platform-databricks/domain/gdai-internal/terragrunt.hcl` — HCL template (only the `domain` local changes)
- `platform-databricks/config/domain/gdai-internal/dev.yml` — YAML structure reference
- `platform-databricks/config/domain/_example.yml` — full annotated example of every possible field
- `local.tfvars.sh.template` — environment variable reference

**IMPORTANT:** The `gdai-internal` domain is the sample domain that ships with the repo. Do NOT use any gdai-internal-specific values (principal/group names like `T3-U-GDAI-*`, catalog name prefixes like `gdai_*`, secret scope names, etc.) as suggested defaults when running the wizard. Reading these files is optional for the create flow (the YAML template in Step 9c is authoritative). They may be useful for the update flow if the YAML structure seems ambiguous.

**Scope of this skill:** The wizard only scaffolds per-domain resources (`config/domain/<domain>/` and `domain/<domain>/`). It does NOT modify the shared `rg-and-workspace/` or `workspace-config/` layers — those are per-workspace, not per-domain, and are assumed to already exist.

## Bundled Resources

- **`references/update-flow.md`** — Full update flow instructions. Read when user chooses "Update an existing domain"
- **`references/naming-and-rules.md`** — Naming conventions, privilege presets, error handling rules. Read when generating or validating names
- **`assets/terragrunt.hcl.template`** — Terragrunt HCL template. Copy and replace `{{DOMAIN}}` with actual domain name

## Wizard Steps

Run these steps **in order**. Use `AskUserQuestion` for each step. Do NOT dump all questions at once.

---

### Step 0: Choose Action

First, determine whether the user wants to create a new domain or update an existing one.

- If the argument contains "update" (e.g. `update sales`), read `references/update-flow.md` and follow that flow
- Otherwise, ask the user: **"Would you like to create a new domain or update an existing domain?"**
  - **Create a new domain** → proceed to Step 1 below
  - **Update an existing domain** → read `references/update-flow.md` and follow that flow

---

### Step 1: Domain Name

If a domain name was passed as an argument, use it. Otherwise ask the user.

**Validation rules (see `references/naming-and-rules.md` for full reference):**
- Lowercase alphanumeric and hyphens only (no underscores, no spaces)
- Cannot start or end with a hyphen
- Cannot be `gdai-internal` (that's the sample domain)
- Length 2-40 chars

**Check for conflicts:**
- Read the filesystem to see if `platform-databricks/config/domain/<domain>/` or `platform-databricks/domain/<domain>/` already exists
- If either exists, warn the user and ask if they want to continue (will overwrite)

---

### Step 2: Environment Selection

Ask which environments to generate config files for.

- Options: `dev`, `test`, `prod`
- Multi-select, default recommendation: `dev` + `prod`
- Each environment gets its own `<env>.yml` config file

---

### Step 3: Catalog Naming Prefix

The catalog naming prefix is a short application/project identifier used when generating recommended catalog names. See `references/naming-and-rules.md` for the full naming convention table.

This prefix is purely a scaffolding-time user choice. It should be short (3-8 chars), lowercase alphanumeric (underscores allowed since catalogs require them), and meaningful for the project/team.

**Examples:** `sales`, `fin`, `mkt`, `myproj`, `acme`

Ask the user: **"What short identifier (3-8 chars) should be used as a prefix for catalog names? (e.g., 'sales', 'fin')"**

Do NOT suggest `gdai`, `gdaidb`, or any value from the sample domain — let the user provide their own.

---

### Step 4: Enabled Resources

Ask which resource types to enable for this domain. Multi-select from:

- `catalogs` — Unity Catalog catalogs, storage containers
- `schemas` — Schemas within catalogs
- `external_locations` — Standalone external locations + per-catalog landing zones
- `grants` — Catalog, schema, and external location grants
- `clusters` — All-purpose compute clusters
- `instance_pools` — Instance pools for faster cluster startup
- `sql_warehouses` — SQL warehouses for BI/SQL workloads
- `secret_scopes` — Databricks secret scopes backed by Key Vault
- `notification_destinations` — Notification destinations (Teams, Slack, email, webhook)

**Default recommendation:** `catalogs`, `schemas`, `external_locations`, `grants` (minimum viable domain).

For each subsequent step (Catalogs, Clusters, etc.), **skip it entirely** if the corresponding resource type is not in `enabled_resources`.

---

### Step 5: Entra ID Groups (collect once, reuse everywhere)

To avoid asking for group names repeatedly, collect the groups up front. Ask the user for the display names of 1-4 groups that will be referenced by catalogs, clusters, warehouses, etc.

Present them by common role category:

1. **Admin group** (1 group, full control) — required
2. **Developer group(s)** (0+ groups, read/write access)
3. **Reader / stakeholder group(s)** (0+ groups, read only)
4. **Additional groups** (0+ groups, free-form — the user describes the intent)

Do NOT suggest `T3-U-GDAI-*`, `MyProject-*`, or any gdai-internal-specific group names. Let the user provide their own.

Store these for reuse in later steps. In each later step where grants are asked, offer presets based on these groups (e.g. "Admin → ALL PRIVILEGES + MANAGE, Developer → USE CATALOG + SELECT + MODIFY + CREATE TABLE, Reader → USE CATALOG + SELECT") but let the user customize.

---

### Step 6: Catalogs (skip if not enabled)

This is a loop. For each catalog, collect:

1. **Catalog name** — lowercase alphanumeric + underscores (Unity Catalog requirement)
   - Auto-suggest: `{prefix}_{purpose}` where `{prefix}` is the value collected in Step 3 and `{purpose}` is user-provided (e.g. `sales_domain`, `sales_landing`, `sales_raw`)
   - The template appends `_{env}` automatically — do NOT include env in the name
   - Validate: no hyphens, no spaces

2. **Comment** — free-form description. Suggest: `Catalog for <prefix> <purpose> data`

3. **Landing zone external location** — yes/no
   - If yes, the catalog gets an external location at `/landing/` in its storage container (for users to drop files)
   - Ask for grants on the landing zone (default: admin → ALL PRIVILEGES, developer → READ FILES + WRITE FILES)

4. **Grants** — use the groups from Step 5. Offer the preset:
   - Admin → `["ALL PRIVILEGES", "MANAGE"]`
   - Developer → `["USE CATALOG", "USE SCHEMA", "SELECT", "CREATE SCHEMA", "CREATE TABLE", "MODIFY", "CREATE MATERIALIZED VIEW", "CREATE VOLUME", "READ VOLUME", "WRITE VOLUME"]`
   - Reader → `["USE CATALOG", "USE SCHEMA", "SELECT"]`
   - Let the user customize

5. **Schemas** — 0 or more
   - Ask for a list of schema names (e.g. `bronze`, `silver`, `gold`, or whatever the user needs)
   - For each schema, ask for grants (default: same as catalog-level developer/reader grants, scoped to `USE SCHEMA` / `SELECT` / `MODIFY` / `CREATE TABLE`)
   - Optional: `storage_root` override (advanced — ask only if the user mentions custom storage)
   - Note: omit the `schemas` key entirely if the catalog has no schemas

After each catalog, ask: **"Add another catalog?"**

---

### Step 7: External Locations (skip if not enabled)

Standalone external locations (separate from catalog landing zones). This is a loop — most domains will have 0 of these; a catalog's landing zone already covers the common case.

For each external location, collect:
- **Name** (free-form, e.g. `landing-zone-raw`)
- **URL** (e.g. `abfss://raw@stlandingzonedev01.dfs.core.windows.net/`) — note: this is typically per-env
- **read_only** — yes/no
- **Comment** (optional)
- **Grants** — reuse groups from Step 5

After each, ask: **"Add another external location?"**

If the user says zero up front, emit an empty `external_locations:` section (preserved for clarity).

---

### Step 8: Clusters (skip if not enabled)

This is a loop. Default suggestion: one `default_cluster`. For each cluster, collect:

1. **Name** (e.g. `default_cluster`, `high_memory_cluster`)
2. **Spark version** — default: `latest: true`, `long_term_support: true`
3. **Node type** — ask for:
   - `min_cores` (default 4)
   - `gb_per_core` (default 4)
   - `category` (default `General Purpose`, options: `Memory Optimized`, `Compute Optimized`, etc.)
4. **Workers** — `min_workers` (default 1), `max_workers` (default 4)
5. **Autotermination minutes** (default 10)
6. **Data security mode** — default `USER_ISOLATION` (options: `SINGLE_USER`, `NO_ISOLATION`)
7. **wait_for_cluster_startup** — default `false`
8. **Grants** — use groups from Step 5. Preset:
   - Admin → `CAN_MANAGE`
   - Developer → `CAN_ATTACH_TO`
   - Reader → `CAN_ATTACH_TO`

**Per-env note:** `min_workers` / `max_workers` / `autotermination_minutes` are commonly smaller in dev than in prod. Ask if the user wants to set per-env values or keep identical across envs.

After each cluster, ask: **"Add another cluster?"**

---

### Step 9: Instance Pools (skip if not enabled)

Loop. For each pool, collect:

1. **Name** (e.g. `default_pool`, `spot_pool`)
2. **Spark version** — default `latest: true`, `long_term_support: true`
3. **Node type** — `min_cores` (default 4), `gb_per_core` (default 14), `category` (default `General Purpose`)
4. **Capacity** — `min_idle_instances` (default 0), `max_capacity` (default 15)
5. **Availability** — default `ON_DEMAND_AZURE` (options: `SPOT_WITH_FALLBACK_AZURE`)
   - If spot, ask for `spot_bid_max_price` (default `-1` = on-demand price)
6. **idle_instance_autotermination_minutes** (default 15)
7. **Grants** — Admin → `CAN_MANAGE`, Developer → `CAN_ATTACH_TO`

After each, ask: **"Add another instance pool?"**

---

### Step 10: SQL Warehouses (skip if not enabled)

Loop. For each warehouse, collect:

1. **Name** (free-form display name, e.g. `SQL Warehouse`, `ETL Warehouse`)
2. **cluster_size** — default `2X-Small` (options: `X-Small`, `Small`, `Medium`, `Large`, ...)
3. **min_num_clusters** (default 1), **max_num_clusters** (default 2)
4. **enable_serverless_compute** — default `true`
5. **auto_stop_mins** (default 1)
6. **Grants** — Admin → `CAN_MANAGE`, Developer → `CAN_USE`, Reader → `CAN_USE`

**Per-env note:** `cluster_size` is commonly smaller in dev than in prod. Ask whether to differ per env.

After each, ask: **"Add another SQL warehouse?"**

---

### Step 11: Secret Scopes (skip if not enabled)

Loop. For each scope, collect:

1. **Name** (free-form, e.g. `<project>-secret-scope`, `<project>-<domain>-secret-scope`)
2. **ACLs** — use groups from Step 5. Preset:
   - Admin → `MANAGE`
   - Developer → `WRITE` or `READ` (ask)
   - Reader → `READ`

After each, ask: **"Add another secret scope?"**

---

### Step 12: Notification Destinations (skip if not enabled)

Loop. For each destination, collect:

1. **Name** (e.g. `Team Alerts - Teams`)
2. **destination_kind** — default `MICROSOFT_TEAMS` (options: `SLACK`, `EMAIL`, `PAGERDUTY`, `WEBHOOK`)
3. **Kind-specific field:**
   - `MICROSOFT_TEAMS` → `teams_url`
   - `SLACK` → `slack_url`
   - `EMAIL` → `email_addresses` (list)
   - `PAGERDUTY` → `pagerduty_key`
   - `WEBHOOK` → `webhook_url`
4. **Per-env:** webhook URLs are typically per-env (different Teams channels for dev vs prod). Ask.

After each, ask: **"Add another notification destination?"**

---

### Step 13: Review & Confirm

Display a complete summary of everything that will be generated:

```
Files to create:
  platform-databricks/config/domain/<domain>/dev.yml
  platform-databricks/config/domain/<domain>/prod.yml
  platform-databricks/domain/<domain>/terragrunt.hcl

Configuration summary:
  Domain: <domain>
  Catalog prefix: <prefix>
  Environments: dev, prod
  Enabled resources: catalogs, schemas, grants, clusters, sql_warehouses, ...

  Groups (Step 5):
    Admin: <admin_group>
    Developer(s): <dev_group_1>, <dev_group_2>
    Reader(s): <reader_group>

  Catalogs (<count>):
    - <name> (<schemas joined>) [landing zone: yes/no]
    - ...

  Clusters: <count> (<names>)
  Instance pools: <count>
  SQL warehouses: <count> (sizes: dev=<size>, prod=<size>)
  Secret scopes: <count>
  Notification destinations: <count>
```

Ask the user to confirm before generating.

---

### Step 14: Generate Files

#### 14a: Create directories

```
platform-databricks/config/domain/<domain>/
platform-databricks/domain/<domain>/
```

#### 14b: Generate `platform-databricks/domain/<domain>/terragrunt.hcl`

Copy `assets/terragrunt.hcl.template` and replace all `{{DOMAIN}}` with the actual domain name.

#### 14c: Generate `platform-databricks/config/domain/<domain>/<env>.yml` for each environment

Follow this exact YAML structure (reorder sections only as shown; omit sections not in `enabled_resources`):

```yaml
##############################################
# Domain Configuration - <domain> / <ENV>    #
##############################################

# Which resource types are enabled for this domain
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

############
# Catalogs #
############
catalogs:
  - name: "<prefix>_<purpose>"
    comment: "<catalog comment>"
    grants:
      - principal: "<admin_group>"
        privileges: ["ALL PRIVILEGES", "MANAGE"]
      - principal: "<dev_group>"
        privileges: ["USE CATALOG", "USE SCHEMA", "SELECT", "CREATE SCHEMA", "CREATE TABLE", "MODIFY", "CREATE MATERIALIZED VIEW", "CREATE VOLUME", "READ VOLUME", "WRITE VOLUME"]
      - principal: "<reader_group>"
        privileges: ["USE CATALOG", "USE SCHEMA", "SELECT"]
    landing_zone_external_location: true          # or false; omit landing_zone_external_location_grants when false
    landing_zone_external_location_grants:
      - principal: "<admin_group>"
        privileges: ["ALL PRIVILEGES"]
      - principal: "<dev_group>"
        privileges: ["READ FILES", "WRITE FILES"]
    schemas:                                       # omit section entirely if no schemas
      - name: bronze
        comment: "Raw data landing zone"
        grants:
          - principal: "<dev_group>"
            privileges: ["USE SCHEMA", "SELECT", "MODIFY", "CREATE TABLE"]

######################
# External Locations #
######################
external_locations:                                # leave empty (just the key) if none

############
# Clusters #
############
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
      - group_name: "<admin_group>"
        permission_level: "CAN_MANAGE"
      - group_name: "<dev_group>"
        permission_level: "CAN_ATTACH_TO"

##################
# Instance Pools #
##################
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
      - group_name: "<admin_group>"
        permission_level: "CAN_MANAGE"
      - group_name: "<dev_group>"
        permission_level: "CAN_ATTACH_TO"

##################
# SQL Warehouses #
##################
sql_warehouses:
  - name: "SQL Warehouse"
    cluster_size: "2X-Small"
    min_num_clusters: 1
    max_num_clusters: 2
    enable_serverless_compute: true
    auto_stop_mins: 1
    grants:
      - group_name: "<admin_group>"
        permission_level: "CAN_MANAGE"
      - group_name: "<dev_group>"
        permission_level: "CAN_USE"

#################
# Secret Scopes #
#################
secret_scopes:
  - name: "<project>-<domain>-secret-scope"
    acls:
      - principal: "<admin_group>"
        permission: "MANAGE"
      - principal: "<dev_group>"
        permission: "READ"

#############################
# Notification Destinations #
#############################
notification_destinations:
  - name: "Team Alerts - Teams"
    destination_kind: "MICROSOFT_TEAMS"
    teams_url: "https://outlook.office.com/webhook/<per-env webhook>"
```

**Important YAML details:**
- The `<ENV>` in the header comment is uppercase (`DEV`, `TEST`, `PROD`)
- Omit entire top-level sections that are not in `enabled_resources`
- Catalog names use underscores; do not include env suffix (template appends `_{env}` at apply)
- `schemas:` section is omitted from a catalog if it has no schemas
- `landing_zone_external_location_grants:` is omitted when `landing_zone_external_location: false`
- Empty list sections (e.g. no external locations) may be written as just the key name with no value (matches existing style in `gdai-internal/dev.yml`)
- Use principal-as-group in grants (`principal_type` is not required in this platform — omit it)
- In `clusters` / `instance_pools` / `sql_warehouses` grants, the key is `group_name` and value is `permission_level` (NOT `principal` + `privileges`)
- In `catalogs` / `external_locations` / `schemas` grants, the key is `principal` + `privileges`
- In `secret_scopes.acls`, the key is `principal` + `permission`
- Use `#` section dividers matching the existing style (see `gdai-internal/dev.yml` for reference)
- For per-env values (cluster sizing, warehouse sizes, landing zone flags, webhook URLs), substitute the correct per-env value when generating each `<env>.yml`

---

### Step 15: Next Steps

After generating all files, print:

```
Domain '<domain>' scaffolded successfully!

Generated files:
  - platform-databricks/config/domain/<domain>/<env>.yml (for each env)
  - platform-databricks/domain/<domain>/terragrunt.hcl

Next steps:
  1. Review the generated files
  2. Source your environment: source local.tfvars.sh
  3. Set the target environment: export TARGET_ENVIRONMENT=dev
  4. Make sure the shared layers are applied first (rg-and-workspace, workspace-config).
     If not yet applied:
       cd platform-databricks/rg-and-workspace && terragrunt init && terragrunt apply
       cd ../workspace-config && terragrunt init && terragrunt apply
  5. Initialize and plan the new domain:
     cd platform-databricks/domain/<domain>
     terragrunt init
     terragrunt plan
  6. If the plan looks good: terragrunt apply
  7. Repeat for each additional environment by changing TARGET_ENVIRONMENT
```
