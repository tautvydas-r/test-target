# Retrieve instance pool configuration and permissions
locals {
  # Convert pool list to map keyed by name
  pools = { for p in var.pool_config : p.name => p if local.pools_enabled }

  pool_grants = {
    for pool_name, pool_data in local.pools : pool_name => try(pool_data.grants, [])
    if local.grants_enabled
  }
}

##############################
#     INSTANCE POOLS         #
##############################

module "databricks_pool" {
  source = "../../../_modules/databricks/databricks_instance_pool/v1.23"

  for_each = local.pools

  instance_pool_name                    = each.value.name
  spark_version_latest_flag             = try(each.value.spark_version.latest, true)
  spark_version_lts_flag                = try(each.value.spark_version.long_term_support, true)
  node_min_cores                        = try(each.value.node_type.min_cores, 4)
  node_gb_per_core                      = try(each.value.node_type.gb_per_core, 14)
  node_category                         = try(each.value.node_type.category, "General Purpose")
  min_idle_instances                    = try(each.value.min_idle_instances, 0)
  max_capacity                          = try(each.value.max_capacity, 15)
  idle_instance_autotermination_minutes = try(each.value.idle_instance_autotermination_minutes, 15)
  custom_tags                           = merge(var.tags, try(each.value.custom_tags, {}))
  depends_on                            = [var.databricks_metastore_id]

  azure_attributes = {
    availability       = try(each.value.availability, "ON_DEMAND_AZURE")
    spot_bid_max_price = try(each.value.spot_bid_max_price, null)
  }
}

##############################
#     POOL PERMISSIONS       #
##############################

module "databricks_pool_permissions" {
  source = "../../../_modules/databricks/databricks_permissions/pool/v1.02"

  for_each = local.pool_grants

  instance_pool_id = module.databricks_pool[each.key].id
  privileges       = each.value
}
