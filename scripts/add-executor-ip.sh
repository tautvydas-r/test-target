#!/usr/bin/env bash
# Script to whitelist executor IP to Azure Storage Accounts and Key Vaults
# Expects Azure CLI to be authenticated before execution (e.g., via OIDC)
#
# Required environment variables:
#   RESOURCE_GROUP_NAME - The name of the resource group containing resources
#
# Optional environment variables:
#   WAIT_SECONDS - Time to wait for IP rules to take effect (default: 30)

set -euo pipefail

# Validate required environment variables
if [[ -z "${RESOURCE_GROUP_NAME:-}" ]]; then
    echo "ERROR: RESOURCE_GROUP_NAME environment variable is required"
    exit 1
fi

WAIT_SECONDS="${WAIT_SECONDS:-30}"

echo "=============================================="
echo "Whitelisting Executor IP Address"
echo "=============================================="
echo "Resource Group: ${RESOURCE_GROUP_NAME}"

# Get the public IP of the executor
EXECUTOR_IP=$(curl -s http://ipinfo.io/json | jq -r '.ip')
if [[ -z "${EXECUTOR_IP}" || "${EXECUTOR_IP}" == "null" ]]; then
    echo "ERROR: Failed to retrieve executor public IP"
    exit 1
fi
echo "Executor Public IP: ${EXECUTOR_IP}"

# Export for use in remove script
echo "${EXECUTOR_IP}" > /tmp/executor_ip.txt

# Check if the resource group exists
if ! az group show --name "${RESOURCE_GROUP_NAME}" &>/dev/null; then
    echo "Resource Group '${RESOURCE_GROUP_NAME}' does not exist yet. Skipping firewall updates."
    exit 0
fi

echo "Resource Group exists. Proceeding with firewall updates..."

# --- Add IP to Storage Account Firewall ---
echo ""
echo "--- Storage Account Firewall Updates ---"
STORAGE_ACCOUNTS=$(az storage account list --resource-group "${RESOURCE_GROUP_NAME}" --query "[].name" -o tsv 2>/dev/null || echo "")

if [[ -n "${STORAGE_ACCOUNTS}" ]]; then
    while IFS= read -r account_name; do
        if [[ -n "${account_name}" ]]; then
            echo "Allowing access from executor (${EXECUTOR_IP}) to storage account: ${account_name}"
            az storage account network-rule add \
                --resource-group "${RESOURCE_GROUP_NAME}" \
                --account-name "${account_name}" \
                --ip-address "${EXECUTOR_IP}" \
                --output none 2>/dev/null || echo "  Note: IP might already be whitelisted or rule add failed"
        fi
    done <<< "${STORAGE_ACCOUNTS}"
    echo "Completed updating Storage Account firewalls."
else
    echo "No Storage Accounts found in Resource Group: ${RESOURCE_GROUP_NAME}"
fi

# --- Add IP to Key Vault Firewall ---
echo ""
echo "--- Key Vault Firewall Updates ---"
KEY_VAULTS=$(az keyvault list --resource-group "${RESOURCE_GROUP_NAME}" --query "[].name" -o tsv 2>/dev/null || echo "")

if [[ -n "${KEY_VAULTS}" ]]; then
    while IFS= read -r vault_name; do
        if [[ -n "${vault_name}" ]]; then
            echo "Allowing access from executor (${EXECUTOR_IP}) to Key Vault: ${vault_name}"
            az keyvault network-rule add \
                --resource-group "${RESOURCE_GROUP_NAME}" \
                --name "${vault_name}" \
                --ip-address "${EXECUTOR_IP}/32" \
                --output none 2>/dev/null || echo "  Note: IP might already be whitelisted or rule add failed"
        fi
    done <<< "${KEY_VAULTS}"
    echo "Completed updating Key Vault firewalls."
else
    echo "No Key Vaults found in Resource Group: ${RESOURCE_GROUP_NAME}"
fi

# Wait for IP rules to take effect
echo ""
echo "Waiting ${WAIT_SECONDS} seconds for IP rules to take effect..."
sleep "${WAIT_SECONDS}"
echo "Wait completed. Continuing with deployment."
echo "=============================================="
