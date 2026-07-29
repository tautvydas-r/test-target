#####################################
# GDAI Internal Domain Configuration
#####################################
# This is the ONLY file needed per domain.
# All configuration comes from a single YAML file per environment:
# config/domain/gdai_internal/{env}.yml

include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  # Domain identifier - this is the only thing that changes per domain
  domain = "_example_domain"

  # Reference env from root instead of calling get_env again
  env = include.root.locals.env

  # Load the single domain config file for this environment
  config_path   = "${get_repo_root()}/platform-databricks/config/domain/${local.domain}"
  domain_config = try(yamldecode(file("${local.config_path}/${local.env}.yml")), {})

  # Extract configurations from the single file
  enabled_resources               = try(local.domain_config.enabled_resources, [])
  catalog_config                  = try(local.domain_config.catalogs, [])
  external_location_config        = try(local.domain_config.external_locations, [])
  cluster_config                  = try(local.domain_config.clusters, [])
  pool_config                     = try(local.domain_config.instance_pools, [])
  warehouse_config                = try(local.domain_config.sql_warehouses, [])
  secret_scope_config             = try(local.domain_config.secret_scopes, [])
  notification_destination_config = try(local.domain_config.notification_destinations, [])
}

# Remote state - single state file per domain per environment
remote_state {
  backend = "azurerm"
  config = merge(
    include.root.locals.backend_config,
    { key = "databricks/domain/${local.domain}/${local.env}/terraform.tfstate" }
  )
}

# Point to the shared domain template
terraform {
  source = "${get_repo_root()}/platform-databricks/_templates/databricks_domain"
}

# Generate Databricks workspace provider
# Uses azure-cli auth which works with:
# - Azure CLI for local development (az login)
# - Federated Credentials in CI (az login --federated-token)
generate "databricks_provider" {
  path      = "databricks_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "databricks" {
  host      = var.databricks_workspace_url
  auth_type = "azure-cli"
}
EOF
}

# Dependency on workspace resources
dependency "workspace" {
  config_path = "../../rg-and-workspace"

  mock_outputs = {
    workspace_url                   = "https://mock.azuredatabricks.net"
    azure_workspace_resource_id     = "mock-workspace-resource-id"
    databricks_storage_account_name = "mockstorageaccount"
    databricks_storage_account_id   = "/subscriptions/mock/resourceGroups/mock/providers/Microsoft.Storage/storageAccounts/mockstorageaccount"
    databricks_access_connector_id  = "mock-access-connector-id"
    key_vault_id                    = "mock-key-vault-id"
    key_vault_uri                   = "https://mock-key-vault.vault.azure.net"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# Dependency on workspace-config
dependency "workspace_config" {
  config_path = "../../workspace-config"

  mock_outputs = {
    metastore_id                         = get_env("DATABRICKS_METASTORE_ID", "mock-metastore-id")
    storage_credential_name              = "mock-storage-credential"
    unity_catalog_container_name         = "unity-catalog"
    unity_catalog_external_location_name = "mock-unity-catalog-el"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# Pass all configurations to the template
inputs = {
  # Domain-specific inputs
  env               = local.env
  enabled_resources = local.enabled_resources

  # Workspace connection from workspace dependencies
  # (databricks_workspace_url is consumed by the generated databricks_provider.tf above)
  databricks_workspace_url = dependency.workspace.outputs.workspace_url
  databricks_metastore_id  = dependency.workspace_config.outputs.metastore_id

  # Storage and access from workspace dependencies
  storage_account_name = dependency.workspace.outputs.databricks_storage_account_name
  storage_account_id   = dependency.workspace.outputs.databricks_storage_account_id
  key_vault_id         = dependency.workspace.outputs.key_vault_id
  key_vault_uri        = dependency.workspace.outputs.key_vault_uri

  # Workspace-level storage credential created in workspace-config
  databricks_storage_credential_name = dependency.workspace_config.outputs.storage_credential_name

  # Resource configs - directly from domain config
  catalog_config                  = local.catalog_config
  external_location_config        = local.external_location_config
  cluster_config                  = local.cluster_config
  pool_config                     = local.pool_config
  warehouse_config                = local.warehouse_config
  secret_scope_config             = local.secret_scope_config
  notification_destination_config = local.notification_destination_config
}
