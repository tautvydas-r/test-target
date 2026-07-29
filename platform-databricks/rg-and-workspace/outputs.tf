output "azure_workspace_resource_id" {
  value = module.azurerm_databricks_workspace.id
}

output "azure_workspace_id" {
  value = module.azurerm_databricks_workspace.workspace_id
}

output "workspace_url" {
  value = module.azurerm_databricks_workspace.workspace_url
}

output "azure_workspace_name" {
  value = module.azurerm_databricks_workspace.name
}

output "resource_group_name" {
  value = module.data_platform_resource_group.resource_group_name
}

output "resource_group_location" {
  value = module.data_platform_resource_group.resource_group_location
}

output "key_vault_id" {
  value = module.key_vault_platform_and_access_policies.key_vault_id
}

output "key_vault_uri" {
  value = module.key_vault_platform_and_access_policies.key_vault_uri
}

output "key_vault_name" {
  value = module.key_vault_platform_and_access_policies.key_vault_name
}

output "databricks_access_connector_id" {
  value = module.azurerm_databricks_access_connector_unity.id
}

output "databricks_storage_account_name" {
  value = module.data_platform_storage_account.name
}

output "databricks_storage_account_id" {
  value = module.data_platform_storage_account.id
}

output "data_factory_principal_id" {
  value = try(module.azure_data_factory.principal_id, null)
}

output "data_factory_name" {
  value = try(module.azure_data_factory.name, null)
}

