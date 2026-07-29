####################
#     PUBLIC IP    #
####################

module "azurerm_public_ip" {
  source = "../../../_modules/azure/public_ip/v1.02"

  public_ip_name      = var.public_ip_name
  resource_group_name = var.resource_group_name
  location            = var.resource_group_location
  tags                = var.tags
}

######################
#     NAT GATEWAY    #
######################

module "nat_gateway" {
  source = "../../../_modules/azure/nat_gateway/v1.02"

  nat_gateway_name    = var.nat_gateway_name
  resource_group_name = var.resource_group_name
  location            = var.resource_group_location
  tags                = var.tags
}

############################################
#     NAT GATEWAY PUBLIC IP ASSOCIATION    #
############################################

module "nat_gateway_public_ip_association" {
  source = "../../../_modules/azure/nat_gateway_public_ip_association/v1.02"

  nat_gateway_id       = module.nat_gateway.id
  public_ip_address_id = module.azurerm_public_ip.id
}


##########################
#     VIRTUAL NETWORK    #
##########################

module "virtual_network" {
  source = "../../../_modules/azure/virtual_network/v1.02"

  virtual_network_name    = var.virtual_network_name
  resource_group_name     = var.resource_group_name
  resource_group_location = var.resource_group_location
  cidr                    = [var.cidr_vnet]
  tags                    = var.tags
}

########################
#     PUBLIC SUBNET    #
########################

module "public_subnet" {
  source = "../../../_modules/azure/subnet/v1.02"

  subnet_name          = var.public_subnet_name
  resource_group_name  = var.resource_group_name
  virtual_network_name = module.virtual_network.name
  cidr                 = [var.cidr_public_subnet]
  service_endpoints    = ["Microsoft.Storage", "Microsoft.KeyVault"]

  delegations = [
    {
      name = "databricks-delegation"
      service_delegation = {
        name = "Microsoft.Databricks/workspaces"
        actions = [
          "Microsoft.Network/virtualNetworks/subnets/join/action",
          "Microsoft.Network/virtualNetworks/subnets/prepareNetworkPolicies/action",
          "Microsoft.Network/virtualNetworks/subnets/unprepareNetworkPolicies/action",
        ]
      }
    }
  ]
}

################################################
#     PUBLIC SUBNET NAT GATEWAY ASSOCIATION    #
################################################

module "public_subnet_nat_gateway_association" {
  source = "../../../_modules/azure/subnet_nat_gateway_association/v1.02"

  subnet_id      = module.public_subnet.id
  nat_gateway_id = module.nat_gateway.id
}

########################################
#     PUBLIC NETWORK SECURITY GROUP    #
########################################

module "network_security_group_public" {
  source = "../../../_modules/azure/network_security_group/v1.02"

  network_security_group_name = var.public_nsg_name
  resource_group_name         = var.resource_group_name
  resource_group_location     = var.resource_group_location
  tags                        = var.tags
}

##########################################################
#     PUBLIC SUBNET NETWORK SECURITY GROUP ASSOCIATION   #
##########################################################

module "public_subnet_network_security_group_association" {
  source = "../../../_modules/azure/subnet_network_security_group_association/v1.02"

  subnet_id                 = module.public_subnet.id
  network_security_group_id = module.network_security_group_public.id
}

########################
#     PRIVATE SUBNET   #
########################

module "private_subnet" {
  source = "../../../_modules/azure/subnet/v1.02"

  subnet_name          = var.private_subnet_name
  resource_group_name  = var.resource_group_name
  virtual_network_name = module.virtual_network.name
  cidr                 = [var.cidr_private_subnet]
  service_endpoints    = ["Microsoft.Storage", "Microsoft.KeyVault"]

  delegations = [
    {
      name = "databricks-delegation"
      service_delegation = {
        name = "Microsoft.Databricks/workspaces"
        actions = [
          "Microsoft.Network/virtualNetworks/subnets/join/action",
          "Microsoft.Network/virtualNetworks/subnets/prepareNetworkPolicies/action",
          "Microsoft.Network/virtualNetworks/subnets/unprepareNetworkPolicies/action",
        ]
      }
    }
  ]
}

#################################################
#     PRIVATE SUBNET NAT GATEWAY ASSOCIATION    #
#################################################

module "private_subnet_nat_gateway_association" {
  source = "../../../_modules/azure/subnet_nat_gateway_association/v1.02"

  subnet_id      = module.private_subnet.id
  nat_gateway_id = module.nat_gateway.id
}

#########################################
#     PRIVATE NETWORK SECURITY GROUP    #
#########################################

module "network_security_group_private" {
  source = "../../../_modules/azure/network_security_group/v1.02"

  network_security_group_name = var.private_nsg_name
  resource_group_name         = var.resource_group_name
  resource_group_location     = var.resource_group_location
  tags                        = var.tags
}

###########################################################
#     PRIVATE SUBNET NETWORK SECURITY GROUP ASSOCIATION   #
###########################################################

module "private_subnet_network_security_group_association" {
  source = "../../../_modules/azure/subnet_network_security_group_association/v1.02"

  subnet_id                 = module.private_subnet.id
  network_security_group_id = module.network_security_group_private.id
}

##############################################################
#     NETWORK SECURITY PERIMETER (when PE setup is off)      #
##############################################################

module "network_security_perimeter_resource" {
  count  = var.private_endpoint_setup == 0 ? 1 : 0
  source = "../../../_modules/azure/network_security_perimeter/v1.04"

  network_security_perimeter_name = var.nsp_name
  resource_group_location         = var.resource_group_location
  resource_group_name             = var.resource_group_name
  tags                            = var.tags
}

module "network_security_perimeter_profile" {
  count  = var.private_endpoint_setup == 0 ? 1 : 0
  source = "../../../_modules/azure/network_security_perimeter_profile/v1.04"

  network_security_perimeter_profile_name = var.nsp_profile_name
  network_security_perimeter_id           = module.network_security_perimeter_resource[0].id
}

module "network_security_perimeter_access_rule" {
  count  = var.private_endpoint_setup == 0 ? 1 : 0
  source = "../../../_modules/azure/network_security_perimeter_access_rule/v1.04"

  network_security_perimeter_access_rule_name = var.nsp_access_rule_name
  network_security_perimeter_profile_id       = module.network_security_perimeter_profile[0].id
  direction                                   = "Inbound"
  service_tags                                = ["AzureDatabricksServerless"]
}

#################################################################
#     PRIVATE ENDPOINT SUBNET (when PE setup is on)             #
#################################################################

module "private_endpoint_subnet" {
  count  = var.private_endpoint_setup
  source = "../../../_modules/azure/subnet/v1.02"

  subnet_name          = var.private_endpoint_subnet_name
  resource_group_name  = var.resource_group_name
  virtual_network_name = module.virtual_network.name
  cidr                 = [var.cidr_private_endpoint_subnet]
}

#################################################################
#     PRIVATE DNS ZONES (when PE setup is on)                   #
#################################################################

module "private_dns_zone_blob" {
  count  = var.private_endpoint_setup
  source = "../../../_modules/azure/private_dns_zone/v1.07"

  private_dns_zone_name = "privatelink.blob.core.windows.net"
  resource_group_name   = var.resource_group_name
  tags                  = var.tags
}

module "private_dns_zone_dfs" {
  count  = var.private_endpoint_setup
  source = "../../../_modules/azure/private_dns_zone/v1.07"

  private_dns_zone_name = "privatelink.dfs.core.windows.net"
  resource_group_name   = var.resource_group_name
  tags                  = var.tags
}

module "private_dns_zone_vault" {
  count  = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? 1 : 0
  source = "../../../_modules/azure/private_dns_zone/v1.07"

  private_dns_zone_name = "privatelink.vaultcore.azure.net"
  resource_group_name   = var.resource_group_name
  tags                  = var.tags
}

#################################################################
#     PRIVATE DNS ZONE VNET LINKS (when PE setup is on)         #
#################################################################

module "dns_zone_link_blob" {
  count  = var.private_endpoint_setup
  source = "../../../_modules/azure/private_dns_zone_virtual_network_link/v1.07"

  private_dns_zone_virtual_network_link_name = var.dns_zone_link_blob_name
  resource_group_name                        = var.resource_group_name
  private_dns_zone_name                      = module.private_dns_zone_blob[0].name
  virtual_network_id                         = module.virtual_network.id
  tags                                       = var.tags
}

module "dns_zone_link_dfs" {
  count  = var.private_endpoint_setup
  source = "../../../_modules/azure/private_dns_zone_virtual_network_link/v1.07"

  private_dns_zone_virtual_network_link_name = var.dns_zone_link_dfs_name
  resource_group_name                        = var.resource_group_name
  private_dns_zone_name                      = module.private_dns_zone_dfs[0].name
  virtual_network_id                         = module.virtual_network.id
  tags                                       = var.tags
}

module "dns_zone_link_vault" {
  count  = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? 1 : 0
  source = "../../../_modules/azure/private_dns_zone_virtual_network_link/v1.07"

  private_dns_zone_virtual_network_link_name = var.dns_zone_link_vault_name
  resource_group_name                        = var.resource_group_name
  private_dns_zone_name                      = module.private_dns_zone_vault[0].name
  virtual_network_id                         = module.virtual_network.id
  tags                                       = var.tags
}
