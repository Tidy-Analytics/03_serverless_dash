#!/usr/bin/env bash

# Complete setup script for Heatmap Container App
# Usage: ./setup-heatmap.sh <client_name>

CLIENT_NAME=${1:-""}
if [ -z "$CLIENT_NAME" ]; then
  echo "Error: Client name is required"
  echo "Usage: $0 <client_name>"
  exit 1
fi

set -euo pipefail

echo "========================================================"
echo "🚀 Setting up Heatmap Container App for client: $CLIENT_NAME"
echo "========================================================"

# Step 1: Sync GitHub secrets and setup federated credentials
echo ""
echo "📋 Step 1: Syncing GitHub secrets and setting up authentication..."
./scripts/github-secrets-sync.sh "$CLIENT_NAME"

# Check if the federated credential setup script exists
if [ -f "./scripts/github-fedcred-setup.sh" ]; then
  echo "🔐 Setting up GitHub federated credentials..."
  ./scripts/github-fedcred-setup.sh "$CLIENT_NAME"
else
  echo "⚠️  GitHub federated credential setup script not found. You may need to run it manually."
fi

# Step 2: Deploy the container app
echo ""
echo "🐳 Step 2: Deploying Container App infrastructure..."
./scripts/container-provisioner.sh "$CLIENT_NAME"

echo ""
echo "========================================================"
echo "✅ Heatmap Container App setup complete for $CLIENT_NAME!"
echo "========================================================"
echo ""
echo "📊 Your heatmap application should now be accessible at the Container App URL"
echo "🔒 Authentication is configured for users in the client group"
echo "📦 All secrets are stored in Azure Key Vault with HM1_ prefix"
echo "🚀 GitHub Actions workflow is configured for future deployments"
echo ""
echo "Next steps:"
echo "1. Test the application URL from the deployment output"
echo "2. Verify authentication works with a test user"
echo "3. Upload customer data to the blob storage container"
echo "4. Use GitHub Actions for future updates"
echo ""