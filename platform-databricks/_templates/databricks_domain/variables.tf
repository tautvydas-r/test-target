#####################################
#    Domain Template Variables      #
#####################################

variable "env" {
  description = "Environment (dev, test, prod)"
  type        = string
}

variable "enabled_resources" {
  description = "List of resource types enabled for this domain"
  type        = list(string)
  default     = []
}

# Databricks workspace connection
variable "databricks_workspace_url" {
  description = "Databricks workspace URL"
  type        = string
}

variable "databricks_metastore_id" {
  description = "Unity Catalog metastore ID"
  type        = string
}

# Azure authentication
variable "azure_arm_client_id" {
  description = "Azure AD client ID"
  type        = string
}

# Storage configuration
variable "storage_account_name" {
  description = "Storage account name for external locations"
  type        = string
}

variable "storage_account_id" {
  description = "Storage account ID for container creation"
  type        = string
}

variable "databricks_storage_credential_name" {
  description = "Workspace-level Databricks storage credential name (created in workspace-config, consumed here for external locations)"
  type        = string
}

# Key Vault
variable "key_vault_id" {
  description = "Key Vault ID for secret scope"
  type        = string
  default     = ""
}

variable "key_vault_uri" {
  description = "Key Vault URI for secret scope"
  type        = string
  default     = ""
}

# Resource configurations from YAML
variable "catalog_config" {
  description = "Catalog configuration"
  type        = any
  default     = []
  nullable    = false
}

variable "external_location_config" {
  description = "External location configuration"
  type        = any
  default     = []
  nullable    = false
}

variable "cluster_config" {
  description = "Cluster configuration"
  type        = any
  default     = []
  nullable    = false
}

variable "pool_config" {
  description = "Instance pool configuration"
  type        = any
  default     = []
  nullable    = false
}

variable "warehouse_config" {
  description = "SQL warehouse configuration"
  type        = any
  default     = []
  nullable    = false
}

variable "secret_scope_config" {
  description = "Secret scope configuration"
  type        = any
  default     = []
  nullable    = false
}

variable "notification_destination_config" {
  description = "Notification destination configuration"
  type        = any
  default     = []
  nullable    = false
}

variable "tags" {
  description = "Platform tags applied to all compute resources. Merged with any resource-level custom_tags, with resource-level values winning on key conflicts."
  type        = map(string)
  default     = {}
}
