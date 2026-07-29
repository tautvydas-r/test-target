output "metastore_id" {
  description = "The metastore ID assigned to the workspace"
  value       = var.metastore_id
}

output "storage_credential_name" {
  description = "Workspace-level Databricks storage credential name (consumed by domain external locations)"
  value       = module.databricks_storage_credential.id
}

output "unity_catalog_container_name" {
  description = "Azure storage container backing the unity-catalog UC external location"
  value       = azurerm_storage_container.unity_catalog_container.name
}

output "unity_catalog_external_location_name" {
  description = "Databricks external location at the unity-catalog container root"
  value       = "${var.env}-unity-catalog-el"
}
