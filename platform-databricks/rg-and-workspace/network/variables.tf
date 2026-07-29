#####################################
#    Network Resource Names         #
#####################################

variable "virtual_network_name" {
  description = "Name of the virtual network"
  type        = string
}

variable "public_ip_name" {
  description = "Name of the public IP"
  type        = string
}

variable "nat_gateway_name" {
  description = "Name of the NAT gateway"
  type        = string
}

variable "public_subnet_name" {
  description = "Name of the public subnet"
  type        = string
}

variable "private_subnet_name" {
  description = "Name of the private subnet"
  type        = string
}

variable "public_nsg_name" {
  description = "Name of the public network security group"
  type        = string
}

variable "private_nsg_name" {
  description = "Name of the private network security group"
  type        = string
}

variable "nsp_name" {
  description = "Name of the network security perimeter"
  type        = string
  default     = ""
}

variable "nsp_profile_name" {
  description = "Name of the network security perimeter profile"
  type        = string
  default     = ""
}

variable "nsp_access_rule_name" {
  description = "Name of the NSP access rule"
  type        = string
  default     = ""
}

variable "private_endpoint_subnet_name" {
  description = "Name of the private endpoint subnet"
  type        = string
  default     = ""
}

variable "dns_zone_link_blob_name" {
  description = "Name of the blob DNS zone virtual network link"
  type        = string
  default     = ""
}

variable "dns_zone_link_dfs_name" {
  description = "Name of the DFS DNS zone virtual network link"
  type        = string
  default     = ""
}

variable "dns_zone_link_vault_name" {
  description = "Name of the vault DNS zone virtual network link"
  type        = string
  default     = ""
}

#####################################
#    Infrastructure Variables       #
#####################################

variable "resource_group_name" {
  description = "Azure resource group name"
  type        = string
}

variable "resource_group_location" {
  description = "Azure resource group location"
  type        = string
}

variable "cidr_vnet" {
  description = "The address space that is used for the virtual network."
  type        = string
}

variable "cidr_public_subnet" {
  description = "The address space that is used for the public subnet."
  type        = string
}

variable "cidr_private_subnet" {
  description = "The address space that is used for the private subnet."
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "private_endpoint_setup" {
  description = "Flag to enable private endpoint setup (1 = private endpoints, 0 = NSP approach)"
  type        = number
  default     = 0
}

variable "cidr_private_endpoint_subnet" {
  description = "CIDR range for the private endpoint subnet"
  type        = string
  default     = null
}

variable "azure_services_bypass_for_key_vault" {
  description = "Allow Azure services on Key Vault (0 = no, 1 = yes)"
  type        = number
  default     = 0
}
