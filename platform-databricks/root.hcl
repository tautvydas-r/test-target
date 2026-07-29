# Shared configuration for all platform modules
# Each module defines its own remote_state with module-specific state key
# using the shared backend.hcl configuration

locals {
  env    = get_env("TARGET_ENVIRONMENT", "dev")
  region = get_env("REGION")

  tags = {
    for key, val in try(yamldecode(file("${get_repo_root()}/platform-databricks/config/tags/${local.env}.yml")).tags, {}) :
    key => can(val.env) ? get_env(val.env, try(val.default, "")) : tostring(val)
  }

  backend_config = {
    use_azuread_auth     = "true"
    tenant_id            = get_env("ARM_TENANT_ID")
    subscription_id      = get_env("ARM_SUBSCRIPTION_ID")
    client_id            = get_env("ARM_CLIENT_ID")
    resource_group_name  = get_env("REMOTE_STATE_RESOURCE_GROUP")
    storage_account_name = get_env("REMOTE_STATE_STORAGE_ACCOUNT")
    container_name       = get_env("REMOTE_STATE_STORAGE_CONTAINER", "tfstate")
  }
}

#####################################################################
#                            Providers                              #
#####################################################################

generate "required_providers" {
  path      = "required_providers.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
terraform {
  required_version = ">=1.4.5"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "4.59.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "3.0.2"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "1.53.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.12.1"
    }
    azapi = {
      source  = "Azure/azapi"
      version = ">= 1.9.0"
    }
  }

  backend "azurerm" {}
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

EOF
}

#####################################################################
#                            Inputs                                 #
#####################################################################

inputs = {
  environment                         = get_env("TARGET_ENVIRONMENT")
  azure_arm_tenant_id                 = get_env("ARM_TENANT_ID")
  azure_arm_client_id                 = get_env("ARM_CLIENT_ID")
  region                              = get_env("REGION")
  private_endpoint_setup              = try(tonumber(get_env("PRIVATE_ENDPOINT_SETUP")), 0)
  azure_services_bypass_for_key_vault = try(tonumber(get_env("AZURE_SERVICES_BYPASS_FOR_KEY_VAULT")), 0)
  databricks_account_id               = get_env("DATABRICKS_ACCOUNT_ID")

  tags = local.tags
}
