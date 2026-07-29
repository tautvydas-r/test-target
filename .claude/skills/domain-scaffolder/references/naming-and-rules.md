# Naming Conventions & Rules

## Domain Naming

- **Domain folder / identifier:** lowercase alphanumeric + hyphens (e.g. `gdai-internal`, `sales`, `marketing`)
  - Used as the directory name under `config/domain/<domain>/` and `domain/<domain>/`
  - Also used in state file path: `databricks/domain/<domain>/<env>/terraform.tfstate`
  - Cannot start or end with a hyphen
  - Length 2-40 chars (safe for Azure resource state keys)

- **Catalog names:** lowercase alphanumeric + underscores (Unity Catalog requirement)
  - The template appends `_{env}` automatically (e.g. `my_domain` becomes `my_domain_dev` in dev)
  - Recommended pattern: `{prefix}_{purpose}` (e.g. `sales_domain`, `sales_landing`, `sales_raw`)
  - `{prefix}` is a scaffolding-time user choice — it is **not** sourced from any environment variable
  - Do **not** include the environment in the catalog name — it is appended automatically

## Naming Convention Reference

| Resource | Pattern | Constraints |
|----------|---------|-------------|
| Domain folder | `<domain>` (lowercase, hyphens ok) | Must be filesystem-safe |
| Catalog | `{prefix}_{purpose}` (lowercase, underscores) | Unity Catalog: alphanumeric + underscores only; env suffix added by template; `{prefix}` is a scaffolding-time user choice, not an env var |
| Schema | Free-form (e.g. `bronze`, `silver`, `gold`) | Unity Catalog: alphanumeric + underscores |
| Cluster | Free-form (e.g. `default_cluster`) | User decides |
| Instance pool | Free-form (e.g. `default_pool`, `spot_pool`) | User decides |
| SQL Warehouse | Free-form display name (e.g. `SQL Warehouse`, `ETL Warehouse`) | User decides |
| Secret scope | Free-form (e.g. `<project>-<domain>-secret-scope`) | User decides |
| Notification destination | Free-form display name | User decides |
| External location | Free-form (e.g. `landing-zone-raw`) | User decides |

## Principal Names (Entra ID Groups)

- Principals in `grants`, `role_assignments`, `acls`, and `rbac_assignments` refer to **Entra ID group display names**
- Examples from the existing codebase use patterns like `T3-U-GDAI-All-Admins`, `MyProject-Developers` — but these are customer-specific
- Do **not** suggest `T3-U-GDAI-*` or `MyProject-*` as defaults — those are sample values. Let the user provide their own

## Privilege Sets (common defaults)

Reasonable presets you can suggest to users — but always let them override:

**Catalog admin (full control):**
```yaml
["ALL PRIVILEGES", "MANAGE"]
```

**Catalog developer (read/write data + schemas):**
```yaml
["USE CATALOG", "USE SCHEMA", "SELECT", "CREATE SCHEMA", "CREATE TABLE", "MODIFY", "CREATE MATERIALIZED VIEW", "CREATE VOLUME", "READ VOLUME", "WRITE VOLUME"]
```

**Catalog reader (read only):**
```yaml
["USE CATALOG", "USE SCHEMA", "SELECT"]
```

**Landing zone external location — admin:**
```yaml
["ALL PRIVILEGES"]
```

**Landing zone external location — read/write:**
```yaml
["READ FILES", "WRITE FILES"]
```

**Landing zone external location — read only:**
```yaml
["READ FILES"]
```

## Cluster / Pool / Warehouse Permission Levels

| Resource | Admin | Developer | Reader |
|----------|-------|-----------|--------|
| Cluster | `CAN_MANAGE` | `CAN_ATTACH_TO` / `CAN_RESTART` | `CAN_ATTACH_TO` |
| Instance pool | `CAN_MANAGE` | `CAN_ATTACH_TO` | `CAN_ATTACH_TO` |
| SQL warehouse | `CAN_MANAGE` | `CAN_USE` | `CAN_USE` |

## Secret Scope ACL Permissions

- `MANAGE` — full control (create, list, read, write secrets + ACLs)
- `WRITE` — read + write secrets (no ACL changes)
- `READ` — read secrets only

## Error Handling

- If domain name validation fails, explain the rules and ask again
- If catalog name violates Unity Catalog rules (hyphens, spaces), suggest the underscore version
- If a directory already exists, warn and ask for explicit confirmation before overwriting
- If `enabled_resources` does not include the section a user configured (e.g. user defined clusters but did not enable `clusters`), warn and ask whether to auto-enable or skip
- Never generate files without user confirmation in the review step
