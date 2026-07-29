# Retrieve catalog configuration and permissions
locals {
  catalog_map = { for cat in var.catalog_config : cat.name => cat if local.catalogs_enabled }

  catalog_names = keys(local.catalog_map)

  catalog_grants = {
    for item in flatten([
      for catalog_name, catalog_data in local.catalog_map : [
        for grant in try(catalog_data.grants, []) : {
          key        = "${catalog_name}-${replace(grant.principal, " ", "-")}"
          catalog    = catalog_name
          principal  = grant.principal
          privileges = grant.privileges
        }
      ]
    ]) : item.key => item
    if local.grants_enabled
  }
}

####################
#     CATALOGS     #
####################

module "databricks_catalog" {
  source = "../../../_modules/databricks/databricks_catalog/v1.12"

  for_each = local.catalogs_enabled ? toset(local.catalog_names) : toset([])

  catalog_name = "${each.value}_${var.env}"
  comment      = try(local.catalog_map[each.value].comment, "Catalog for ${each.value} in ${var.env} environment")
  owner        = var.azure_arm_client_id
  storage_root = format("abfss://unity-catalog@%s.dfs.core.windows.net",
    var.storage_account_name
  )
  isolation_mode = "ISOLATED"
}

##########################
#     CATALOG GRANTS     #
##########################

module "databricks_catalog_grants" {
  source = "../../../_modules/databricks/databricks_grant/catalog/v1.02"

  for_each = local.catalog_grants

  catalog    = module.databricks_catalog[each.value.catalog].name
  principal  = each.value.principal
  privileges = each.value.privileges

  depends_on = [module.databricks_catalog]
}

###################################
#     LANDING ZONE CONTAINERS     #
###################################

locals {
  # Catalogs that require a landing zone external location
  catalogs_with_landing_zone = {
    for name, cat in local.catalog_map : name => cat
    if local.external_locations_enabled && try(cat.landing_zone_external_location, false)
  }
}

# Storage containers only for catalogs with landing_zone_external_location: true
resource "azurerm_storage_container" "landing_zone_container" {
  for_each = local.catalogs_with_landing_zone

  name                  = replace(each.key, "_", "-")
  storage_account_id    = var.storage_account_id
  container_access_type = "private"
}

###########################################
#     LANDING ZONE EXTERNAL LOCATIONS     #
###########################################

module "databricks_landing_zone_el" {
  source = "../../../_modules/databricks/databricks_external_location/v1.02"

  for_each = local.catalogs_with_landing_zone

  external_location_name = "${var.env}-${replace(each.key, "_", "-")}-landing-el"
  url = format("abfss://%s@%s.dfs.core.windows.net/",
    replace(each.key, "_", "-"),
    var.storage_account_name
  )
  credential_name = var.databricks_storage_credential_name
  owner           = var.azure_arm_client_id
  comment         = "Landing zone for ${each.key} in ${var.env}"
  skip_validation = true
  force_update    = true
  read_only       = false
  depends_on = [
    var.databricks_metastore_id,
    azurerm_storage_container.landing_zone_container
  ]
}

################################################
#     LANDING ZONE EXTERNAL LOCATION GRANTS    #
################################################

module "databricks_landing_zone_el_grants" {
  source = "../../../_modules/databricks/databricks_grants/external_location/v1.02"

  for_each = {
    for name, cat in local.catalogs_with_landing_zone : name => cat
    if local.grants_enabled && length(try(cat.landing_zone_external_location_grants, [])) > 0
  }

  external_location = "${var.env}-${replace(each.key, "_", "-")}-landing-el"
  privileges        = each.value.landing_zone_external_location_grants

  depends_on = [module.databricks_landing_zone_el]
}
