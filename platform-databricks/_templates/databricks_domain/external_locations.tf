# Retrieve external location configuration
locals {
  # Convert external location list to map keyed by name
  external_locations = { for el in var.external_location_config : el.name => el if local.external_locations_enabled }

  # External locations that have grants defined
  external_locations_with_grants = {
    for el_name, el_data in local.external_locations : el_name => el_data
    if local.grants_enabled && length(try(el_data.grants, [])) > 0
  }
}

##############################
#     EXTERNAL LOCATIONS     #
##############################

module "databricks_external_location" {
  source = "../../../_modules/databricks/databricks_external_location/v1.02"

  for_each = local.external_locations

  external_location_name = each.value.name
  url                    = each.value.url
  credential_name        = var.databricks_storage_credential_name
  owner                  = var.azure_arm_client_id
  comment                = try(each.value.comment, "External location ${each.value.name}")
  skip_validation        = try(each.value.skip_validation, true)
  force_update           = true
  read_only              = try(each.value.read_only, false)

  depends_on = [
    var.databricks_metastore_id
  ]
}

####################################
#     EXTERNAL LOCATION GRANTS     #
####################################

module "databricks_external_location_grants" {
  source = "../../../_modules/databricks/databricks_grants/external_location/v1.02"

  for_each = local.external_locations_with_grants

  external_location = each.value.name
  privileges        = each.value.grants

  depends_on = [module.databricks_external_location]
}
