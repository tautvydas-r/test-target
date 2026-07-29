#!/usr/bin/env bash
# Script to remove executor IP from Azure Storage Accounts and Key Vaults
# Expects Azure CLI to be authenticated before execution (e.g., via OIDC)
#
# Required environment variables:
#   RESOURCE_GROUP_NAME - The name of the resource group containing resources
#
# Optional:
#   EXECUTOR_IP - IP to remove (defaults to reading from /tmp/executor_ip.txt or fetching current IP)

set -euo pipefail

# Validate required environment variables
if [[ -z "${RESOURCE_GROUP_NAME:-}" ]]; then
    echo "ERROR: RESOURCE_GROUP_NAME environment variable is required"
    exit 1
fi

echo "=============================================="
echo "Removing Executor IP Address from Firewalls"
echo "=============================================="
echo "Resource Group: ${RESOURCE_GROUP_NAME}"

# Get the executor IP (from file, env var, or fetch)
if [[ -n "${EXECUTOR_IP:-}" ]]; then
    echo "Using EXECUTOR_IP from environment: ${EXECUTOR_IP}"
elif [[ -f /tmp/executor_ip.txt ]]; then
    EXECUTOR_IP=$(cat /tmp/executor_ip.txt)
    echo "Using EXECUTOR_IP from file: ${EXECUTOR_IP}"
else
    EXECUTOR_IP=$(curl -s http://ipinfo.io/json | jq -r '.ip')
    echo "Using current public IP: ${EXECUTOR_IP}"
fi

if [[ -z "${EXECUTOR_IP}" || "${EXECUTOR_IP}" == "null" ]]; then
    echo "WARNING: Could not determine executor IP. Skipping cleanup."
    exit 0
fi

# Check if the resource group exists
if ! az group show --name "${RESOURCE_GROUP_NAME}" &>/dev/null; then
    echo "Resource Group '${RESOURCE_GROUP_NAME}' does not exist. Skipping firewall cleanup."
    exit 0
fi

echo "Resource Group exists. Proceeding with firewall cleanup..."

# --- Remove IP from Storage Account Firewall ---
echo ""
echo "--- Storage Account Firewall Cleanup ---"
STORAGE_ACCOUNTS=$(az storage account list --resource-group "${RESOURCE_GROUP_NAME}" --query "[].name" -o tsv 2>/dev/null || echo "")

if [[ -n "${STORAGE_ACCOUNTS}" ]]; then
    while IFS= read -r account_name; do
        if [[ -n "${account_name}" ]]; then
            echo "Removing executor IP (${EXECUTOR_IP}) from storage account: ${account_name}"
            az storage account network-rule remove \
                --resource-group "${RESOURCE_GROUP_NAME}" \
                --account-name "${account_name}" \
                --ip-address "${EXECUTOR_IP}" \
                --output none 2>/dev/null || echo "  Note: IP rule might not exist or removal failed"
        fi
    done <<< "${STORAGE_ACCOUNTS}"
    echo "Completed cleaning up Storage Account firewalls."
else
    echo "No Storage Accounts found in Resource Group: ${RESOURCE_GROUP_NAME}"
fi

# --- Remove IP from Key Vault Firewall ---
echo ""
echo "--- Key Vault Firewall Cleanup ---"
KEY_VAULTS=$(az keyvault list --resource-group "${RESOURCE_GROUP_NAME}" --query "[].name" -o tsv 2>/dev/null || echo "")

if [[ -n "${KEY_VAULTS}" ]]; then
    while IFS= read -r vault_name; do
        if [[ -n "${vault_name}" ]]; then
            echo "Removing executor IP (${EXECUTOR_IP}) from Key Vault: ${vault_name}"
            az keyvault network-rule remove \
                --resource-group "${RESOURCE_GROUP_NAME}" \
                --name "${vault_name}" \
                --ip-address "${EXECUTOR_IP}/32" \
                --output none 2>/dev/null || echo "  Note: IP rule might not exist or removal failed"
        fi
    done <<< "${KEY_VAULTS}"
    echo "Completed cleaning up Key Vault firewalls."
else
    echo "No Key Vaults found in Resource Group: ${RESOURCE_GROUP_NAME}"
fi

# Cleanup temp file
rm -f /tmp/executor_ip.txt

echo ""
echo "Firewall cleanup completed."
echo "=============================================="
