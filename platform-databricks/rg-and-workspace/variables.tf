#####################################
#    Resource Names from Config     #
#####################################

variable "resource_group_name" {
  description = "Name of the Azure resource group"
  type        = string
}

variable "region" {
  description = "Azure region / resource group location"
  type        = string
}

variable "key_vault_name" {
  description = "Name of the Azure Key Vault"
  type        = string
}

variable "storage_account_name" {
  description = "Name of the Azure Storage Account"
  type        = string
}

variable "databricks_workspace_name" {
  description = "Name of the Databricks workspace"
  type        = string
}

variable "managed_resource_group_name" {
  description = "Name of the Databricks managed resource group"
  type        = string
}

variable "access_connector_name" {
  description = "Name of the Databricks access connector"
  type        = string
}

variable "data_factory_name" {
  description = "Name of the Azure Data Factory"
  type        = string
  default     = ""
}

variable "network_connectivity_config_name" {
  description = "Name of the Databricks network connectivity config"
  type        = string
  default     = ""
}

#####################################
#    Network Config from YAML       #
#####################################

variable "network_config" {
  description = "Network resource names from config YAML"
  type = object({
    # Always created
    core = object({
      virtual_network = object({ name = string })
      public_ip       = object({ name = string })
      nat_gateway     = object({ name = string })
      public_subnet   = object({ name = string })
      private_subnet  = object({ name = string })
      public_nsg      = object({ name = string })
      private_nsg     = object({ name = string })
    })
    # Only when private_endpoint_setup = 0 (NSP approach)
    nsp = optional(object({
      perimeter   = object({ name = string })
      profile     = object({ name = string })
      access_rule = object({ name = string })
      }), {
      perimeter   = { name = "" }
      profile     = { name = "" }
      access_rule = { name = "" }
    })
    # Only when private_endpoint_setup = 1 (PE approach)
    private_endpoints = optional(object({
      subnet              = object({ name = string })
      dns_zone_link_blob  = object({ name = string })
      dns_zone_link_dfs   = object({ name = string })
      dns_zone_link_vault = object({ name = string })
      storage_blob_pe     = object({ name = string })
      storage_blob_psc    = object({ name = string })
      storage_dfs_pe      = object({ name = string })
      storage_dfs_psc     = object({ name = string })
      key_vault_pe        = object({ name = string })
      key_vault_psc       = object({ name = string })
      # ADF managed PEs (only when private_endpoint_setup = 1 AND deploy_adf = true)
      adf_storage_blob_pe = optional(object({ name = string }), { name = "" })
      adf_storage_dfs_pe  = optional(object({ name = string }), { name = "" })
      adf_key_vault_pe    = optional(object({ name = string }), { name = "" })
      }), {
      subnet              = { name = "" }
      dns_zone_link_blob  = { name = "" }
      dns_zone_link_dfs   = { name = "" }
      dns_zone_link_vault = { name = "" }
      storage_blob_pe     = { name = "" }
      storage_blob_psc    = { name = "" }
      storage_dfs_pe      = { name = "" }
      storage_dfs_psc     = { name = "" }
      key_vault_pe        = { name = "" }
      key_vault_psc       = { name = "" }
      adf_storage_blob_pe = { name = "" }
      adf_storage_dfs_pe  = { name = "" }
      adf_key_vault_pe    = { name = "" }
    })
  })
}

#####################################
#    Infrastructure Variables       #
#####################################

variable "databricks_account_id" {
  description = "The databricks account id"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "azure_arm_tenant_id" {
  description = "The ID of the Azure Active Directory tenant used for identity management"
  type        = string
}

variable "azure_arm_client_id" {
  description = "The client ID of the SP used for identity management"
  type        = string
}

variable "private_endpoint_setup" {
  description = "Flag to enable private endpoint setup (1 = private endpoints, 0 = NSP approach)"
  type        = number
  default     = 0
}

variable "cidr_vnet" {
  description = "CIDR range for the virtual network"
  type        = string
}

variable "cidr_public_subnet" {
  description = "CIDR range for the public subnet"
  type        = string
}

variable "cidr_private_subnet" {
  description = "CIDR range for the private subnet"
  type        = string
}

variable "cidr_private_endpoint_subnet" {
  description = "CIDR range for the private endpoint subnet"
  type        = string
  default     = null
}

variable "key_vault_rbac_assignments" {
  description = "Key vault RBAC role assignments for Azure AD groups"
  type = list(object({
    display_name = string
    role         = string
  }))
  default = []
}

variable "key_vault_ip_rules" {
  description = "IP addresses or CIDR ranges to whitelist on the Key Vault firewall"
  type        = list(string)
  default     = []
}

variable "storage_account_rbac_assignments" {
  description = "Storage account RBAC role assignments for Azure AD groups"
  type = list(object({
    display_name = string
    role         = string
  }))
  default = []
}

variable "storage_account_ip_rules" {
  description = "IP addresses or CIDR ranges to whitelist on the Storage Account firewall"
  type        = list(string)
  default     = []
}

variable "custom_containers" {
  description = "Custom blob containers with optional container-level RBAC assignments"
  type = list(object({
    name                  = string
    container_access_type = optional(string, "private")
    rbac_assignments = optional(list(object({
      display_name = string
      role         = string
    })), [])
  }))
  default = []
}

variable "adf_config" {
  description = "Azure Data Factory configuration"
  type        = any
  default     = {}
}

variable "azure_services_bypass_for_key_vault" {
  description = "Allow Azure services on Key Vault (0 = no, 1 = yes)"
  type        = number
  default     = 0
}
