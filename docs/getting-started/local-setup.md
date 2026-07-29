# Local Development Setup

This guide covers two workflows depending on your access level:

- **[Developer workflow](#developer-workflow)** — for most contributors. You validate changes locally and trigger plans through CI. No Azure credentials or Terraform state access required.
- **[Platform operator / admin workflow](#platform-operator-admin-workflow)** — for the few people with direct Azure and state access who run `terragrunt` locally against an environment.

Both workflows use the same dev container as their environment. Start with [Step 1](#step-1-set-up-your-environment) before following your workflow.

---

## Step 1: Set up your environment

The repository ships with a [Dev Container](https://containers.dev/) configuration in `.devcontainer/`. It gives both developers and platform operators an identical, pre-configured environment with no manual tool installation.

### What's included

| Tool | Version |
|------|---------|
| Azure CLI | 2.88.0 |
| GitHub CLI | 2.96.0 |
| Python | 3.12 |
| Terraform | 1.15.8 |
| Terragrunt | 1.1.1 |
| Zensical| 0.0.50 |

Terraform provider and Terragrunt module caches are mounted as named Docker volumes (`terraform-cache`, `terragrunt-cache`), so they persist across container restarts and don't need to be re-downloaded each time.

### macOS

Steps 1–2 are one-time setup; steps 3–4 are run whenever you start a new session.

**1. Install Podman and the Dev Containers CLI:**

```bash
brew install podman
brew install devcontainer
```

**2. Initialise and start a Podman VM:**

```bash
podman machine init
podman machine start
```

If you manage multiple VMs, pass `--name <vm-name>` to both commands and to any subsequent `podman machine` calls consistently.

**3. Start the container:**

```bash
make devcontainer-up
```

Run this from the repo root. Builds and starts the container using Podman.

**4. Open a shell inside the container:**

```bash
make devcontainer-shell
```

This drops you into a Bash session inside the running container. Run it each time you want to enter the container.

### Windows

WSL2 is required — Podman uses it as its VM backend. Steps 1–3 are one-time setup; steps 4–5 are run whenever you start a new session.

All commands below run in **Git Bash** (included with [Git for Windows](https://git-scm.com/download/win)) unless noted otherwise.

**1. Enable WSL2 (one-time, admin PowerShell):**

```powershell
wsl --install
```

Restart your machine after this completes.

**2. Install Podman, Node.js, and the Dev Containers CLI:**

```powershell
# Admin PowerShell
winget install RedHat.Podman
winget install OpenJS.NodeJS.LTS
```

The Dev Containers CLI is distributed via npm only — there is no winget package for it. Restart Git Bash after installing Node.js so that `npm` is on `PATH`, then run:

```bash
# Git Bash
npm install -g @devcontainers/cli
```

**3. Initialise and start a Podman VM:**

```bash
podman machine init
podman machine start
```

If you manage multiple VMs, pass `--name <vm-name>` consistently.

**4. Start the container:**

```bash
make devcontainer-up
```

Run this from the repo root in Git Bash. Builds and starts the container using Podman.

**5. Open a shell inside the container:**

```bash
make devcontainer-shell
```

This uses `podman exec` directly to open a Bash session in the running container.

---

After the container starts, the `post-create.sh` script runs automatically and initialises the cache directories. Once it completes, all required tools are on `PATH` and you are ready to follow your workflow below.

---

## Developer workflow

Developers do not run Terraform directly. Authentication in CI is performed via OIDC using the deployment service principal — no client secret is distributed. A local `terragrunt plan` would require read access to the shared Terraform state (which can contain secrets) and broad read access to the environment. Developers are not granted those, so plans run in CI instead. This keeps audit trails accurate and avoids handing out standing privileged access.

### Local config (`.env`) (Azure DevOps only)

The Makefile reads deployment-specific config from a gitignored `.env` file. Copy the template and fill in your values:

```bash
cp .env.example .env
```

Edit `.env`:

```
AZDO_ORG=https://dev.azure.com/<YOUR_ORG>
AZDO_PROJECT=<YOUR_PROJECT_NAME>
AZDO_PIPELINE=<YOUR_PLAN_PIPELINE_NAME>
```

This file is excluded by `.gitignore`. The committed `.env.example` is the template — keep it updated if new variables are added.

For now, local variables are needed only for Azure DevOps setup as a place to store organization, project and pipeline info.

### 1. Validate locally (no credentials)

Catch authoring errors before triggering CI. These commands need no Azure access:

```bash
# Format checks
terraform fmt -check -recursive
terragrunt hcl fmt --check

# Apply formatting (remove --check flag)
terraform fmt -recursive
terragrunt hcl fmt

# Per-module validation (no backend / no state access)
cd platform-databricks/rg-and-workspace
terraform validate
```

For new or modified domain configuration, use the `domain-scaffolder` skill, which generates and checks config without touching Azure.

### 2. Run a plan via CI

Use the Make commands to dispatch a plan-only run. Apply is intentionally not part of these workflows, so nothing is changed in any environment by developers performing plans from their local development environment.

#### GitHub Actions

```bash
# Trigger plan (defaults: Domain unit, gdai-internal domain)
make plan-gh env=dev

# Specific unit
make plan-gh env=dev unit="Workspace Config unit"

# Full stack
make plan-gh env=dev unit="Entire stack"

# Different domain
make plan-gh env=dev unit="Domain unit" domain=my-domain
```

#### Azure DevOps

```bash
# Trigger plan (defaults: Domain unit, gdai-internal domain)
make plan-ado env=dev

# Specific unit
make plan-ado env=dev unit="Workspace Config unit"

# Full stack
make plan-ado env=dev unit="Entire stack"

# Different domain
make plan-ado env=dev unit="Domain unit" domain=my-domain
```

`unit` accepts: `Metastore unit`, `Resource Group and Workspace unit`, `Workspace Config unit`, `Domain unit`, `Entire stack`.

### 3. View the plan summary locally

Each trigger command prints the run ID and the exact command to retrieve the summary. Once the run completes:

#### GitHub Actions

```bash
make get-plan-gh run=<run-id>
```

#### Azure DevOps

```bash
make get-plan-ado run=<build-id>
```

Both commands print a per-unit summary in dependency order:

```
════════════════════════════════════════════════════════════════════════════
  The plan for metastore unit is:
════════════════════════════════════════════════════════════════════════════
No changes. Your infrastructure matches the configuration.
...
════════════════════════════════════════════════════════════════════════════
  The plan for domain/gdai-internal unit is:
════════════════════════════════════════════════════════════════════════════
Terraform will perform the following actions:
  + create ...
Plan: 2 to add, 0 to change, 0 to destroy.
```

### 4. Apply after merge

Applies are never run from a feature branch. After your PR is reviewed and merged to `main`, a platform maintainer triggers the apply manually via the `terragrunt-main.yml` workflow/pipeline (selecting the environment and unit), which is gated by GitHub environment protection rules / Azure DevOps environment approvals for `test` and `prod`.

---

## Platform operator admin workflow

This section is for operators and admins who run `terragrunt` directly against an environment. It requires standing Azure and state access that regular developers do not have.

### Required access

You authenticate as **yourself** via `az login` (no service principal). Terraform acts with your identity, so you must hold:

| Access | Scope | Purpose |
|--------|-------|---------|
| **Contributor** | Target subscription | Create and manage Azure resources |
| **User Access Administrator** | Subscription (scoped condition) | Create Key Vault / Storage RBAC role assignments |
| **Storage Blob Data Contributor** | Remote state storage account | Read/write Terraform state |
| **Databricks Account Admin** | Databricks account | Metastore and workspace-binding operations |

If you lack any of these, use the [developer workflow](#developer-workflow) instead — do not request the service principal's credentials as it poses as a security risk.

### 1. Configure environment variables

Copy the template file and fill in your values:

```bash
cp local.tfvars.sh.template local.tfvars.sh
```

Edit `local.tfvars.sh`, then source it:

```bash
source local.tfvars.sh
```

This file is excluded by `.gitignore`. Never commit it to source control.

### 2. Azure CLI login

Authenticate as yourself. You will be prompted interactively in the browser:

```bash
az login --tenant "$ARM_TENANT_ID"

az account set --subscription "$ARM_SUBSCRIPTION_ID"
```

Do not set `ARM_CLIENT_ID` / `CLIENT_SECRET`
    These configure service-principal authentication. Setting `ARM_CLIENT_ID`
    without a secret causes the azurerm provider to attempt (and fail)
    service-principal auth instead of using your CLI session. Leave them unset.

### 3. Verify connectivity

Confirm you can access the remote state storage:

```bash
az storage container list \
  --account-name "$REMOTE_STATE_STORAGE_ACCOUNT" \
  --auth-mode login \
  --output table
```

You should see the `tfstate` container listed. You're now ready to
[deploy](deployment.md).

### Variable reference

#### Authentication

The azurerm and Databricks providers read your Azure CLI session directly.

| Variable | Required | Description |
|----------|----------|-------------|
| `ARM_TENANT_ID` | Yes | Azure AD tenant ID (used by `az login --tenant`) |
| `ARM_SUBSCRIPTION_ID` | Yes | Target Azure subscription ID |

```bash
export ARM_TENANT_ID="00000000-0000-0000-0000-000000000000"
export ARM_SUBSCRIPTION_ID="22222222-2222-2222-2222-222222222222"
```

#### Remote State

These configure the Azure Storage backend where Terraform state files are stored. Your Azure identity must have **Storage Blob Data Contributor** on this account.

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `REMOTE_STATE_RESOURCE_GROUP` | Yes | — | Resource group containing the state storage account |
| `REMOTE_STATE_STORAGE_ACCOUNT` | Yes | — | Storage account name for Terraform state |
| `REMOTE_STATE_STORAGE_CONTAINER` | Yes | `tfstate` | Blob container name for state files |

```bash
export REMOTE_STATE_RESOURCE_GROUP="rg-terraform-state"
export REMOTE_STATE_STORAGE_ACCOUNT="stterraformstate01"
export REMOTE_STATE_STORAGE_CONTAINER=tfstate
```

#### Deployment

These control which environment is targeted and how the platform connects to Azure resources. Resource names are no longer derived from environment variables — they are defined explicitly in the YAML config files at `config/rg-and-workspace/{env}.yml`. See [Workspace Configuration](../configuration/workspace-config.md) for details.

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `TARGET_ENVIRONMENT` | Yes | `dev` | Target environment: `dev`, `test`, or `prod`. Determines which config files are loaded and the state key path. |
| `REGION` | Yes | `northeurope` | Azure region for deployment. Also determines the metastore state key. |

```bash
export TARGET_ENVIRONMENT=dev
export REGION=northeurope
```

#### Databricks

| Variable | Required | Description |
|----------|----------|-------------|
| `DATABRICKS_ACCOUNT_ID` | Yes | Databricks account ID for account-level operations (metastore creation, workspace binding, group lookups). Find this in the Databricks account console. |
| `DATABRICKS_METASTORE_ID` | No | Set this to skip metastore creation and use an existing Unity Catalog metastore instead. When set, the metastore module is skipped entirely and the workspace-config module uses this ID directly for binding. Leave empty to create a new metastore. |

```bash
export DATABRICKS_ACCOUNT_ID="33333333-3333-3333-3333-333333333333"

# Option A: Create a new metastore (leave empty or unset)
export DATABRICKS_METASTORE_ID=

# Option B: Use an existing metastore
export DATABRICKS_METASTORE_ID="44444444-4444-4444-4444-444444444444"
```

!!! tip "When to use an existing metastore"
    Unity Catalog allows **one metastore per region**. If another workspace in the same region already has a metastore, you must reuse it by setting `DATABRICKS_METASTORE_ID`. Creating a second metastore in the same region will fail.

#### Network Configuration

Every deployment creates a VNet with public and private subnets for Databricks cluster nodes. These CIDR ranges must not overlap with each other or with existing networks if peering is used.

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `CIDR_VNET` | Yes | `10.0.0.0/16` | Address space for the Virtual Network. |
| `CIDR_PUBLIC_SUBNET` | Yes | `10.0.1.0/24` | Public subnet where Databricks cluster nodes are placed. Delegated to `Microsoft.Databricks/workspaces`. |
| `CIDR_PRIVATE_SUBNET` | Yes | `10.0.2.0/24` | Private subnet where Databricks cluster nodes are placed. Delegated to `Microsoft.Databricks/workspaces`. |

```bash
export CIDR_VNET=10.0.0.0/16
export CIDR_PUBLIC_SUBNET=10.0.1.0/24
export CIDR_PRIVATE_SUBNET=10.0.2.0/24
```

Both subnets get a NAT Gateway for outbound internet access, NSGs for security, and service endpoints for `Microsoft.Storage` and `Microsoft.KeyVault`.

#### Private Endpoints and Network Security

These variables control how the platform secures network access to the Storage Account and Key Vault. The platform supports two mutually exclusive networking approaches:

##### `PRIVATE_ENDPOINT_SETUP`

| Value | Networking Approach |
|-------|---------------------|
| `0` (default) | **Network Security Perimeter (NSP)** — Storage and Key Vault are protected by an NSP with an inbound access rule for `AzureDatabricksServerless`. Subnets are whitelisted on the storage account firewall. No private endpoint subnet is created. |
| `1` | **Private Endpoints** — Creates a dedicated private endpoint subnet, private DNS zones, and private endpoints for Storage (blob + dfs) and Key Vault. Also creates Databricks Network Connectivity Config (NCC) with NCC private endpoint rules and auto-approves PE connections on the resource side. If ADF is deployed, it gets a managed VNet integration runtime with its own managed private endpoints. |

When `PRIVATE_ENDPOINT_SETUP=1`, the following resources are **additionally** created:

- Private endpoint subnet (`CIDR_PRIVATE_ENDPOINT_SUBNET`)
- Private DNS zones: `privatelink.blob.core.windows.net`, `privatelink.dfs.core.windows.net`, `privatelink.vaultcore.azure.net`
- DNS zone VNet links
- Private endpoints for Storage Account (blob and dfs subresources)
- Private endpoint for Key Vault (unless `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=1`)
- Databricks NCC (Network Connectivity Config) and NCC workspace binding
- NCC private endpoint rules for Storage (blob + dfs) and Key Vault
- Auto-approval of all NCC PE connections on the resource side
- If ADF is enabled: managed VNet integration runtime, managed PEs for storage (blob + dfs) and Key Vault, plus auto-approval

When `PRIVATE_ENDPOINT_SETUP=0`, the following are created instead:

- Network Security Perimeter (NSP) with a profile and inbound access rule for `AzureDatabricksServerless`
- NSP associations for Storage Account and Key Vault (in Learning mode)
- Storage account firewall allows public/private subnet access and Azure services bypass

```bash
# Option A: NSP-based security (default, simpler)
export PRIVATE_ENDPOINT_SETUP=

# Option B: Full private endpoint setup
export PRIVATE_ENDPOINT_SETUP=1
export CIDR_PRIVATE_ENDPOINT_SUBNET=10.0.3.0/24
```

##### `CIDR_PRIVATE_ENDPOINT_SUBNET`

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `CIDR_PRIVATE_ENDPOINT_SUBNET` | When PE enabled | `10.0.3.0/24` | CIDR range for the private endpoint subnet. Only used when `PRIVATE_ENDPOINT_SETUP=1`. Must not overlap with other subnets. |

##### `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT`

Controls whether Azure services (like Databricks serverless compute) can access Key Vault through the firewall bypass instead of through a private endpoint.

| Value | Behaviour |
|-------|-----------|
| `0` (default) | Key Vault firewall bypass is set to `None`. Access is only possible through the private endpoint. A private DNS zone (`privatelink.vaultcore.azure.net`), DNS VNet link, private endpoint, and NCC PE rule are all created for Key Vault. |
| `1` | Key Vault firewall bypass is set to `AzureServices`. Azure services (including Databricks serverless) can reach Key Vault without a private endpoint. **No** Key Vault private endpoint, DNS zone, DNS link, or NCC PE rule is created. Key Vault disk encryption is also enabled. |

When to use Azure services bypass?

    Setting `AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=1` is useful when Databricks compute needs to access Key Vault secrets but you want to avoid the complexity of a Key Vault private endpoint and creation of your own logic to fetch the secrets a dbutils will no longer work for that. This is a common pattern when Storage Account private endpoints are sufficient and Key Vault access can rely on the Azure trusted services mechanism.

This variable only takes effect when `PRIVATE_ENDPOINT_SETUP=1`. When private endpoints are disabled (`PRIVATE_ENDPOINT_SETUP=0`), Key Vault always uses the `AzureServices` bypass via NSP.

```bash
# Full private endpoints for everything (most restrictive)
export PRIVATE_ENDPOINT_SETUP=1
export CIDR_PRIVATE_ENDPOINT_SUBNET=10.0.3.0/24
export AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=

# Private endpoints for storage, but Key Vault uses Azure services bypass
export PRIVATE_ENDPOINT_SETUP=1
export CIDR_PRIVATE_ENDPOINT_SUBNET=10.0.3.0/24
export AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=1
```

### Complete Example Configurations

=== "Minimal (no private endpoints)"

    ```bash
    # Authentication (you log in as yourself via `az login`)
    export ARM_TENANT_ID="00000000-0000-0000-0000-000000000000"
    export ARM_SUBSCRIPTION_ID="22222222-2222-2222-2222-222222222222"

    # Remote State
    export REMOTE_STATE_RESOURCE_GROUP="rg-terraform-state"
    export REMOTE_STATE_STORAGE_ACCOUNT="stterraformstate01"
    export REMOTE_STATE_STORAGE_CONTAINER=tfstate

    # Deployment
    export TARGET_ENVIRONMENT=dev
    export REGION=northeurope


    # Databricks
    export DATABRICKS_ACCOUNT_ID="33333333-3333-3333-3333-333333333333"
    export DATABRICKS_METASTORE_ID=

    # Network
    export CIDR_VNET=10.0.0.0/16
    export CIDR_PUBLIC_SUBNET=10.0.1.0/24
    export CIDR_PRIVATE_SUBNET=10.0.2.0/24

    # Private Endpoints (disabled)
    export PRIVATE_ENDPOINT_SETUP=
    export CIDR_PRIVATE_ENDPOINT_SUBNET=10.0.3.0/24
    export AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=
    ```

=== "Full private endpoints"

    ```bash
    # Authentication (you log in as yourself via `az login`)
    export ARM_TENANT_ID="00000000-0000-0000-0000-000000000000"
    export ARM_SUBSCRIPTION_ID="22222222-2222-2222-2222-222222222222"

    # Remote State
    export REMOTE_STATE_RESOURCE_GROUP="rg-terraform-state"
    export REMOTE_STATE_STORAGE_ACCOUNT="stterraformstate01"
    export REMOTE_STATE_STORAGE_CONTAINER=tfstate

    # Deployment
    export TARGET_ENVIRONMENT=prod
    export REGION=northeurope


    # Databricks
    export DATABRICKS_ACCOUNT_ID="33333333-3333-3333-3333-333333333333"
    export DATABRICKS_METASTORE_ID="44444444-4444-4444-4444-444444444444"

    # Network
    export CIDR_VNET=10.0.0.0/16
    export CIDR_PUBLIC_SUBNET=10.0.1.0/24
    export CIDR_PRIVATE_SUBNET=10.0.2.0/24

    # Private Endpoints (fully enabled)
    export PRIVATE_ENDPOINT_SETUP=1
    export CIDR_PRIVATE_ENDPOINT_SUBNET=10.0.3.0/24
    export AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=
    ```

=== "Private endpoints with KV bypass"

    ```bash
    # Authentication (you log in as yourself via `az login`)
    export ARM_TENANT_ID="00000000-0000-0000-0000-000000000000"
    export ARM_SUBSCRIPTION_ID="22222222-2222-2222-2222-222222222222"

    # Remote State
    export REMOTE_STATE_RESOURCE_GROUP="rg-terraform-state"
    export REMOTE_STATE_STORAGE_ACCOUNT="stterraformstate01"
    export REMOTE_STATE_STORAGE_CONTAINER=tfstate

    # Deployment
    export TARGET_ENVIRONMENT=prod
    export REGION=northeurope


    # Databricks
    export DATABRICKS_ACCOUNT_ID="33333333-3333-3333-3333-333333333333"
    export DATABRICKS_METASTORE_ID="44444444-4444-4444-4444-444444444444"

    # Network
    export CIDR_VNET=10.0.0.0/16
    export CIDR_PUBLIC_SUBNET=10.0.1.0/24
    export CIDR_PRIVATE_SUBNET=10.0.2.0/24

    # Private endpoints for storage, Azure services bypass for Key Vault
    export PRIVATE_ENDPOINT_SETUP=1
    export CIDR_PRIVATE_ENDPOINT_SUBNET=10.0.3.0/24
    export AZURE_SERVICES_BYPASS_FOR_KEY_VAULT=1
    ```
