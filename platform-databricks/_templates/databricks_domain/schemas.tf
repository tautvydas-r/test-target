# Retrieve schema configuration and permissions
locals {
  # Flatten catalog-schema pairs from config (catalog_map is defined in catalogs.tf)
  catalog_schema_pairs = flatten([
    for catalog_name, catalog_data in(local.schemas_enabled ? local.catalog_map : tomap({})) : [
      for schema in try(catalog_data.schemas, []) : {
        catalog_name  = catalog_name
        schema_name   = schema.name
        comment       = try(schema.comment, "Schema for ${schema.name}")
        schema_grants = try(schema.grants, [])
        storage_root  = try(schema.storage_root, null)
      }
    ]
  ])

  catalog_schema_map = {
    for pair in local.catalog_schema_pairs : "${pair.catalog_name}-${pair.schema_name}" => pair
  }

  # Flatten schema grants for individual grant resources
  schema_grants = {
    for item in flatten([
      for pair in local.catalog_schema_pairs : [
        for grant in pair.schema_grants : {
          key        = "${pair.catalog_name}-${pair.schema_name}-${replace(grant.principal, " ", "-")}"
          catalog    = pair.catalog_name
          schema     = pair.schema_name
          principal  = grant.principal
          privileges = grant.privileges
        }
      ]
    ]) : item.key => item
    if local.grants_enabled
  }
}

###################
#     SCHEMAS     #
###################

module "databricks_schema" {
  source = "../../../_modules/databricks/databricks_schema/v1.02"

  for_each = local.catalog_schema_map

  catalog_name = "${each.value.catalog_name}_${var.env}"
  schema_name  = each.value.schema_name
  owner        = var.azure_arm_client_id
  comment      = each.value.comment
  storage_root = each.value.storage_root

  depends_on = [
    var.databricks_metastore_id,
    module.databricks_catalog
  ]
}

##########################
#     SCHEMA GRANTS      #
##########################

module "databricks_schema_grants" {
  source = "../../../_modules/databricks/databricks_grant/schema/v1.02"

  for_each   = local.schema_grants
  schema     = module.databricks_schema["${each.value.catalog}-${each.value.schema}"].id
  principal  = each.value.principal
  privileges = each.value.privileges

  depends_on = [module.databricks_schema]
}
