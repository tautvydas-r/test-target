# Retrieve secret scope configuration
locals {
  # Convert secret scope list to map keyed by name
  secret_scopes = { for ss in var.secret_scope_config : ss.name => ss if local.secret_scopes_enabled }

  # Flatten ACLs across all secret scopes
  secret_scope_acls = {
    for item in flatten([
      for scope_name, scope_data in local.secret_scopes : [
        for acl in try(scope_data.acls, []) : {
          key        = "${scope_name}-${replace(acl.principal, " ", "-")}"
          scope_name = scope_name
          principal  = acl.principal
          permission = acl.permission
        }
      ]
    ]) : item.key => item
  }
}

########################
#    SECRET SCOPES     #
########################

module "databricks_secret_scope" {
  source = "../../../_modules/databricks/databricks_secret_scope/v1.02"

  for_each = local.secret_scopes

  name        = each.value.name
  resource_id = var.key_vault_id
  vault_uri   = var.key_vault_uri
  depends_on  = [var.key_vault_id]
}

############################
#    SECRET SCOPE ACLS     #
############################

module "databricks_secret_scope_acl" {
  source = "../../../_modules/databricks/databricks_secret_acl/v1.12"

  for_each = local.secret_scope_acls

  scope      = each.value.scope_name
  principal  = each.value.principal
  permission = each.value.permission

  depends_on = [module.databricks_secret_scope]
}
