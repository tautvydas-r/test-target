REPO   := $(shell git remote get-url origin | sed 's|.*github.com[:/]\(.*\)\.git|\1|;s|.*github.com[:/]\(.*\)|\1|')
BRANCH := $(shell git branch --show-current)

# ── Dev container ──
.PHONY: devcontainer-up
devcontainer-up:
	devcontainer up --workspace-folder . --docker-path podman

.PHONY: devcontainer-shell
devcontainer-shell:
	devcontainer exec --workspace-folder . --docker-path podman bash

# Local, deployment-specific config. Copy .env.example to .env and fill in.
# Plain KEY=value lines only (no quotes, no `export`). .env values win over the defaults below.
-include .env

# Azure DevOps config (set these in .env). AZDO_ORG must be the full URL.
AZDO_ORG      ?= https://dev.azure.com/REPLACE_ME_ORG
AZDO_PROJECT  ?= REPLACE_ME_PROJECT
AZDO_PIPELINE ?= REPLACE_ME_PIPELINE

# Prereqs: gh auth login
# Required: env=(dev|test|prod)
# Optional: unit="Domain unit" (default), domain=gdai-internal (default)
.PHONY: plan-gh
plan-gh:
ifndef env
	$(error env is required. Usage: make plan-gh env=dev [unit="Domain unit"] [domain=gdai-internal])
endif
	gh workflow run terragrunt-plan.yml \
		--repo $(REPO) \
		--ref $(BRANCH) \
		-f environment=$(env) \
		-f "unit=$(or $(unit),Domain unit)" \
		-f "domain=$(or $(domain),gdai-internal)"
	@sleep 3
	@RUN_ID=$$(gh run list --workflow=terragrunt-plan.yml --branch $(BRANCH) --repo $(REPO) --limit 1 --json databaseId -q '.[0].databaseId'); \
	echo "Triggered plan on branch '$(BRANCH)' — environment=$(env) unit='$(or $(unit),Domain unit)' domain=$(or $(domain),gdai-internal)"; \
	echo "Run make get-plan-gh run='$$RUN_ID' to view the plan summary once complete."

# Required: run=<run-id>
.PHONY: get-plan-gh
get-plan-gh:
ifndef run
	$(error run is required. Usage: make get-plan-gh run=<run-id>)
endif
	@gh run view $(run) --log --repo $(REPO) | grep "Plan summary" | awk '/##\[endgroup\]/{p=1; next} p{sub(/^.*[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:.Z]+./,""); gsub(/\033\[[0-9;]*m/,""); print}'

# ── Azure DevOps (mirror of plan / plan-log) ──
# Prereqs: az login; az extension add --name azure-devops
# Required: env=(dev|test|prod)
# Optional: unit="Domain unit" (default), domain=gdai-internal (default)
.PHONY: plan-ado
plan-ado:
ifndef env
	$(error env is required. Usage: make plan-ado env=dev [unit="Domain unit"] [domain=gdai-internal])
endif
	@RUN_ID=$$(az pipelines run \
		--organization $(AZDO_ORG) --project "$(AZDO_PROJECT)" \
		--name "$(AZDO_PIPELINE)" --branch $(BRANCH) \
		--parameters plan_only=true \
			deploy_dev=$(if $(filter dev,$(env)),true,false) \
			deploy_test=$(if $(filter test,$(env)),true,false) \
			deploy_prod=$(if $(filter prod,$(env)),true,false) \
			unit="$(or $(unit),Domain unit)" domain="$(or $(domain),gdai-internal)" \
		--query id -o tsv); \
	echo "Triggered DevOps plan (build $$RUN_ID) on branch '$(BRANCH)' — env=$(env) unit='$(or $(unit),Domain unit)' domain=$(or $(domain),gdai-internal)"; \
	echo "Run make get-plan-ado run='$$RUN_ID' to view the plan summary once complete."

# Required: run=<build-id>
.PHONY: get-plan-ado
get-plan-ado:
ifndef run
	$(error run is required. Usage: make get-plan-ado run=<build-id>)
endif
	@PROJ_ID=$$(az devops project list --organization $(AZDO_ORG) --query "value[?name=='$(AZDO_PROJECT)'].id | [0]" -o tsv); \
	LOG_ID=$$(az devops invoke \
		--organization $(AZDO_ORG) --area build --resource Timeline \
		--route-parameters project=$$PROJ_ID buildId=$(run) \
		--api-version 7.1 \
		--query "records[?name=='Plan summary'].log.id | [0]" -o tsv); \
	if [ -z "$$LOG_ID" ] || [ "$$LOG_ID" = "null" ]; then echo "Plan summary step not found or not finished for build $(run)"; exit 1; fi; \
	az devops invoke \
		--organization $(AZDO_ORG) --area build --resource Logs \
		--route-parameters project=$$PROJ_ID buildId=$(run) logId=$$LOG_ID \
		--api-version 7.1 --query value -o tsv \
		| awk '/##\[section\]/{next} /════/{p=1} p{sub(/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:.]+Z[ ]?/,""); gsub(/\033\[[0-9;]*m/,""); print}'
