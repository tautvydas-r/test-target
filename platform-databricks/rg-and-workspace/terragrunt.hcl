# Databricks Workspace Configuration
# Creates RG, Databricks workspace, storage account, key vault, network, and optionally ADF
# Resources here are created once per environment (not domain-split)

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
    { key = "databricks/rg-and-workspace/${include.root.locals.env}/terraform.tfstate" }
  )
}

#####################################################################
#                     Configuration                                  #
#####################################################################

locals {
  # Reference env from root instead of calling get_env again
  env = include.root.locals.env

  # Unified workspace configuration
  rg_and_workspace_config = try(yamldecode(file("${get_repo_root()}/platform-databricks/config/rg-and-workspace/${local.env}.yml")), {})
}

#####################################################################
#                     Inputs                                         #
#####################################################################

inputs = {
  # Resource names from config
  resource_group_name              = local.rg_and_workspace_config.resource_group.name
  key_vault_name                   = local.rg_and_workspace_config.key_vault.name
  storage_account_name             = local.rg_and_workspace_config.storage_account.name
  databricks_workspace_name        = local.rg_and_workspace_config.databricks_workspace.name
  managed_resource_group_name      = local.rg_and_workspace_config.databricks_workspace.managed_rg_name
  access_connector_name            = local.rg_and_workspace_config.databricks_access_connector.name
  data_factory_name                = try(local.rg_and_workspace_config.adf.name, "")
  network_connectivity_config_name = try(local.rg_and_workspace_config.databricks_workspace.ncc, "")

  # Network resource names from config
  network_config = try(local.rg_and_workspace_config.network, {})

  # Network CIDR configuration
  cidr_vnet                    = get_env("CIDR_VNET", "")
  cidr_public_subnet           = get_env("CIDR_PUBLIC_SUBNET", "")
  cidr_private_subnet          = get_env("CIDR_PRIVATE_SUBNET", "")
  cidr_private_endpoint_subnet = get_env("CIDR_PRIVATE_ENDPOINT_SUBNET", "")

  # RBAC, IP rules, and ADF config from YAML
  key_vault_rbac_assignments       = try(local.rg_and_workspace_config.key_vault.rbac_assignments, [])
  key_vault_ip_rules               = try(local.rg_and_workspace_config.key_vault.ip_rules, [])
  storage_account_rbac_assignments = try(local.rg_and_workspace_config.storage_account.rbac_assignments, [])
  storage_account_ip_rules         = try(local.rg_and_workspace_config.storage_account.ip_rules, [])
  custom_containers                = try(local.rg_and_workspace_config.storage_account.custom_containers, [])
  adf_config                       = try(local.rg_and_workspace_config.adf, {})

  # env, region, tags, private_endpoint_setup, azure_services_bypass_for_key_vault,
  # databricks_account_id, azure_arm_tenant_id, azure_arm_client_id
  # are all inherited from root.hcl
}
