variable "databricks_account_id" {
  description = "The Databricks account ID"
  type        = string
}

variable "workspace_id" {
  description = "The Databricks workspace ID to assign to the metastore"
  type        = number
}

variable "azure_workspace_resource_id" {
  description = "The Azure resource ID of the Databricks workspace (for workspace-level provider)"
  type        = string
}

variable "metastore_id" {
  description = "The ID of the Unity Catalog metastore to assign to the workspace"
  type        = string
}

variable "workspace_grants" {
  description = "Workspace grants configuration"
  type        = any
  default     = {}
}

variable "env" {
  description = "Environment (dev, test, prod) - used for naming the storage credential and unity-catalog external location"
  type        = string
}

variable "storage_account_id" {
  description = "Storage account ID for the unity-catalog container"
  type        = string
}

variable "storage_account_name" {
  description = "Storage account name for the unity-catalog external location URL"
  type        = string
}

variable "access_connector_id" {
  description = "Databricks access connector (Azure Managed Identity) ID for the storage credential"
  type        = string
}

variable "azure_arm_client_id" {
  description = "Azure client ID used as the owner of the storage credential and external location"
  type        = string
}
