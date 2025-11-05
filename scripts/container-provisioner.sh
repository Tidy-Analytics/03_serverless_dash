#!/usr/bin/env bash

source ./scripts/github-secrets-sync.sh "$1"

# ------------------------------
# Inputs (set these per client)
# ------------------------------
CLIENT_NAME=$CLIENT_NAME
GROUP_ID=$GROUP_ID          # Object ID of the Entra group for this client

set -euo pipefail

# Container-specific variables
CONTAINER_REGISTRY_NAME=${CLIENT_NAME,,}registry
CONTAINER_APP_NAME="${CLIENT_NAME}-heatmap"
CONTAINER_ENV_NAME="${CLIENT_NAME}-containerenv"
CONTAINER_APP_FQDN=""

echo "=== Creating Container Registry ==="

# Create Azure Container Registry
az acr create \
  --name $CONTAINER_REGISTRY_NAME \
  --resource-group $RESOURCE_GROUP_NAME \
  --sku Basic \
  --admin-enabled true

# Get registry credentials
REGISTRY_SERVER=$(az acr show --name $CONTAINER_REGISTRY_NAME --resource-group $RESOURCE_GROUP_NAME --query loginServer -o tsv)
REGISTRY_USERNAME=$(az acr credential show --name $CONTAINER_REGISTRY_NAME --query username -o tsv)
REGISTRY_PASSWORD=$(az acr credential show --name $CONTAINER_REGISTRY_NAME --query passwords[0].value -o tsv)

echo "Registry created: $REGISTRY_SERVER"

echo "=== Building and Pushing Container Image ==="

# Build and push the container image
IMAGE_NAME="${REGISTRY_SERVER}/${CLIENT_NAME,,}-heatmap:latest"

# Build the image locally and push to registry
az acr build \
  --registry $CONTAINER_REGISTRY_NAME \
  --image "${CLIENT_NAME,,}-heatmap:latest" \
  --file ./shiny-app/Dockerfile \
  ./shiny-app

echo "Image built and pushed: $IMAGE_NAME"

echo "=== Creating Container Apps Environment ==="

# Create Container Apps environment
az containerapp env create \
  --name $CONTAINER_ENV_NAME \
  --resource-group $RESOURCE_GROUP_NAME \
  --location $LOCATION

# Get Container Apps environment ID
CONTAINER_ENV_ID=$(az containerapp env show --name $CONTAINER_ENV_NAME --resource-group $RESOURCE_GROUP_NAME --query id -o tsv)

echo "Container Apps environment created: $CONTAINER_ENV_ID"

echo "=== Creating Azure AD App Registration ==="

APPNAME="${CLIENT_NAME}-heatmap"
REDIRECT="https://${CLIENT_NAME}.tidyanalytics.com/*"

# Create Azure AD app registration
echo "Creating Azure AD app registration: $APPNAME"
APPID_HEATMAP=$(az ad app create \
  --display-name "$APPNAME" \
  --web-redirect-uris "$REDIRECT" \
  --query appId -o tsv)

echo "Creating service principal for app: $APPID_HEATMAP"
SPID_HEATMAP=$(az ad sp create --id "$APPID_HEATMAP" --query id -o tsv)

# Create client secret
CLIENT_SECRET=$(az ad app credential reset --id $APPID_HEATMAP --query password -o tsv)

# Application Object ID (for modifying the App Registration itself)
APP_HEATMAP_OBJECT_ID=$(az ad app list --filter "appId eq '$APPID_HEATMAP'" --query "[0].id" -o tsv)

echo "APP_ID_HEATMAP      = $APPID_HEATMAP"
echo "APP_HEATMAP_OBJECT_ID = $APP_HEATMAP_OBJECT_ID"
echo "SPID_HEATMAP        = $SPID_HEATMAP"
echo "GROUP_ID            = $GROUP_ID"

echo "=== Creating App Role ==="

# Create an App Role on the App Registration
ROLE_ID=$(python3 -c "import uuid; print(uuid.uuid4())")

az rest --method PATCH \
  --uri "https://graph.microsoft.com/v1.0/applications/$APP_HEATMAP_OBJECT_ID" \
  --body "{
    \"appRoles\": [
      {
        \"allowedMemberTypes\": [\"User\"],
        \"description\": \"Heatmap client users\",
        \"displayName\": \"HeatmapUser\",
        \"id\": \"$ROLE_ID\",
        \"isEnabled\": true,
        \"origin\": \"Application\",
        \"value\": \"HeatmapUser\"
      }
    ]
  }"

echo "Created App Role with ID $ROLE_ID"

# Assign the Group to the App Role
az rest --method POST \
  --uri "https://graph.microsoft.com/v1.0/groups/$GROUP_ID/appRoleAssignments" \
  --body "{
    \"principalId\": \"$GROUP_ID\",
    \"resourceId\": \"$SPID_HEATMAP\",
    \"appRoleId\": \"$ROLE_ID\"
  }"

echo "Assigned group $GROUP_ID to role HeatmapUser ($ROLE_ID)"

echo "=== Getting SAS Token for Data Access ==="

# Get SAS token from storage account for container access
STORAGE_KEY=$(az storage account keys list --account-name $STORAGE_ACCOUNT --resource-group $RESOURCE_GROUP_NAME --query "[0].value" -o tsv)

# Generate SAS token with 1 year expiration
EXPIRY_DATE=$(date -u -d "+1 year" '+%Y-%m-%dT%H:%MZ')
SAS_TOKEN=$(az storage container generate-sas \
  --account-name $STORAGE_ACCOUNT \
  --account-key $STORAGE_KEY \
  --name $IN_CONTAINER \
  --permissions r \
  --expiry $EXPIRY_DATE \
  --output tsv)

echo "=== Deploying Container App ==="

# Deploy the container app
az containerapp create \
  --name $CONTAINER_APP_NAME \
  --resource-group $RESOURCE_GROUP_NAME \
  --environment $CONTAINER_ENV_NAME \
  --image $IMAGE_NAME \
  --registry-server $REGISTRY_SERVER \
  --registry-username $REGISTRY_USERNAME \
  --registry-password "$REGISTRY_PASSWORD" \
  --target-port 3838 \
  --ingress external \
  --min-replicas 1 \
  --max-replicas 3 \
  --cpu 1.0 \
  --memory 2Gi \
  --env-vars \
    CLIENT_NAME=$CLIENT_NAME \
    ORG_NAME="$ORG_NAME" \
    STORAGE_ACCOUNT=$STORAGE_ACCOUNT \
    IN_CONTAINER=$IN_CONTAINER \
    SAS_TOKEN="$SAS_TOKEN"

# Get the container app FQDN
CONTAINER_APP_FQDN=$(az containerapp show --name $CONTAINER_APP_NAME --resource-group $RESOURCE_GROUP_NAME --query properties.configuration.ingress.fqdn -o tsv)

echo "Container app deployed at: https://$CONTAINER_APP_FQDN"

echo "=== Configuring Custom Domain ==="

# Note: Custom domain setup would require additional certificate management
# For now, we'll use the default FQDN provided by Container Apps

# Update app registration with correct redirect URI
az ad app update --id $APPID_HEATMAP --web-redirect-uris "https://$CONTAINER_APP_FQDN/*"

echo "=== Storing Keys in Azure Key Vault with HM1_ Prefix ==="

# Store all heatmap-specific keys in the existing client Key Vault with HM1_ prefix
az keyvault secret set --vault-name $VAULT_NAME --name "HM1-CONTAINER-APP-FQDN" --value "$CONTAINER_APP_FQDN"
az keyvault secret set --vault-name $VAULT_NAME --name "HM1-CONTAINER-REGISTRY-URL" --value "$REGISTRY_SERVER"
az keyvault secret set --vault-name $VAULT_NAME --name "HM1-APP-REGISTRATION-ID" --value "$APPID_HEATMAP"
az keyvault secret set --vault-name $VAULT_NAME --name "HM1-CLIENT-SECRET" --value "$CLIENT_SECRET"
az keyvault secret set --vault-name $VAULT_NAME --name "HM1-CONTAINER-ENV-ID" --value "$CONTAINER_ENV_ID"
az keyvault secret set --vault-name $VAULT_NAME --name "HM1-SP-OBJECT-ID" --value "$SPID_HEATMAP"
az keyvault secret set --vault-name $VAULT_NAME --name "HM1-APP-ROLE-ID" --value "$ROLE_ID"
az keyvault secret set --vault-name $VAULT_NAME --name "HM1-REGISTRY-NAME" --value "$CONTAINER_REGISTRY_NAME"

echo "=== Deployment Complete ==="
echo "Client: $CLIENT_NAME"
echo "Container App URL: https://$CONTAINER_APP_FQDN"
echo "App Registration ID: $APPID_HEATMAP"
echo "Container Registry: $REGISTRY_SERVER"
echo "All HM1_* secrets stored in Key Vault: $VAULT_NAME"
echo ""
echo "The heatmap application is now deployed and accessible via the Container App URL."
echo "Users in the client group ($GROUP_ID) can authenticate and access the application."