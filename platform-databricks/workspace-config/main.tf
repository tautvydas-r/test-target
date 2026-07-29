#################################
#     WORKSPACE TO METASTORE    #
#################################

module "databricks_metastore_assignment" {
  source = "../../_modules/databricks/databricks_metastore_assignment/v1.07"

  workspace_id = var.workspace_id
  metastore_id = var.metastore_id
}

###########################################
#     DEFAULT NAMESPACE SETTING           #
###########################################

module "databricks_default_namespace_setting" {
  source = "../../_modules/databricks/databricks_default_namespace_setting/v1.07"

  default_catalog_name = "hive_metastore"
  depends_on = [
    module.databricks_metastore_assignment
  ]
  providers = {
    databricks = databricks.workspace
  }
}

####################################
#     ASSIGN WORKSPACE GRANTS      #
####################################

# THIS REQUIRES ACCOUNT ADMIN ROLE FOR THE SP
data "databricks_group" "groups" {
  for_each     = var.workspace_grants
  display_name = each.key
}

module "databricks_permission_assignment" {
  for_each = data.databricks_group.groups
  source   = "../../_modules/databricks/databricks_permission_assignment/v1.07"

  principal_id = each.value.id
  permissions  = var.workspace_grants[each.key].permissions
  depends_on = [
    module.databricks_metastore_assignment
  ]
  providers = {
    databricks = databricks.workspace
  }
}

####################################
#     GENERIC STORAGE CREDENTIAL   #
####################################

module "databricks_storage_credential" {
  source = "../../_modules/databricks/databricks_storage_credential/azure_managed_identity/v1.02"

  databricks_storage_credential_name = "${var.env}-sc"
  access_connector_id                = var.access_connector_id
  owner                              = var.azure_arm_client_id
  comment                            = "Storage credential for authenticating and accessing the storage in ${var.env} environment"
  force_destroy                      = true

  depends_on = [module.databricks_metastore_assignment]
  providers = {
    databricks = databricks.workspace
  }
}

###########################################
#     UNITY CATALOG STORAGE CONTAINER     #
###########################################

resource "azurerm_storage_container" "unity_catalog_container" {
  name                  = "unity-catalog"
  storage_account_id    = var.storage_account_id
  container_access_type = "private"
}

###########################################
#     UNITY CATALOG EXTERNAL LOCATION     #
###########################################

module "databricks_unity_catalog_el" {
  source = "../../_modules/databricks/databricks_external_location/v1.02"

  external_location_name = "${var.env}-unity-catalog-el"
  url = format("abfss://unity-catalog@%s.dfs.core.windows.net/",
    var.storage_account_name
  )
  credential_name = module.databricks_storage_credential.id
  owner           = var.azure_arm_client_id
  comment         = "Unity Catalog storage root in ${var.env} environment"
  skip_validation = true
  force_update    = true
  read_only       = false

  depends_on = [
    module.databricks_metastore_assignment,
    azurerm_storage_container.unity_catalog_container
  ]
  providers = {
    databricks = databricks.workspace
  }
}
