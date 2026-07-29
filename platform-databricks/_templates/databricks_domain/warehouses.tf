# Retrieve warehouse configuration and permissions
locals {
  # Convert warehouse list to map keyed by name
  warehouses = { for w in var.warehouse_config : w.name => w if local.warehouses_enabled }

  warehouse_grants = {
    for warehouse_name, warehouse_data in local.warehouses : warehouse_name => try(warehouse_data.grants, [])
    if local.grants_enabled
  }
}

##################
# SQL WAREHOUSES #
##################

module "databricks_warehouse" {
  source = "../../../_modules/databricks/databricks_warehouse/v1.23"

  for_each = local.warehouses

  warehouse_name            = each.value.name
  cluster_size              = each.value.cluster_size
  min_num_clusters          = try(each.value.min_num_clusters, 1)
  max_num_clusters          = try(each.value.max_num_clusters, 1)
  enable_serverless_compute = try(each.value.enable_serverless_compute, false)
  auto_stop_mins            = try(each.value.auto_stop_mins, 10)
  custom_tags               = merge(var.tags, try(each.value.custom_tags, {}))
}

#########################
# WAREHOUSE PERMISSIONS #
#########################

module "databricks_warehouse_permissions" {
  source = "../../../_modules/databricks/databricks_permissions/warehouse/v1.02"

  for_each = local.warehouse_grants

  warehouse_id = module.databricks_warehouse[each.key].id
  privileges   = each.value
}
