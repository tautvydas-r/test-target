# Prerequisites

All required tools (Azure CLI, GitHub CLI, Terraform, Terragrunt, Python) are pre-installed inside the dev container. Follow [Step 1 of the local setup guide](local-setup.md#step-1-set-up-your-environment) to get the container running before continuing.

This page covers the **access and permissions** required before you can work with the platform.

---

## Authentication

These steps are required inside the dev container before running any `make` commands.

**GitHub Actions** — required for `make plan-gh` / `make get-plan-gh`:

```bash
gh auth login
```

**Azure DevOps** — required for `make plan-ado` / `make get-plan-ado`:

```bash
az login
az extension add --name azure-devops
```

---

## Service Principal Permissions (CI/CD only)

CI/CD authenticates via OIDC using a dedicated deployment service principal —
this is **not** used for local development. The service principal requires:

| Permission | Scope | Purpose |
|------------|-------|---------|
| **Contributor** | Subscription | Create and manage Azure resources |
| **User Access Administrator** | Subscription (with condition) | Create Key Vault and Storage RBAC role assignments |
| **Storage Blob Data Contributor** | Remote state storage account | Read/write Terraform state files |
| **Databricks Account Admin** | Databricks account | Metastore operations and workspace binding |
| **Microsoft Graph: `Group.Read.All`** | Entra ID Application (with admin consent) | Reference group properties in Terraform | 
| **Microsoft Graph: `Application.Read.All`** | Entra ID Application (with admin consent) | Reference service principal properties in Terraform |

!!! warning "Key Vault RBAC Condition"
    The User Access Administrator role should be scoped with a condition that limits assignable roles to:

    - Key Vault Administrator
    - Key Vault Secrets Officer
    - Key Vault Secrets User
    - Storage Blob Data Contributor
