# Workspace Configuration Module
# Binds the workspace to the metastore, sets default namespace,
# and assigns workspace-level grants.
# State is per-environment (each workspace gets its own config).
# Depends on rg-and-workspace (for workspace ID) and metastore (for metastore ID).

include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

#####################################################################
#                     Backend Configuration                          #
#####################################################################

remote_state {
  backend = "azurerm"
  config = merge(
    include.root.locals.backend_config,
    { key = "databricks/workspace-config/${include.root.locals.env}/terraform.tfstate" }
  )
}

#####################################################################
#                     Provider Generation                            #
#####################################################################

# Generate both account-level and workspace-level Databricks providers
# - Default (no alias): account-level for metastore assignment + group lookups
# - workspace alias: workspace-level for default namespace + permission assignment
generate "databricks_provider" {
  path      = "databricks_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "databricks" {
  host       = "https://accounts.azuredatabricks.net"
  account_id = var.databricks_account_id
  auth_type  = "azure-cli"
}

provider "databricks" {
  alias                       = "workspace"
  azure_workspace_resource_id = var.azure_workspace_resource_id
  auth_type                   = "azure-cli"
}
EOF
}

#####################################################################
#                     Configuration                                  #
#####################################################################

locals {
  env = include.root.locals.env

  # Read from unified rg-and-workspace config
  rg_and_workspace_config = try(yamldecode(file("${get_repo_root()}/platform-databricks/config/rg-and-workspace/${local.env}.yml")), {})

  # Workspace grants configuration (groups and their workspace permissions)
  workspace_grants_config = try(local.rg_and_workspace_config.databricks_workspace.workspace_grants, {})
}

#####################################################################
#                     Dependencies                                   #
#####################################################################

dependency "workspace" {
  config_path = "../rg-and-workspace"

  mock_outputs = {
    azure_workspace_id              = 0
    azure_workspace_resource_id     = "mock-workspace-resource-id"
    workspace_url                   = "https://mock.azuredatabricks.net"
    databricks_storage_account_id   = "/subscriptions/mock/resourceGroups/mock/providers/Microsoft.Storage/storageAccounts/mockstorageaccount"
    databricks_storage_account_name = "mockstorageaccount"
    databricks_access_connector_id  = "mock-access-connector-id"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "metastore" {
  config_path = "../metastore"

  # Skip if using existing metastore (DATABRICKS_METASTORE_ID is set)
  skip_outputs = get_env("DATABRICKS_METASTORE_ID", "") != ""

  mock_outputs = {
    metastore_id = get_env("DATABRICKS_METASTORE_ID", "mock-metastore-id")
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
  mock_outputs_merge_strategy_with_state  = "shallow"
}

#####################################################################
#                     Inputs                                         #
#####################################################################

inputs = {
  # Workspace connection from workspace dependency
  workspace_id                = dependency.workspace.outputs.azure_workspace_id
  azure_workspace_resource_id = dependency.workspace.outputs.azure_workspace_resource_id

  # Metastore ID - from metastore module or from env var if using existing
  metastore_id = get_env("DATABRICKS_METASTORE_ID", "") != "" ? get_env("DATABRICKS_METASTORE_ID") : dependency.metastore.outputs.metastore_id

  # Workspace grants
  workspace_grants = local.workspace_grants_config

  # Inputs for the workspace-level storage credential + unity-catalog container + external location
  env                  = local.env
  storage_account_id   = dependency.workspace.outputs.databricks_storage_account_id
  storage_account_name = dependency.workspace.outputs.databricks_storage_account_name
  access_connector_id  = dependency.workspace.outputs.databricks_access_connector_id
}
