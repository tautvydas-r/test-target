# Retrieve notification destination configuration
locals {
  # Convert notification destination list to map keyed by name
  notification_destinations = { for nd in var.notification_destination_config : nd.name => nd if local.notification_destinations_enabled }
}

#####################################
#     NOTIFICATION DESTINATIONS     #
#####################################

module "databricks_notification_destination" {
  source = "../../../_modules/databricks/databricks_notification_destination/v1.02"

  for_each = local.notification_destinations

  display_name     = each.value.name
  destination_kind = each.value.destination_kind
  teams_url        = try(each.value.teams_url, null)
}
