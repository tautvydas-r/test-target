# Troubleshooting

Common issues and solutions for the GDAI DB Platform Foundation.

## Quick Diagnostics

```bash
# Verify tools
terraform version
terragrunt --version
az version

# Verify Azure login
az account show

# Verify environment variables
echo "Environment: $TARGET_ENVIRONMENT"
echo "Subscription: $ARM_SUBSCRIPTION_ID"
echo "State Account: $REMOTE_STATE_STORAGE_ACCOUNT"
```

---

## Authentication Issues

### Azure CLI Not Logged In

**Symptom**: `Error: No subscription found`

```bash
az login --tenant $ARM_TENANT_ID

az account set --subscription $ARM_SUBSCRIPTION_ID
```

### OIDC Token Failed (GitHub Actions)

**Symptom**: `AADSTS70021: No matching federated identity record found`

1. Check federated credential in Azure Portal
2. Verify organization, repository, and environment names match exactly (case-sensitive)
3. Ensure workflow has `id-token: write` permission

### Missing Permissions

**Symptom**: `AuthorizationFailed`

For local development, Terraform acts as the user you logged in with via
`az login`. If you hit this error, you have not been granted the required role
on the target scope — request it rather than escalating privileges.

```bash
# Identify your signed-in identity
az ad signed-in-user show --query userPrincipalName -o tsv
ASSIGNEE=$(az ad signed-in-user show --query id -o tsv)

# Check your current roles on the subscription
az role assignment list --assignee "$ASSIGNEE" --output table
```

In CI/CD the deployment service principal must hold these roles; assign them to
the service principal, not to individual developers.

---

## Terraform/Terragrunt Issues

### State Lock Error

**Symptom**: `Error acquiring the state lock`

```bash
# Check who has the lock
az storage blob show \
  --account-name $REMOTE_STATE_STORAGE_ACCOUNT \
  --container-name tfstate \
  --name "databricks/domain/gdai-internal/${TARGET_ENVIRONMENT}/terraform.tfstate" \
  --query properties.lease

# Force unlock (use with caution)
terragrunt force-unlock <lock-id>

# Or break the lease in Azure (emergency only)
az storage blob lease break \
  --account-name $REMOTE_STATE_STORAGE_ACCOUNT \
  --container-name tfstate \
  --blob-name "databricks/domain/gdai-internal/${TARGET_ENVIRONMENT}/terraform.tfstate"
```

### Provider Version Conflict

**Symptom**: `Could not satisfy plugin requirements`

```bash
rm -rf .terragrunt-cache .terraform .terraform.lock.hcl
terragrunt init -upgrade
```

### Backend Configuration Error

**Symptom**: `Error configuring the backend "azurerm"`

```bash
# Verify storage account exists
az storage account show --name $REMOTE_STATE_STORAGE_ACCOUNT --query name

# Verify container exists
az storage container exists \
  --account-name $REMOTE_STATE_STORAGE_ACCOUNT \
  --name tfstate
```

### Plan Shows Unexpected Destroys

**Symptom**: Resources show as destroyed when config hasn't changed

Common causes:

1. **Stale terragrunt cache** — delete `.terragrunt-cache` and re-run `terragrunt init`
2. **YAML config not loaded** — `try()` silently swallows errors. Temporarily remove `try()` wrappers in `terragrunt.hcl` to surface the real error
3. **`coalesce()` on complex types** — `coalesce()` in terragrunt fails silently on lists of objects. Use `try(local.domain_config.key, [])` with `nullable = false` on terraform variables instead
4. **Wrong environment** — verify `TARGET_ENVIRONMENT` is set correctly

```bash
# Quick debug: add temporary outputs to see what terraform receives
# In _templates/databricks_domain/main.tf:
output "debug_catalog_config" { value = var.catalog_config }
output "debug_enabled_resources" { value = var.enabled_resources }
```

---

## Azure Resource Issues

### Key Vault Name Already Exists

**Symptom**: `A vault with the same name already exists in deleted state`

```bash
# List deleted vaults
az keyvault list-deleted --query "[].name"

# Purge the vault
az keyvault purge --name <vault-name>

# Or recover it
az keyvault recover --name <vault-name>
```

### Storage Account Name Taken

**Symptom**: `StorageAccountAlreadyTaken`

Storage account names are globally unique. Choose a different name in your `config/rg-and-workspace/{env}.yml`.

### Resource Group Deletion Stuck

```bash
# Check for locks
az lock list --resource-group <rg-name>

# Delete locks if any
az lock delete --name <lock-name> --resource-group <rg-name>
```

---

## Databricks Issues

### Catalog Creation Failed — External Location Missing

**Symptom**: `cannot create catalog: External Location '...' does not exist`

Catalogs require an external location covering their `storage_root`. The platform creates a shared `unity-catalog` container and external location automatically. If this fails:

1. Verify the storage credential was created successfully
2. Check the `unity-catalog` container exists in the storage account
3. Ensure the external location was created before the catalog (check `depends_on`)

### Workspace Not Accessible

**Symptom**: `cannot access workspace` or connection timeouts

1. Verify the workspace URL is correct
2. Check if private endpoints are configured and DNS resolves correctly
3. Ensure the runner/developer IP is whitelisted (the pipeline does this automatically)

### Secret Scope ACL Failed

**Symptom**: `PERMISSION_DENIED` when setting secret scope ACLs

1. Verify the secret scope exists
2. Ensure the service principal has workspace admin permissions
3. Check the principal name matches exactly in Azure AD

---

## CI/CD Pipeline Issues

### GitHub Actions: Workflow Won't Start

1. Check YAML syntax is valid
2. Verify file is in `.github/workflows/`
3. Check branch permissions

### Azure DevOps: Service Connection Failed

Go to **Project Settings** > **Service connections** > click connection > **Security** > ensure pipeline has permission.

### Azure DevOps: Variable Group Not Found

Go to **Pipelines** > **Library** > click variable group > **Pipeline permissions** > add your pipeline.

---

## Common Error Messages

| Error | Likely Cause | Solution |
|-------|--------------|----------|
| `No subscription found` | Not logged in | `az login` |
| `AuthorizationFailed` | Missing role | Add Contributor role |
| `Error acquiring state lock` | State locked | Wait or force-unlock |
| `External Location does not exist` | Missing EL for catalog | Check unity-catalog EL |
| `Iteration over null value` | Null YAML key | Add `nullable = false` to variable |
| `Inconsistent conditional result types` | Type mismatch in HCL | Use `tomap({})` for empty map fallback |

---

## Debug Mode

Enable verbose logging:

```bash
# Terraform debug
export TF_LOG=DEBUG
terragrunt plan

# Terragrunt debug
export TERRAGRUNT_LOG_LEVEL=debug
terragrunt plan
```

## Resources

- [Terraform Documentation](https://developer.hashicorp.com/terraform/docs)
- [Terragrunt Documentation](https://terragrunt.gruntwork.io/docs/)
- [Azure Provider Documentation](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [Databricks Provider Documentation](https://registry.terraform.io/providers/databricks/databricks/latest/docs)
- [Azure CLI Reference](https://docs.microsoft.com/en-us/cli/azure/)
