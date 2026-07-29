# CI/CD Overview

The GDAI DB Platform Foundation supports automated deployments through both GitHub Actions and Azure DevOps pipelines.

## Supported Platforms

| Platform | Status | Best For |
|----------|--------|----------|
| GitHub Actions | Primary | Teams using GitHub |
| Azure DevOps | Supported | Teams using Azure DevOps |

## Architecture

```mermaid
flowchart TB
    subgraph "Trigger"
        MANUAL[Manual Dispatch]
    end

    subgraph "CI/CD Platform"
        GHA[GitHub Actions]
        ADO[Azure DevOps]
    end

    subgraph "Authentication"
        OIDC[OIDC / Federated]
        SC[Service Connection]
    end

    subgraph "Terraform"
        PLAN[Terragrunt Plan]
        APPLY[Terragrunt Apply]
    end

    subgraph "Azure & Databricks"
        STATE[Remote State]
        RESOURCES[Azure Resources]
        DATABRICKS[Databricks Resources]
    end

    MANUAL --> GHA
    MANUAL --> ADO

    GHA --> OIDC
    ADO --> SC

    OIDC --> PLAN
    SC --> PLAN

    PLAN --> STATE
    PLAN --> APPLY
    APPLY --> RESOURCES
    APPLY --> DATABRICKS
```

## Authentication Methods

### OIDC (OpenID Connect) - GitHub Actions

Used by GitHub Actions for secure, secretless authentication:

- No long-lived credentials stored
- Token automatically issued per workflow run
- Scoped to specific repositories and branches

### Federated Service Connection - Azure DevOps

Used by Azure DevOps:

- Service connection configured in Azure DevOps
- Federated identity for authentication
- No secrets stored in pipeline variables

## Workflow Structure

Both platforms follow the same deployment pattern:

### 1. Plan Stage

- Checkout code
- Install Terraform (1.14.7) and Terragrunt (0.99.1)
- Configure Git for private modules
- Authenticate to Azure via OIDC / service connection
- Whitelist runner IP on storage and key vault
- Run `terragrunt run -all plan`
- Remove runner IP

### 2. Apply Stage

- Re-authenticate and whitelist runner IP
- Run `terragrunt run -all apply -auto-approve`
- Remove runner IP

## Deployment Parameters

Each pipeline run targets a specific **unit (or entire terragrunt stack)**, **domain (if domain unit is selected)**, and **environment or a combination of environments**:

| Parameter | Description | Options |
|-----------|-------------|---------|
| `unit` | Infrastructure layer to deploy | `Metastore unit`, `Resource Group and Workspace unit`, `Workspace Config unit`, `Domain unit`, `Entire stack` |
| `domain` | The domain to deploy (when unit is `Domain unit`) | e.g., `gdai-internal` |
| `environment` | Target environment | `dev`, `test`, `prod` |

When `unit` is `Domain unit`, the pipeline runs in `platform-databricks/domain/{domain}`. When `unit` is `Entire stack`, it runs from `platform-databricks/` and `terragrunt run -all` handles the full dependency chain in order — including first-time deployments, since Terragrunt applies modules sequentially according to the dependency graph.

## Multi-Environment Flow

```mermaid
flowchart LR
    DEV_PLAN[Plan Dev] --> DEV_APPLY[Apply Dev]
    DEV_APPLY --> TEST_PLAN[Plan Test]
    TEST_PLAN --> TEST_APPLY[Apply Test]
    TEST_APPLY --> PROD_PLAN[Plan Prod]
    PROD_PLAN --> PROD_APPLY[Apply Prod]
```

| Environment | Trigger | Approval Required |
|-------------|---------|-------------------|
| dev | Manual dispatch | No |
| test | After dev apply | No |
| prod | After test apply | Yes (via environment protection) |

The main orchestrator workflow (`terragrunt-main.yml`) has boolean toggles (`deploy_dev`, `deploy_test`, `deploy_prod`) to selectively deploy to environments.

## Quick Links

| Topic | Description |
|-------|-------------|
| [GitHub Actions Setup](github-actions-setup.md) | Complete GitHub Actions configuration |
| [Azure DevOps Setup](azure-devops-setup.md) | Complete Azure DevOps configuration |
| [Quick Reference](quick-reference.md) | Common commands and configurations |

## Pipeline Files

### GitHub Actions

```
.github/workflows/
├── terragrunt-plan.yml    # Reusable plan workflow
├── terragrunt-apply.yml   # Reusable apply workflow
├── terragrunt-main.yml    # Multi-environment orchestration
└── docs.yml               # Documentation deployment
```

### Azure DevOps

```
.azuredevops/
├── terragrunt-main.yml         # Main pipeline with parameters
└── templates/
    ├── terragrunt-plan.yml     # Reusable plan template
    └── terragrunt-apply.yml    # Reusable apply template
```

## Security Considerations

### Secrets Management

| Secret Type | GitHub | Azure DevOps |
|-------------|--------|--------------|
| Azure credentials | OIDC (no secrets) | Federated Service Connection |
| Git PAT | Environment variable (secret) | Variable group secret |
| Client secret | Environment variable (secret) | Variable group secret |

### Branch Protection

Recommended settings for both platforms:

- Require pull request reviews before merge
- Require status checks to pass
- Restrict who can push to main

### Deployment Approvals

For production deployments:

- **GitHub**: Use environment protection rules with required reviewers
- **Azure DevOps**: Use environment approvals (apply uses `deployment` job type)
