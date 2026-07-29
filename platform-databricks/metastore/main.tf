######################################################################
#     UNITY CATALOG METASTORE - ISOLATED MODULE                      #
#     This module creates the metastore infrastructure once per      #
#     region. It can be shared across multiple workspaces.           #
#     Set create_metastore = false to skip creation when using       #
#     an existing metastore.                                         #
######################################################################

locals {
  metastore_prefix              = "metastore-${lower(var.region)}"
  metastore_resource_group_name = "rg-${lower(local.metastore_prefix)}"
}

#############
#     RG    #
#############

// Create resource group for the metastore
module "metastore_resource_group" {
  count  = var.create_metastore ? 1 : 0
  source = "../../_modules/azure/resource_group/v1.02"

  resource_group_name     = local.metastore_resource_group_name
  resource_group_location = var.region
  tags                    = var.tags
}

####################################################
#     DATABRICKS ACCESS CONNECTOR FOR METASTORE    #
####################################################

// Create databricks access connector to be used by unity catalog metastore
module "azurerm_databricks_access_connector_metastore" {
  count  = var.create_metastore ? 1 : 0
  source = "../../_modules/azure/databricks_access_connector/v1.02"

  identity_name           = "dac-${local.metastore_prefix}"
  resource_group_name     = module.metastore_resource_group[0].resource_group_name
  resource_group_location = var.region
  tags                    = var.tags
}

######################################################
#     STORAGE ACCOUNT AND CONTAINER FOR METASTORE    #
######################################################

// Create storage account for the metastore
module "storage_account_metastore" {
  count  = var.create_metastore ? 1 : 0
  source = "../../_modules/azure/storage_account/v1.02"

  storage_account_name                    = "st${replace(local.metastore_prefix, "-", "")}"
  storage_account_resource_group_name     = module.metastore_resource_group[0].resource_group_name
  storage_account_resource_group_location = var.region
  tags                                    = var.tags
}

// Create a container in storage account to be used by unity catalog metastore as root storage
module "storage_metastore_container" {
  count  = var.create_metastore ? 1 : 0
  source = "../../_modules/azure/storage_container/v1.03"

  storage_name       = "${local.metastore_prefix}-container"
  storage_account_id = module.storage_account_metastore[0].id
}

// Assign the Storage Blob Data Contributor role to managed identity to allow unity catalog to access the storage
module "metastore_mi_data_contributor" {
  count  = var.create_metastore ? 1 : 0
  source = "../../_modules/azure/role_assignment/v1.02"

  role_assignment_scope = module.storage_account_metastore[0].id
  role_definition_name  = "Storage Blob Data Contributor"
  role_principal_id     = module.azurerm_databricks_access_connector_metastore[0].principal_id
}

####################
#     METASTORE    #
####################

// Create the unity catalog metastore in the provided region
module "databricks_metastore" {
  count  = var.create_metastore ? 1 : 0
  source = "../../_modules/databricks/databricks_metastore/v1.02"

  metastore_name = "${var.region}-metastore"
  region         = var.region
  storage_root = format("abfss://%s@%s.dfs.core.windows.net/",
    module.storage_metastore_container[0].name,
    module.storage_account_metastore[0].name
  )
  force_destroy = true
}

#########################################################
#     METASTORE DATA ACCESS THROUGH ACCESS CONNECTOR    #
#########################################################

// Assign managed identity to metastore for data access
module "databricks_metastore_data_access" {
  count  = var.create_metastore ? 1 : 0
  source = "../../_modules/databricks/databricks_metastore_data_access/v1.02"

  metastore_id          = module.databricks_metastore[0].id
  metastore_access_name = "metastore-key"
  access_connector_id   = module.azurerm_databricks_access_connector_metastore[0].id
  is_default            = false
  read_only             = false
  isolation_mode        = "ISOLATION_MODE_OPEN"
}
