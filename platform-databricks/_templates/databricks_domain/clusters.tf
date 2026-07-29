# Retrieve cluster configuration and permissions
locals {
  # Convert cluster list to map keyed by name
  clusters = { for c in var.cluster_config : c.name => c if local.clusters_enabled }

  cluster_grants = {
    for cluster_name, cluster_data in local.clusters : cluster_name => try(cluster_data.grants, [])
    if local.grants_enabled
  }
}

##############################
#          CLUSTERS          #
##############################

module "databricks_cluster" {
  source = "../../../_modules/databricks/databricks_cluster/v1.23"

  for_each = local.clusters

  cluster_name              = each.value.name
  spark_version_latest_flag = try(each.value.spark_version.latest, true)
  spark_version_lts_flag    = try(each.value.spark_version.long_term_support, true)
  node_min_cores            = try(each.value.node_type.min_cores, 4)
  node_gb_per_core          = try(each.value.node_type.gb_per_core, 14)
  node_category             = try(each.value.node_type.category, "General Purpose")
  autotermination_minutes   = try(each.value.autotermination_minutes, 10)
  min_workers               = try(each.value.min_workers, 1)
  max_workers               = try(each.value.max_workers, 4)
  data_security_mode        = try(each.value.data_security_mode, "USER_ISOLATION")
  whl_libraries             = try(each.value.whl_libraries, [])
  no_wait                   = try(each.value.wait_for_cluster_startup, false)
  custom_tags               = merge(var.tags, try(each.value.custom_tags, {}))
  depends_on                = [var.databricks_metastore_id]
}

##############################
#     CLUSTER PERMISSIONS    #
##############################

module "databricks_cluster_permissions" {
  source = "../../../_modules/databricks/databricks_permissions/cluster/v1.02"

  for_each = local.cluster_grants

  cluster_id = module.databricks_cluster[each.key].id
  privileges = each.value
}
