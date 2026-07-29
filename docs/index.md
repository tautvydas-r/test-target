# GDAI DB Platform Foundation Accelerator

Infrastructure-as-Code for deploying and managing Azure Databricks resources using **Terragrunt** and **Terraform**. State is stored in Azure Storage. Authenticate locally via Azure CLI as your own user (`az login`); CI uses OIDC.

## Key Features

- **Unity Catalog** metastore provisioning and workspace binding
- **Resource groups**, Databricks workspaces, storage accounts, and key vaults
- **Networking resources** Vnet, subents, and based on security requirements either subnet whitelisting + NSP or private endpoints + NCC
- **Domain-based** resource management (catalogs, schemas, clusters, pools, warehouses, secret scopes, external locations)
- **Config-as-code** via YAML files per environment and domain
- **Template system** for consistent domain resource definitions
- **CI/CD integration** via GitHub Actions and Azure DevOps

## Architecture at a Glance

```mermaid
flowchart LR
    A[Metastore] --> B[RG & Workspace]
    B --> C[Workspace Config]
    C --> D[Domain Resources]

    style A fill:#6B8E23,color:#fff
    style B fill:#556B2F,color:#fff
    style C fill:#FF6B35,color:#fff
    style D fill:#8B4513,color:#fff
```

Each layer has its own **isolated Terraform state** and is deployed in order. Domains are added by creating a YAML config file and a thin Terragrunt wrapper that references the shared template.

## Quick Links

| Topic | Description |
|-------|-------------|
| [Architecture Overview](architecture/overview.md) | 4-layer deployment model and dependency graph |
| [Components](architecture/components.md) | Detailed breakdown of each module |
| [Prerequisites](getting-started/prerequisites.md) | Tools, access, and permissions needed |
| [Local Development Setup](getting-started/local-setup.md) | Configure environment variables and authenticate |
| [Deployment Guide](getting-started/deployment.md) | Step-by-step deployment instructions |
| [Workspace Configuration](configuration/workspace-config.md) | Resource names, key vault, storage, ADF, and grants |
| [Domain Configuration](configuration/domain-config.md) | Add and configure domains |
| [CI/CD Overview](ci-cd/overview.md) | GitHub Actions and Azure DevOps pipelines |
| [CI/CD Quick Reference](ci-cd/quick-reference.md) | Common commands and configurations |
| [Troubleshooting](troubleshooting.md) | Common issues and solutions |

## Repository Structure

```
platform-databricks/
├── root.hcl                          # Root terragrunt config
├── _templates/
│   └── databricks_domain/            # Shared template for domain resources
├── metastore/                        # Unity Catalog metastore
├── rg-and-workspace/                 # RG, workspace, storage, key vault, network, ADF
│   └── network/                      # VNet, subnets, NSGs, private endpoints
├── workspace-config/                 # Metastore binding, grants
├── domain/
│   └── gdai-internal/                # Domain-specific resources
└── config/
    ├── rg-and-workspace/{env}.yml    # Resource names and workspace config per environment
    └── domain/{domain}/{env}.yml     # Domain config per environment
```
