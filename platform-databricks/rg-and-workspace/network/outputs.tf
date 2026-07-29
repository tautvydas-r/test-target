output "virtual_network_id" {
  value = module.virtual_network.id
}

output "public_subnet_id" {
  value = module.public_subnet.id
}

output "public_subnet_name" {
  value = module.public_subnet.name
}

output "private_subnet_id" {
  value = module.private_subnet.id
}

output "private_subnet_name" {
  value = module.private_subnet.name
}

output "public_subnet_network_security_group_association_id" {
  value = module.public_subnet_network_security_group_association.id
}

output "private_subnet_network_security_group_association_id" {
  value = module.private_subnet_network_security_group_association.id
}

output "network_security_perimeter_profile_id" {
  value = var.private_endpoint_setup == 0 ? module.network_security_perimeter_profile[0].id : null
}

output "private_endpoint_subnet_id" {
  value = var.private_endpoint_setup == 1 ? module.private_endpoint_subnet[0].id : null
}

output "dns_zone_blob_id" {
  value = var.private_endpoint_setup == 1 ? module.private_dns_zone_blob[0].id : null
}

output "dns_zone_dfs_id" {
  value = var.private_endpoint_setup == 1 ? module.private_dns_zone_dfs[0].id : null
}

output "dns_zone_vault_id" {
  value = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? module.private_dns_zone_vault[0].id : null
}

output "dns_zone_blob_name" {
  value = var.private_endpoint_setup == 1 ? module.private_dns_zone_blob[0].name : null
}

output "dns_zone_dfs_name" {
  value = var.private_endpoint_setup == 1 ? module.private_dns_zone_dfs[0].name : null
}

output "dns_zone_vault_name" {
  value = var.private_endpoint_setup == 1 && var.azure_services_bypass_for_key_vault == 0 ? module.private_dns_zone_vault[0].name : null
}
