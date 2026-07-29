# Unity Catalog Metastore Module
# This module is executed in isolation with its own state file.
# Creates the metastore infrastructure once per region.
# Can be shared across multiple workspaces.
#
# NOTE: If using an existing metastore, set DATABRICKS_METASTORE_ID env var
# and skip running this module manually.

include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

# Metastore has its own isolated state - not environment specific
# One metastore per region, shared across environments
remote_state {
  backend = "azurerm"
  config = merge(
    include.root.locals.backend_config,
    { key = "databricks/metastore/${include.root.locals.region}/terraform.tfstate" }
  )
}

# Generate Databricks account provider
# Uses azure-cli auth which automatically handles:
# - Azure CLI for local development
# - Workload Identity / Federated Credentials for CI
generate "databricks_provider" {
  path      = "databricks_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "databricks" {
  host       = "https://accounts.azuredatabricks.net"
  account_id = var.databricks_account_id
  auth_type  = "azure-cli"
}
EOF
}

inputs = {
  # Control whether to create metastore or use existing
  create_metastore      = get_env("DATABRICKS_METASTORE_ID", "") == ""
  existing_metastore_id = get_env("DATABRICKS_METASTORE_ID", "")
  # All other inputs (region, workspace, tags, etc.) inherited from root.hcl
}
