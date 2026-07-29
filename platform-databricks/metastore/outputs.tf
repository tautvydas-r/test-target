output "metastore_id" {
  description = "The ID of the metastore (created or existing)"
  value       = var.create_metastore ? module.databricks_metastore[0].id : var.existing_metastore_id
}

output "access_connector_id" {
  description = "The ID of the metastore access connector"
  value       = var.create_metastore ? module.azurerm_databricks_access_connector_metastore[0].id : null
}
