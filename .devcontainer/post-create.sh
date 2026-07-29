# The 'shebang' (#!) acts as an instrument label; it tells the system kernel to use the Bash engine to read and execute the script notes below
#!/usr/bin/env bash

# Exit immediately if a command fails, or if an uninitialized variable is used
set -euo pipefail

# This script is executed after the dev container is created.
# It can be used to install additional dependencies or perform any other setup tasks that are required for your development environment.

echo ""
echo "=================================================="
echo "Start executing post-create.sh script"
echo "..."

# Force-create the target folders inside the container volume if they do not exist
# This ensures that the cache folders are available for use by Terragrunt and Terraform, preventing potential errors during their execution.
# Folders are defined in the devcontainer.json file under the "mounts" section, which maps them to named volumes for better performance and persistence across container restarts.
echo ""
echo "Initializing persistent cache folders..."
mkdir -p /home/vscode/.terragrunt-cache
mkdir -p /home/vscode/.terraform.d/plugin-cache
echo ""

echo "..."
echo "End executing post-create.sh script"
echo "=================================================="