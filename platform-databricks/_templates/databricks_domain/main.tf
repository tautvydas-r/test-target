#####################################
# Domain Template - Main Orchestration
#####################################
# This template creates domain-specific Unity Catalog resources
# based on enabled_resources variable.
# Each resource type is conditionally created using for_each with empty map when disabled.

locals {
  # Helper to check if a resource type is enabled
  catalogs_enabled                  = contains(var.enabled_resources, "catalogs")
  schemas_enabled                   = contains(var.enabled_resources, "schemas")
  external_locations_enabled        = contains(var.enabled_resources, "external_locations")
  grants_enabled                    = contains(var.enabled_resources, "grants")
  clusters_enabled                  = contains(var.enabled_resources, "clusters")
  pools_enabled                     = contains(var.enabled_resources, "instance_pools")
  warehouses_enabled                = contains(var.enabled_resources, "sql_warehouses")
  secret_scopes_enabled             = contains(var.enabled_resources, "secret_scopes")
  notification_destinations_enabled = contains(var.enabled_resources, "notification_destinations")
}