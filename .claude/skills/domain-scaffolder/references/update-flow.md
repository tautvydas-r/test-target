# Update Existing Domain

This flow is triggered when the user chooses "Update an existing domain" in Step 0.

## Table of Contents

- [Update Step 1: Select Domain](#update-step-1-select-domain)
- [Update Step 2: Display Current Config Summary](#update-step-2-display-current-config-summary)
- [Update Step 3: Select What to Change (Menu Loop)](#update-step-3-select-what-to-change-menu-loop)
- [Update Operations](#update-operations)
- [Update Step 4: Review & Confirm](#update-step-4-review--confirm)
- [Update Step 5: Apply Changes](#update-step-5-apply-changes)
- [Update Step 6: Next Steps](#update-step-6-next-steps)
- [Per-env vs Shared Field Rules](#per-env-vs-shared-field-rules)
- [Destructiveness Reference](#destructiveness-reference)

## Update Step 1: Select Domain

- Scan `platform-databricks/config/domain/` for existing domain directories (ignore `_example.yml`)
- List all found domains and let the user pick one
- If only one domain exists, confirm it with the user
- If a domain name was passed as argument (e.g. `update sales`), use it directly
- Read **ALL** `<env>.yml` files in the selected domain directory to load current state

---

## Update Step 2: Display Current Config Summary

Parse and display a compact overview:

```
Domain: <domain> | Environments: <env1>, <env2>, ...
Enabled resources: <comma-separated list>

Catalogs (<count>):
  1. <catalog_name> — <comment>
     Schemas: <s1>, <s2>
     Landing zone: yes/no
     Grants: <group1> (ALL PRIVILEGES), <group2> (USE CATALOG,...)
  2. ...

External locations (<count>): <name1>, <name2>
Clusters (<count>): <name1>, <name2>
Instance pools (<count>): <name1>
SQL warehouses (<count>): <name1>
Secret scopes (<count>): <name1>
Notification destinations (<count>): <name1>
```

For per-env values that differ (e.g. a catalog has `landing_zone_external_location: true` in dev but `false` in prod), surface the difference explicitly.

---

## Update Step 3: Select What to Change (Menu Loop)

Present a menu via `AskUserQuestion`:

1. **Toggle enabled_resources** (turn resource types on/off)
2. **Add a catalog**
3. **Modify a catalog** (add/remove schemas, update grants, toggle landing zone)
4. **Remove a catalog** (DESTRUCTIVE)
5. **Add / modify / remove external locations**
6. **Add / modify / remove clusters**
7. **Add / modify / remove instance pools**
8. **Add / modify / remove SQL warehouses**
9. **Add / modify / remove secret scopes**
10. **Add / modify / remove notification destinations**
11. **Add or remove an environment**
12. **Done — review and apply changes**

After each operation completes, loop back to this menu so users can queue multiple changes before applying.

---

## Update Operations

### Toggle enabled_resources

Show current `enabled_resources` list and let the user add/remove items. Warn when removing an item that has configured resources (e.g. removing `clusters` while `clusters:` section is non-empty will mean those clusters are destroyed).

### Add a Catalog

Reuse create flow's catalog questions: name, comment, grants, schemas, landing zone flag + grants. New catalog is appended to ALL env files (landing zone flag and grants can be shared or per-env — ask).

### Modify a Catalog

List catalogs, let user pick one. Present a sub-menu:
- **Update catalog comment** — safe, in-place
- **Update catalog grants** — safe, in-place (add/remove principals and privileges)
- **Add schemas** — safe; reuse schema questions
- **Remove schemas** — DESTRUCTIVE (tables + data lost)
- **Update schema grants** — safe, in-place
- **Toggle landing zone external location** — DESTRUCTIVE when toggling off (external location destroyed); safe when toggling on
- **Update landing zone grants** — safe, in-place
- **Rename catalog** — DESTRUCTIVE: catalog destroyed + recreated, all data lost

### Remove a Catalog

**DESTRUCTIVE WARNING:**
```
DESTRUCTIVE: Removing catalog "<name>" will destroy the catalog, all its
schemas, tables, volumes, and the associated storage container in ALL
environments. This cannot be undone.
```

Ask for explicit confirmation before queuing.

### External Locations

Standalone external locations (separate from catalogs' landing zones).
- **Add** — name, `url` (abfss://...), `read_only`, grants. Safe.
- **Modify** — update `read_only`, grants. Safe. Changing `url` is DESTRUCTIVE.
- **Remove** — DESTRUCTIVE (location destroyed; data in storage is NOT deleted, but UC binding is lost).

### Clusters

- **Add** — name, spark version, node type, min/max workers, security mode, grants
- **Modify** — update worker counts, autotermination, grants, spark version. Safe in-place.
- **Rename** — DESTRUCTIVE: cluster destroyed + recreated
- **Remove** — DESTRUCTIVE: cluster destroyed (active jobs fail)

### Instance Pools

- **Add** — name, node type, capacity, availability, grants
- **Modify** — update capacity, idle timeout, grants. Safe.
- **Remove** — DESTRUCTIVE: pool destroyed (clusters using it fail to start)

### SQL Warehouses

- **Add** — name, cluster_size, min/max clusters, serverless flag, auto_stop_mins, grants
- **Modify** — update cluster_size, counts, auto_stop, grants. Safe in-place.
- **Rename** — DESTRUCTIVE: warehouse destroyed + recreated
- **Remove** — DESTRUCTIVE: warehouse destroyed, in-flight queries fail

### Secret Scopes

- **Add** — name, ACLs. Safe.
- **Modify ACLs** — safe, in-place.
- **Rename** — DESTRUCTIVE: scope destroyed + recreated, secrets must be re-added
- **Remove** — DESTRUCTIVE: scope and all secrets lost

### Notification Destinations

- **Add** — name, kind, webhook/email target
- **Modify** — update target URL/email, safe if kind unchanged
- **Remove** — safe (alerts using it will lose routing, but no data loss)

### Add or Remove an Environment

**Add environment:**
- Ask which env to add (e.g. `test` if only `dev` and `prod` exist)
- Copy an existing env file as template
- Ask the user to confirm or modify catalog grants / landing zone flags / warehouse sizes per the new env's policy
- Generate the new `<env>.yml` file

**Remove environment:**
- DESTRUCTIVE WARNING: Config file will be deleted. Resources in that environment will be orphaned if not destroyed first via `terragrunt destroy`
- Ask for explicit confirmation
- Delete the `<env>.yml` file

---

## Update Step 4: Review & Confirm

Display a diff-style summary of ALL queued changes:

```
Changes to apply to domain '<domain>':

  [+] Added catalog: sales_silver (all envs)
  [+] Added schema: gold to catalog sales_domain (all envs)
  [~] Updated grants on catalog sales_domain (added MyProject-Analysts as reader)
  [~] Changed cluster default_cluster: max_workers 4 -> 8 (dev only)
  [-] Removed schema: staging from catalog sales_domain (DESTRUCTIVE)
  [-] Removed SQL warehouse: Legacy Warehouse (DESTRUCTIVE)
  [+] Added environment: test

DESTRUCTIVE changes are marked above. These will destroy resources and data.
Always run 'terragrunt plan' before 'terragrunt apply' to review.
```

Ask the user to confirm before applying.

---

## Update Step 5: Apply Changes

- Read each env YAML file
- Apply all queued changes to the parsed YAML structure
- Write back the modified YAML files
- Preserve `##` / `#` comment sections (catalog/schema dividers) where practical
- **Never touch `terragrunt.hcl`** — it does not need to change for config updates

---

## Update Step 6: Next Steps

Print:

```
Domain '<domain>' updated successfully!

Modified files:
  - platform-databricks/config/domain/<domain>/<env>.yml (for each modified env)

Next steps:
  1. Review the modified files
  2. Source your environment: source local.tfvars.sh
  3. For each environment, review changes:
     export TARGET_ENVIRONMENT=<env>
     cd platform-databricks/domain/<domain>
     terragrunt plan
  4. If the plan looks good: terragrunt apply
```

If any DESTRUCTIVE changes were made, add a prominent reminder:

```
DESTRUCTIVE changes were applied. Pay extra attention to the terragrunt plan output.
Resources marked for destruction will permanently lose data.
```

---

## Per-env vs Shared Field Rules

When applying updates, some fields typically change in ALL env files identically, while others vary per environment.

**Typically shared (apply identically to all env files unless user specifies otherwise):**
- Catalog names (the `_{env}` suffix is added by the template)
- Schema names and grants
- Grants (principal names, privileges) — same groups usually have same permissions across envs
- Secret scope names and ACLs
- External location names, URLs, and grants
- Cluster / pool / warehouse names and grants

**Typically per-env (may legitimately vary by environment):**
- `enabled_resources` (e.g. no clusters in prod if prod is serverless-only)
- Landing zone external location flag (`landing_zone_external_location`)
- Cluster `min_workers` / `max_workers` / `autotermination_minutes`
- Instance pool `max_capacity` / `idle_instance_autotermination_minutes`
- SQL warehouse `cluster_size`, `min_num_clusters`, `max_num_clusters`, `auto_stop_mins`
- Notification destination webhook URLs (per-env Teams channels, etc.)
- External location URLs (often point to env-specific storage accounts)

When updating a per-env field, ask for each env's value individually unless the user states a single value applies to all.

---

## Destructiveness Reference

| Operation | Destructive? | Consequence |
|-----------|-------------|-------------|
| Add catalog/schema/external location/cluster/pool/warehouse/secret scope | No | New resources created |
| Update catalog comment | No | In-place metadata update |
| Update grants (catalog, schema, external location, cluster, pool, warehouse, secret scope ACL) | No | In-place ACL update |
| Update cluster/pool/warehouse sizing | No | In-place update (may restart cluster) |
| Update auto-stop / autotermination | No | In-place update |
| Update notification destination target | No | In-place update |
| Toggle landing zone from false to true | No | New external location created |
| Remove schema | **Yes** | Tables and data permanently lost |
| Toggle landing zone from true to false | **Yes** | Landing zone external location destroyed |
| Remove catalog | **Yes** | Catalog + all schemas, tables, volumes, storage container destroyed |
| Rename catalog / schema / cluster / warehouse / secret scope | **Yes** | Resource destroyed + recreated, data/contents lost |
| Remove external location | **Yes** | UC binding lost (storage data not deleted, but access broken) |
| Remove cluster | **Yes** | Cluster destroyed; running jobs fail |
| Remove instance pool | **Yes** | Pool destroyed; dependent clusters cannot start |
| Remove SQL warehouse | **Yes** | Warehouse destroyed; in-flight queries fail |
| Remove secret scope | **Yes** | All secrets in scope lost |
| Change external location URL | **Yes** | UC binding destroyed + recreated |
| Remove environment | **Yes** | Config removed; resources orphaned if not destroyed first |
| Remove resource type from enabled_resources while config non-empty | **Yes** | Resources of that type destroyed |
