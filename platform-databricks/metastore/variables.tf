variable "create_metastore" {
  description = "Whether to create the metastore. Set to false when using an existing metastore."
  type        = bool
  default     = true
}

variable "existing_metastore_id" {
  description = "ID of existing metastore (used when create_metastore = false)"
  type        = string
  default     = ""
}

variable "region" {
  description = "The Azure Region for the metastore"
  type        = string
}

variable "databricks_account_id" {
  description = "Databricks account ID"
  type        = string
}

variable "azure_arm_tenant_id" {
  description = "Azure AD tenant ID"
  type        = string
}

variable "azure_arm_client_id" {
  description = "Azure AD client ID"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

