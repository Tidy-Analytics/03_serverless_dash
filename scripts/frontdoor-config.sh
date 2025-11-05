#!/usr/bin/env bash
set -euo pipefail

source ./scripts/github-secrets-sync.sh "$1"

RESOURCE_GROUP_NAME=$RESOURCE_GROUP_NAME
FRONTDOOR_NAME="brand-apps-portal"
ROUTE_NAME="default-route"
APP_ID_STATIC=$APPID_STATIC
ENDPOINT_NAME="${CLIENT_NAME}-fd-endpoint"

# Create Front Door profile if it doesn't exist
#az afd profile create \
#  --profile-name "$FRONTDOOR_NAME" \
#  --resource-group "$RESOURCE_GROUP_NAME" \
#  --sku Standard_AzureFrontDoor \
#  --only-show-errors || true

# Create AFD endpoint if it doesn't exist
az afd endpoint create \
  --profile-name "$FRONTDOOR_NAME" \
  --resource-group external-tenant-testing \
  --endpoint-name "$ENDPOINT_NAME" \
  --enabled-state Enabled \
  --only-show-errors || true


# Create the route if it doesn't exist
az afd route create \
  --profile-name "$FRONTDOOR_NAME" \
  --resource-group external-tenant-testing \
  --endpoint-name "$ENDPOINT_NAME" \
  --route-name "$ROUTE_NAME" \
  --link-to-default-domain Enabled \
  --forwarding-protocol MatchRequest \
  --https-redirect Enabled \
  --origin-group default-origin-group \
  --supported-protocols Http Https \
  --patterns-to-match "/*" \
  --only-show-errors || true


# Build the URI for the route - Front Door routes are under afdEndpoints
ROUTE_URI="/subscriptions/$SUBID/resourceGroups/$RG/providers/Microsoft.Cdn/profiles/$FRONTDOOR_NAME/routes/$ROUTE_NAME"

ROUTE_URI=/subscriptions/$AZURE_SUBSCRIPTION_ID/resourceGroups/external-tenant-testing/providers/Microsoft.Cdn/profiles/$FRONTDOOR_NAME/afdEndpoints/$ENDPOINT_NAME/routes/$ROUTE_NAME

# Note: Azure Front Door does not support Entra ID authentication at the route level
# Authentication should be configured at the origin (Static Web App) level instead
# If you need authentication, configure it in your Static Web App settings

echo "Authentication should be configured at the Static Web App level, not Front Door route level"



