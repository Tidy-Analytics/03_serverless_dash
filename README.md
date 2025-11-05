# 03_serverless_dash - Customer Analytics Dashboard

A containerized R Shiny + Plotly application that displays customer segment heatmap analysis, deployed as an Azure Container App with client-specific data from Azure Blob Storage.

## Overview

This application creates interactive customer cohort heatmaps using R Shiny with Plotly visualizations. Each client deployment:

- Runs as a containerized R Shiny app on Azure Container Apps
- Pulls customer data from their dedicated blob storage container (`{CLIENT_NAME}-in`)
- Uses Microsoft authentication for secure access
- Deploys via GitHub Actions with container registry integration
- Provides server-side rendering for improved performance and security

## Prerequisites

- Azure CLI installed and authenticated
- GitHub CLI (`gh`) installed
- Access to the master provisioner Azure tenant
- Client configuration from `00_clientinfra` setup

## Setup Process

### 1. Prerequisites Setup

Ensure you have completed the client provisioning from `00_clientinfra`:
- Client configuration in Azure Key Vault
- GitHub secrets and federated credentials configured
- Blob storage container with client data

### 2. Quick Setup (Recommended)

Run the complete setup script:

```bash
./scripts/setup-heatmap.sh {CLIENT_NAME}
```

This script will:
1. Sync GitHub secrets from Azure Key Vault
2. Set up federated credentials for GitHub Actions
3. Create Azure Container Registry
4. Build and deploy the container app
5. Configure Microsoft authentication
6. Store all keys in Key Vault with HM1_ prefix

### 3. Manual Setup (Step by Step)

If you prefer to run individual steps:

#### Step 3a: Sync GitHub Secrets
```bash
./scripts/github-secrets-sync.sh {CLIENT_NAME}
```

#### Step 3b: Deploy Container App
```bash
./scripts/container-provisioner.sh {CLIENT_NAME}
```

### 4. Deploy via GitHub Actions

For future updates, use GitHub Actions:

1. Navigate to Actions → "Deploy Heatmap Container App"
2. Click "Run workflow"
3. Enter client handle: `{CLIENT_NAME}`
4. Run the workflow

The workflow will rebuild the container and update the deployment automatically.

### 5. Upload Customer Data

Upload the client's customer data to their blob storage container:

- **Storage Account**: `{CLIENT_NAME}storage`
- **Container**: `{CLIENT_NAME}-in`
- **File Name**: `customer_data.json`

The data should be in JSON format with the following structure:
```json
[
  {
    "customer_id": "string",
    "segment_code": "string",
    "customer_tenure_week": number,
    "elapsed_week": number,
    "amount": number
  }
]
```

## Architecture

### Container-Based Deployment
- **R Shiny Application**: Server-side rendering with Plotly visualizations
- **Azure Container Apps**: Scalable container hosting with automatic scaling
- **Azure Container Registry**: Private container image storage
- **Docker**: Multi-stage builds with R dependencies

### Data Flow
1. **Development**: Uses local `customer_data.json` file via Docker volume
2. **Production**: Server-side fetching from blob storage with SAS tokens
3. **Fallback**: If blob storage fails, falls back to local dummy data
4. **Security**: SAS tokens handled server-side, never exposed to client

### Runtime Configuration
The application uses environment variables for configuration:
- `STORAGE_ACCOUNT`: Azure storage account name
- `IN_CONTAINER`: Blob storage container name
- `SAS_TOKEN`: Secure access token for blob storage
- `CLIENT_NAME` & `ORG_NAME`: Client branding

### Authentication
- Uses Microsoft Azure AD authentication
- Container Apps integrated authentication
- Client-specific app registration and permissions
- Role-based access with custom app roles

## File Structure

```
03_serverless_dash/
├── shiny-app/                 # R Shiny application
│   ├── app.R                 # Main Shiny application
│   ├── data_utils.R          # Data loading utilities
│   ├── Dockerfile            # Container configuration
│   └── www/                  # Static assets (CSS)
│       └── style.css         # Custom styling with Averia Sans Libre
├── scripts/                  # Provisioning scripts
│   ├── setup-heatmap.sh      # Complete setup script
│   ├── container-provisioner.sh # Container Apps deployment
│   ├── github-secrets-sync.sh   # Secrets synchronization
│   └── lean-provisioner.sh  # Legacy compatibility (delegates to container)
├── .github/workflows/        # GitHub Actions
│   └── deploy-container-app.yml # Container deployment workflow
├── configs/                  # Client configuration files (optional)
├── customer_data.json       # Dummy data for development
├── docker-compose.yml       # Local development setup
└── README.md                # This file
```

## Key Features

### Interactive Heatmap
- **Segment Selection**: Dropdown to filter by customer segment
- **Cohort Analysis**: Shows customer behavior over tenure weeks
- **Visual Encoding**: Color-coded average amounts with value labels
- **Responsive Design**: Optimized for various screen sizes

### Security
- **Azure AD Integration**: Microsoft authentication required
- **SAS Token Access**: Secure blob storage access with time-limited tokens
- **Client Isolation**: Each client has separate resource groups and storage

### Deployment
- **Automated CI/CD**: GitHub Actions workflow for builds and deployment
- **Environment-Specific**: Different configurations for dev/staging/production
- **Zero-Downtime**: Azure Static Web Apps provides seamless updates

## Configuration Details

### Environment Variables (GitHub Secrets)
- `{CLIENT_NAME}_AZURE_CLIENT_ID`: Azure service principal client ID
- `{CLIENT_NAME}_STORAGE_ACCOUNT_NAME`: Client's storage account name
- `{CLIENT_NAME}_STORAGE_SAS_TOKEN`: SAS token for blob access
- `{CLIENT_NAME}_BLOB_CONTAINER_NAME`: Container name for customer data

### Azure Resources Created
- **Resource Group**: `{CLIENT_NAME}-rg` (from 00_clientinfra)
- **Container Registry**: `{CLIENT_NAME}registry`
- **Container Apps Environment**: `{CLIENT_NAME}-containerenv`
- **Container App**: `{CLIENT_NAME}-heatmap`
- **App Registration**: `{CLIENT_NAME}-heatmap` (with HeatmapUser role)
- **Storage Account**: `{CLIENT_NAME}storage` (from 00_clientinfra)
- **Key Vault**: `{CLIENT_NAME}-kv` (with HM1_* secrets for this app)

## Troubleshooting

### Common Issues

1. **Data not loading**: SAS tokens are automatically refreshed on deployment, but verify blob container has data
2. **Build failures**: Verify GitHub secrets are properly configured
3. **Authentication errors**: Ensure app registration is properly configured
4. **Permission denied**: Check Azure RBAC assignments
5. **Expired SAS tokens**: Run `./scripts/update-sas-url.sh {CLIENT_NAME}` manually if needed

### Logs and Monitoring

- **GitHub Actions**: Build and deployment logs
- **Azure Static Web Apps**: Runtime logs and metrics
- **Browser Console**: Client-side data loading errors

## Development

### Local Development with Docker

To run locally for development:

```bash
# Build and run with Docker Compose
docker-compose up --build

# Or build and run manually
docker build -t heatmap-app ./shiny-app
docker run -p 3838:3838 -e CLIENT_NAME=demo heatmap-app
```

The app will be available at `http://localhost:3838` and use the local `customer_data.json` file.

### Local Development with R

If you have R installed locally:

```bash
cd shiny-app
R -e "shiny::runApp('.', host='0.0.0.0', port=3838)"
```

### Testing with Real Data

To test with real blob storage data, set environment variables:

```bash
export STORAGE_ACCOUNT="your-storage-account"
export IN_CONTAINER="your-container"
export SAS_TOKEN="your-sas-token"
docker-compose up
```

## Related Projects

- **00_clientinfra**: Client provisioning and base infrastructure
- **02_mapscatter**: Brand application for general public access

## Support

For issues or questions, refer to the main project documentation or contact the development team.