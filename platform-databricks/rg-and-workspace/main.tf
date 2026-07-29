# Uses azure-cli auth which works with:
# - Azure CLI for local development (az login)
# - Federated Credentials in CI (az login --federated-token)
provider "databricks" {
  alias      = "azure_account"
  host       = "https://accounts.azuredatabricks.net"
  account_id = var.databricks_account_id
  auth_type  = "azure-cli"
}

data "azurerm_client_config" "current" {}

locals {
  # Transform key vault RBAC assignments from input variable
  key_vault_rbac_assignments = {
    for idx, assignment in var.key_vault_rbac_assignments :
    "rbac_${idx}" => assignment
  }

  # Transform storage account RBAC assignments from input variable
  storage_account_rbac_assignments = {
    for idx, assignment in var.storage_account_rbac_assignments :
    "rbac_${idx}" => assignment
  }

  # ADF configuration from input variable
  create_adf_flag = try(var.adf_config.deploy_adf, false)

  # Build ADF VSTS configuration from input variable
  adf_vsts_config = try(var.adf_config.adf_vsts_configuration, null)
  adf_vsts_configuration = local.adf_vsts_config != null ? {
    azure_devops_org_name        = local.adf_vsts_config.azure_devops_org_name
    collaboration_branch_name    = local.adf_vsts_config.collaboration_branch_name
    azure_devops_project_name    = local.adf_vsts_config.azure_devops_project_name
    azure_devops_repository_name = local.adf_vsts_config.azure_devops_repository_name
    root_folder                  = local.adf_vsts_config.root_folder
    tenant_id                    = var.azure_arm_tenant_id
    publishing_enabled           = try(local.adf_vsts_config.publishing_enabled, false)
  } : null
}

#############
#     RG    #
#############

module "data_platform_resource_group" {
  source = "../../_modules/azure/resource_group/v1.02"

  resource_group_name     = var.resource_group_name
  resource_group_location = var.region
  tags                    = var.tags
}

############################
#     NETWORK RESOURCES    #
############################

module "network" {
  source = "./network"

  # Core network names from config
  virtual_network_name = var.network_config.core.virtual_network.name
  public_ip_name       = var.network_config.core.public_ip.name
  nat_gateway_name     = var.network_config.core.nat_gateway.name
  public_subnet_name   = var.network_config.core.public_subnet.name
  private_subnet_name  = var.network_config.core.private_subnet.name
  public_nsg_name      = var.network_config.core.public_nsg.name
  private_nsg_name     = var.network_config.core.private_nsg.name

  # NSP names from config (used when PE setup is off)
  nsp_name             = var.network_config.nsp.perimeter.name
  nsp_profile_name     = var.network_config.nsp.profile.name
  nsp_access_rule_name = var.network_config.nsp.access_rule.name

  # PE names from config (used when PE setup is on)
  private_endpoint_subnet_name = var.network_config.private_endpoints.subnet.name
  dns_zone_link_blob_name      = var.network_config.private_endpoints.dns_zone_link_blob.name
  dns_zone_link_dfs_name       = var.network_config.private_endpoints.dns_zone_link_dfs.name
  dns_zone_link_vault_name     = var.network_config.private_endpoints.dns_zone_link_vault.name

  # Infrastructure
  resource_group_name                 = module.data_platform_resource_group.resource_group_name
  resource_group_location             = module.data_platform_resource_group.resource_group_location
  cidr_vnet                           = var.cidr_vnet
  cidr_private_subnet                 = var.cidr_private_subnet
  cidr_public_subnet                  = var.cidr_public_subnet
  cidr_private_endpoint_subnet        = var.cidr_private_endpoint_subnet
  private_endpoint_setup              = var.private_endpoint_setup
  azure_services_bypass_for_key_vault = var.azure_services_bypass_for_key_vault
  tags                                = var.tags
}

#############
# WORKSPACE #
#############

module "azurerm_databricks_workspace" {
  source = "../../_modules/azure/databricks_workspace/v1.02"

  workspace_name              = var.databricks_workspace_name
  resource_group_name         = module.data_platform_resource_group.resource_group_name
  resource_group_location     = module.data_platform_resource_group.resource_group_location
  managed_resource_group_name = var.managed_resource_group_name
  sku                         = "premium"
  tags                        = var.tags

  custom_parameters = {
    no_public_ip                                         = true
    virtual_network_id                                   = module.network.virtual_network_id
    public_subnet_name                                   = module.network.public_subnet_name
    private_subnet_name                                  = module.network.private_subnet_name
    public_subnet_network_security_group_association_id  = module.network.public_subnet_network_security_group_association_id
    private_subnet_network_security_group_association_id = module.network.private_subnet_network_security_group_association_id
  }
}

##########################################
# DATABRICKS NETWORK CONNECTIVITY CONFIG #
##########################################

module "databricks_network_connectivity_config" {
  count  = var.private_endpoint_setup
  source = "../../_modules/databricks/databricks_mws_network_connectivity_config/v1.02"

  name   = var.network_connectivity_config_name
  region = var.region
  depends_on = [
    module.azurerm_databricks_workspace
  ]
  providers = {
    databricks = databricks.azure_account
  }
}

module "databricks_mws_ncc_binding" {
  count  = var.private_endpoint_setup
  source = "../../_modules/databricks/databricks_mws_ncc_binding/v1.02"

  network_connectivity_config_id = module.databricks_network_connectivity_config[0].network_connectivity_config_id
  databricks_workspace_id        = module.azurerm_databricks_workspace.workspace_id
  depends_on = [
    module.azurerm_databricks_workspace,
    module.databricks_network_connectivity_config
  ]
  providers = {
    databricks = databricks.azure_account
  }
}

###################################################
# NCC PRIVATE ENDPOINT RULES (when PE setup is on) #
###################################################

module "ncc_pe_rule_storage_blob" {
  count  = var.private_endpoint_setup
  source = "../../_modules/databricks/databricks_mws_ncc_private_endpoint_rule/v1.07"

  network_connectivity_config_id = module.databricks_network_connectivity_config[0].network_connectivity_config_id
  resource_id                    = module.data_platform_storage_account.id
  group_id                       = "blob"
  depends_on = [
    module.databricks_mws_ncc_binding
  ]
  providers = {
    databricks = databricks.azure_account
  }
}

module "ncc_pe_rule_storage_dfs" {
  count  = var.private_endpoint_setup
  source = "../../_modules/databricks/databricks_mws_ncc_private_endpoint_rule/v1.07"

  network_connectivity_config_id = module.databricks_network_connectivity_config[0].network_connectivity_config_id
  resource_id                    = module.data_platform_storage_account.id
  group_id                       = "dfs"
  depends_on = [
    module.databricks_mws_ncc_binding
  ]
  providers = {
    databricks = databricks.azure_account
  }
}

module "ncc_pe_rule_key_vault" {
  count  = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? 1 : 0
  source = "../../_modules/databricks/databricks_mws_ncc_private_endpoint_rule/v1.07"

  network_connectivity_config_id = module.databricks_network_connectivity_config[0].network_connectivity_config_id
  resource_id                    = module.key_vault_platform_and_access_policies.key_vault_id
  group_id                       = "vault"
  depends_on = [
    module.databricks_mws_ncc_binding
  ]
  providers = {
    databricks = databricks.azure_account
  }
}

###########################################################
# APPROVE NCC PE RULES ON RESOURCE SIDE (when PE setup on) #
###########################################################

data "azapi_resource" "storage_pe_connections" {
  count                  = var.private_endpoint_setup
  type                   = "Microsoft.Storage/storageAccounts@2023-01-01"
  resource_id            = module.data_platform_storage_account.id
  response_export_values = ["properties.privateEndpointConnections"]
  depends_on = [
    module.ncc_pe_rule_storage_blob,
    module.ncc_pe_rule_storage_dfs
  ]
}

module "approve_ncc_storage_blob_pe" {
  count  = var.private_endpoint_setup
  source = "../../_modules/azapi/private_endpoint_connection_approval/v1.02"

  parent_resource_id           = module.data_platform_storage_account.id
  private_endpoint_connections = try(data.azapi_resource.storage_pe_connections[0].output.properties.privateEndpointConnections, [])
  private_endpoint_name_suffix = module.ncc_pe_rule_storage_blob[0].endpoint_name
  connection_resource_type     = "Microsoft.Storage/storageAccounts/privateEndpointConnections@2023-01-01"
  approval_description         = "Approved NCC storage blob PE via Terraform"
}

module "approve_ncc_storage_dfs_pe" {
  count  = var.private_endpoint_setup
  source = "../../_modules/azapi/private_endpoint_connection_approval/v1.02"

  parent_resource_id           = module.data_platform_storage_account.id
  private_endpoint_connections = try(data.azapi_resource.storage_pe_connections[0].output.properties.privateEndpointConnections, [])
  private_endpoint_name_suffix = module.ncc_pe_rule_storage_dfs[0].endpoint_name
  connection_resource_type     = "Microsoft.Storage/storageAccounts/privateEndpointConnections@2023-01-01"
  approval_description         = "Approved NCC storage dfs PE via Terraform"
}

data "azapi_resource" "key_vault_pe_connections" {
  count                  = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? 1 : 0
  type                   = "Microsoft.KeyVault/vaults@2022-07-01"
  resource_id            = module.key_vault_platform_and_access_policies.key_vault_id
  response_export_values = ["properties.privateEndpointConnections"]
  depends_on = [
    module.ncc_pe_rule_key_vault
  ]
}

module "approve_ncc_key_vault_pe" {
  count  = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? 1 : 0
  source = "../../_modules/azapi/private_endpoint_connection_approval/v1.02"

  parent_resource_id           = module.key_vault_platform_and_access_policies.key_vault_id
  private_endpoint_connections = try(data.azapi_resource.key_vault_pe_connections[0].output.properties.privateEndpointConnections, [])
  private_endpoint_name_suffix = module.ncc_pe_rule_key_vault[0].endpoint_name
  connection_resource_type     = "Microsoft.KeyVault/vaults/privateEndpointConnections@2022-07-01"
  approval_description         = "Approved NCC key vault PE via Terraform"
}

##########################
#     STORAGE ACCOUNT    #
##########################

module "data_platform_storage_account" {
  source = "../../_modules/azure/storage_account/v1.14"

  storage_account_name                    = var.storage_account_name
  storage_account_resource_group_name     = module.data_platform_resource_group.resource_group_name
  storage_account_resource_group_location = module.data_platform_resource_group.resource_group_location

  allow_nested_items_to_be_public = true
  tags                            = var.tags
}

module "storage_account_network_rules" {
  source = "../../_modules/azure/storage_account_network_rules/v1.02"

  storage_account_id         = module.data_platform_storage_account.id
  default_action             = "Deny"
  ip_rules                   = var.storage_account_ip_rules
  virtual_network_subnet_ids = var.private_endpoint_setup == 0 ? [module.network.public_subnet_id, module.network.private_subnet_id] : []
  bypass                     = var.private_endpoint_setup == 0 ? ["AzureServices"] : []
  lifecycle_ip_rule_enabled  = true

  private_link_accesses = [
    {
      tenant_id   = var.azure_arm_tenant_id
      resource_id = "/subscriptions/*/resourceGroups/*/providers/Microsoft.Databricks/accessConnectors/*"
    }
  ]
}

# NSP association for storage (when PE setup is off)
module "storage_account_nsp_association" {
  count  = var.private_endpoint_setup == 0 ? 1 : 0
  source = "../../_modules/azure/network_security_perimeter_association/v1.04"

  network_security_perimeter_association_name = "${var.storage_account_name}-nsp-association"
  network_security_perimeter_profile_id       = module.network.network_security_perimeter_profile_id
  resource_id                                 = module.data_platform_storage_account.id
  access_mode                                 = "Learning"
}

# Private endpoint for storage blob (when PE setup is on)
module "storage_blob_private_endpoint" {
  count  = var.private_endpoint_setup
  source = "../../_modules/azure/private_endpoint/v1.02"

  private_endpoint_name = var.network_config.private_endpoints.storage_blob_pe.name
  location              = module.data_platform_resource_group.resource_group_location
  resource_group_name   = module.data_platform_resource_group.resource_group_name
  subnet_id             = module.network.private_endpoint_subnet_id
  tags                  = var.tags

  private_service_connection = {
    name                           = var.network_config.private_endpoints.storage_blob_psc.name
    private_connection_resource_id = module.data_platform_storage_account.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }

  private_dns_zone_group = {
    name                 = "default"
    private_dns_zone_ids = [module.network.dns_zone_blob_id]
  }
}

# Private endpoint for storage dfs (when PE setup is on)
module "storage_dfs_private_endpoint" {
  count  = var.private_endpoint_setup
  source = "../../_modules/azure/private_endpoint/v1.02"

  private_endpoint_name = var.network_config.private_endpoints.storage_dfs_pe.name
  location              = module.data_platform_resource_group.resource_group_location
  resource_group_name   = module.data_platform_resource_group.resource_group_name
  subnet_id             = module.network.private_endpoint_subnet_id
  tags                  = var.tags

  private_service_connection = {
    name                           = var.network_config.private_endpoints.storage_dfs_psc.name
    private_connection_resource_id = module.data_platform_storage_account.id
    subresource_names              = ["dfs"]
    is_manual_connection           = false
  }

  private_dns_zone_group = {
    name                 = "default"
    private_dns_zone_ids = [module.network.dns_zone_dfs_id]
  }
}

############################
#    CUSTOM CONTAINERS     #
############################

locals {
  # Map of container name -> container config
  custom_containers_map = {
    for c in var.custom_containers : c.name => c
  }

  # Flatten container RBAC assignments into a map keyed by "container_name/index"
  container_rbac_assignments = {
    for item in flatten([
      for c in var.custom_containers : [
        for idx, assignment in c.rbac_assignments : {
          key          = "${c.name}/${idx}"
          container    = c.name
          display_name = assignment.display_name
          role         = assignment.role
        }
      ]
    ]) : item.key => item
  }
}

module "custom_container" {
  source   = "../../_modules/azure/storage_container/v1.14"
  for_each = local.custom_containers_map

  container_name        = each.key
  storage_account_id    = module.data_platform_storage_account.id
  container_access_type = each.value.container_access_type
}

data "azuread_group" "container_rbac_groups" {
  for_each = local.container_rbac_assignments

  display_name     = each.value.display_name
  security_enabled = true
}

module "container_role_assignment" {
  source   = "../../_modules/azure/role_assignment/v1.02"
  for_each = local.container_rbac_assignments

  role_assignment_scope = "${module.data_platform_storage_account.id}/blobServices/default/containers/${each.value.container}"
  role_definition_name  = each.value.role
  role_principal_id     = data.azuread_group.container_rbac_groups[each.key].object_id
}

############################
#    STORAGE ACCOUNT RBAC  #
############################

# Dynamic Azure AD group data sources for storage account RBAC
data "azuread_group" "storage_account_groups" {
  for_each = local.storage_account_rbac_assignments

  display_name     = each.value.display_name
  security_enabled = true
}

# Dynamic Storage Account RBAC role assignments for groups
module "group_storage_account_role_assignment" {
  source   = "../../_modules/azure/role_assignment/v1.02"
  for_each = local.storage_account_rbac_assignments

  role_assignment_scope = module.data_platform_storage_account.id
  role_definition_name  = each.value.role
  role_principal_id     = data.azuread_group.storage_account_groups[each.key].object_id
}

########################################
# DATABRICKS ACCESS CONNECTOR AND ROLE #
########################################

module "azurerm_databricks_access_connector_unity" {
  source = "../../_modules/azure/databricks_access_connector/v1.02"

  identity_name           = var.access_connector_name
  resource_group_name     = module.data_platform_resource_group.resource_group_name
  resource_group_location = module.data_platform_resource_group.resource_group_location
  tags                    = var.tags
}

// Assign the Storage Blob Data Contributor role to managed identity to allow unity catalog to access the storage
module "catalog_mi_data_contributor" {
  source = "../../_modules/azure/role_assignment/v1.02"

  role_assignment_scope = module.data_platform_storage_account.id
  role_definition_name  = "Storage Blob Data Contributor"
  role_principal_id     = module.azurerm_databricks_access_connector_unity.principal_id
}


#############
# KEY VAULT #
#############

module "key_vault_platform_and_access_policies" {
  source = "../../_modules/azure/key_vault_and_access_policies/azurerm/v1.07"

  key_vault_name                = var.key_vault_name
  key_vault_location            = module.data_platform_resource_group.resource_group_location
  resource_group_name           = module.data_platform_resource_group.resource_group_name
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  tags                          = var.tags
  enabled_for_disk_encryption   = var.azure_services_bypass_for_key_vault == 1 ? true : false
  public_network_access_enabled = true
  lifecycle_ip_rule_enabled     = true
  rbac_authorization_enabled    = true
  access_policy_objects         = []

  network_acls = {
    default_action             = "Deny"
    bypass                     = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? "None" : "AzureServices"
    ip_rules                   = var.key_vault_ip_rules
    virtual_network_subnet_ids = [] # If specific subnet IDs need to be whitelisted, this should be moved to yml config same as IP rules
  }
}

# Dynamic Azure AD group data sources for RBAC
data "azuread_group" "key_vault_groups" {
  for_each = local.key_vault_rbac_assignments

  display_name     = each.value.display_name
  security_enabled = true
}

# Dynamic Key Vault RBAC role assignments for groups
module "group_key_vault_role_assignment" {
  source   = "../../_modules/azure/role_assignment/v1.02"
  for_each = local.key_vault_rbac_assignments

  role_assignment_scope = module.key_vault_platform_and_access_policies.key_vault_id
  role_definition_name  = each.value.role
  role_principal_id     = data.azuread_group.key_vault_groups[each.key].object_id
}

// Key Vault Administrator role for Service Principal
module "sp_key_vault_role_assignment" {
  source = "../../_modules/azure/role_assignment/v1.02"

  role_assignment_scope = module.key_vault_platform_and_access_policies.key_vault_id
  role_definition_name  = "Key Vault Administrator"
  role_principal_id     = data.azurerm_client_config.current.object_id
}

// Key Vault Secrets User role for AzureDatabricks app
data "azuread_service_principal" "databricks" {
  client_id = "2ff814a6-3304-4ab8-85cb-cd0e6f879c1d" # AzureDatabricks App ID (static value)
}

module "databricks_app_role_assignment" {
  source = "../../_modules/azure/role_assignment/v1.02"

  role_assignment_scope = module.key_vault_platform_and_access_policies.key_vault_id
  role_definition_name  = "Key Vault Secrets User"
  role_principal_id     = data.azuread_service_principal.databricks.object_id
}

# NSP association for key vault (when PE setup is off)
module "key_vault_nsp_association" {
  count  = var.private_endpoint_setup == 0 ? 1 : 0
  source = "../../_modules/azure/network_security_perimeter_association/v1.04"

  network_security_perimeter_association_name = "${var.key_vault_name}-nsp-association"
  network_security_perimeter_profile_id       = module.network.network_security_perimeter_profile_id
  resource_id                                 = module.key_vault_platform_and_access_policies.key_vault_id
  access_mode                                 = "Learning"
}

# Private endpoint for key vault (when PE setup is on)
module "key_vault_private_endpoint" {
  count  = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? 1 : 0
  source = "../../_modules/azure/private_endpoint/v1.02"

  private_endpoint_name = var.network_config.private_endpoints.key_vault_pe.name
  location              = module.data_platform_resource_group.resource_group_location
  resource_group_name   = module.data_platform_resource_group.resource_group_name
  subnet_id             = module.network.private_endpoint_subnet_id
  tags                  = var.tags

  private_service_connection = {
    name                           = var.network_config.private_endpoints.key_vault_psc.name
    private_connection_resource_id = module.key_vault_platform_and_access_policies.key_vault_id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group = {
    name                 = "default"
    private_dns_zone_ids = [module.network.dns_zone_vault_id]
  }
}


################
# DATA FACTORY #
################

// Create ADF
module "azure_data_factory" {
  source = "../../_modules/azure/data_factory/v1.02"
  count  = local.create_adf_flag ? 1 : 0

  data_factory_name               = var.data_factory_name
  resource_group_name             = module.data_platform_resource_group.resource_group_name
  resource_group_location         = module.data_platform_resource_group.resource_group_location
  managed_virtual_network_enabled = var.private_endpoint_setup == 1 # NB Once Managed Virtual Network has been Enabled it's not possible to disable it
  tags                            = var.tags

  vsts_configuration = local.adf_vsts_configuration != null ? [local.adf_vsts_configuration] : []
}

// Assign the Contributor role to managed identity to allow ADF to access the storage
module "data_factory_mi_storage_contributor" {
  source = "../../_modules/azure/role_assignment/v1.02"
  count  = local.create_adf_flag ? 1 : 0

  role_assignment_scope = module.data_platform_storage_account.id
  role_definition_name  = "Storage Blob Data Contributor"
  role_principal_id     = module.azure_data_factory[0].principal_id
}

// Add for ADF Managed Identity Key Vault Secrets User role
module "data_factory_key_vault_role_assignment" {
  source = "../../_modules/azure/role_assignment/v1.02"
  count  = local.create_adf_flag ? 1 : 0

  role_assignment_scope = module.key_vault_platform_and_access_policies.key_vault_id
  role_definition_name  = "Key Vault Secrets User"
  role_principal_id     = module.azure_data_factory[0].principal_id
}

##################################################################
# ADF MANAGED VNET INTEGRATION RUNTIME (when ADF + PE setup on) #
##################################################################

module "adf_integration_runtime_managed_vnet" {
  count  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  source = "../../_modules/azure/data_factory_integration_runtime_azure/v1.07"

  name                    = "ManagedVNetIntegrationRuntime"
  data_factory_id         = module.azure_data_factory[0].id
  location                = module.data_platform_resource_group.resource_group_location
  virtual_network_enabled = true
}

##################################################################
# ADF MANAGED PRIVATE ENDPOINTS (when ADF + PE setup on)         #
##################################################################

module "adf_managed_pe_storage_blob" {
  count  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  source = "../../_modules/azure/data_factory_managed_private_endpoint/v1.07"

  name               = var.network_config.private_endpoints.adf_storage_blob_pe.name
  data_factory_id    = module.azure_data_factory[0].id
  target_resource_id = module.data_platform_storage_account.id
  subresource_name   = "blob"
}

module "adf_managed_pe_storage_dfs" {
  count  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  source = "../../_modules/azure/data_factory_managed_private_endpoint/v1.07"

  name               = var.network_config.private_endpoints.adf_storage_dfs_pe.name
  data_factory_id    = module.azure_data_factory[0].id
  target_resource_id = module.data_platform_storage_account.id
  subresource_name   = "dfs"
}

module "adf_managed_pe_key_vault" {
  count  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  source = "../../_modules/azure/data_factory_managed_private_endpoint/v1.07"

  name               = var.network_config.private_endpoints.adf_key_vault_pe.name
  data_factory_id    = module.azure_data_factory[0].id
  target_resource_id = module.key_vault_platform_and_access_policies.key_vault_id
  subresource_name   = "vault"
}

##################################################################
# APPROVE ADF MANAGED PE ON RESOURCE SIDE (when ADF + PE on)     #
##################################################################

data "azapi_resource" "storage_pe_connections_for_adf" {
  count                  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  type                   = "Microsoft.Storage/storageAccounts@2023-01-01"
  resource_id            = module.data_platform_storage_account.id
  response_export_values = ["properties.privateEndpointConnections"]
  depends_on = [
    module.adf_managed_pe_storage_blob,
    module.adf_managed_pe_storage_dfs
  ]
}

module "approve_adf_storage_blob_pe" {
  count  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  source = "../../_modules/azapi/private_endpoint_connection_approval/v1.02"

  parent_resource_id           = module.data_platform_storage_account.id
  private_endpoint_connections = try(data.azapi_resource.storage_pe_connections_for_adf[0].output.properties.privateEndpointConnections, [])
  private_endpoint_name_suffix = module.adf_managed_pe_storage_blob[0].name
  connection_resource_type     = "Microsoft.Storage/storageAccounts/privateEndpointConnections@2023-01-01"
  approval_description         = "Approved ADF storage blob managed PE via Terraform"
}

module "approve_adf_storage_dfs_pe" {
  count  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  source = "../../_modules/azapi/private_endpoint_connection_approval/v1.02"

  parent_resource_id           = module.data_platform_storage_account.id
  private_endpoint_connections = try(data.azapi_resource.storage_pe_connections_for_adf[0].output.properties.privateEndpointConnections, [])
  private_endpoint_name_suffix = module.adf_managed_pe_storage_dfs[0].name
  connection_resource_type     = "Microsoft.Storage/storageAccounts/privateEndpointConnections@2023-01-01"
  approval_description         = "Approved ADF storage dfs managed PE via Terraform"
}

data "azapi_resource" "key_vault_pe_connections_for_adf" {
  count                  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  type                   = "Microsoft.KeyVault/vaults@2022-07-01"
  resource_id            = module.key_vault_platform_and_access_policies.key_vault_id
  response_export_values = ["properties.privateEndpointConnections"]
  depends_on = [
    module.adf_managed_pe_key_vault
  ]
}

module "approve_adf_key_vault_pe" {
  count  = local.create_adf_flag && var.private_endpoint_setup == 1 ? 1 : 0
  source = "../../_modules/azapi/private_endpoint_connection_approval/v1.02"

  parent_resource_id           = module.key_vault_platform_and_access_policies.key_vault_id
  private_endpoint_connections = try(data.azapi_resource.key_vault_pe_connections_for_adf[0].output.properties.privateEndpointConnections, [])
  private_endpoint_name_suffix = module.adf_managed_pe_key_vault[0].name
  connection_resource_type     = "Microsoft.KeyVault/vaults/privateEndpointConnections@2022-07-01"
  approval_description         = "Approved ADF key vault managed PE via Terraform"
}
