# Observable.js to R Shiny + Azure Container Apps Conversion

**Date:** September 17, 2025
**Scope:** Complete architectural conversion from Observable.js/Quarto to R Shiny + Plotly with Azure Container Apps deployment

## Overview

Converted the 03_serverless_dash application from a client-side Observable.js/Quarto static web app to a server-side containerized R Shiny application with Plotly visualizations, deployed on Azure Container Apps.

## Motivation

The original Observable.js implementation had behavioral issues and limitations:
- Client-side rendering inconsistencies
- SAS token exposure in browser
- Limited server-side data processing capabilities
- Dependency on Quarto build pipeline

The new R Shiny approach provides:
- Reliable server-side rendering
- Secure server-side data access
- Native R data science ecosystem integration
- Scalable containerized deployment
- Better performance and security

## Technical Changes

### 1. Application Architecture

**Before: Observable.js/Quarto**
```
heatmap.qmd → Observable.js runtime → Azure Static Web Apps
```

**After: R Shiny + Container Apps**
```
app.R → Docker container → Azure Container Registry → Azure Container Apps
```

### 2. Core Application Files

#### Created Files:
- `shiny-app/app.R` - Main R Shiny application
- `shiny-app/data_utils.R` - Azure Blob storage integration utilities
- `shiny-app/www/style.css` - Custom CSS maintaining Averia Sans Libre font
- `shiny-app/Dockerfile` - Multi-stage container configuration

#### Key Features Ported:
- **Segment Selection**: Observable `Inputs.select()` → Shiny `selectInput()`
- **Heatmap Visualization**: Observable `Plot.rect()` → Plotly `plot_ly(type="heatmap")`
- **Data Processing**: Client-side D3 grouping → Server-side R dplyr operations
- **Styling**: CSS-in-JS → Traditional CSS with same fonts/colors
- **Interactivity**: Observable viewof → Shiny reactive programming

### 3. Data Loading Strategy

**Observable.js Implementation:**
```javascript
// Client-side blob fetching with exposed SAS tokens
const blobUrl = `https://${storageAccountName}.blob.core.windows.net/${containerName}/${dataFileName}?${sasToken}`;
const response = await fetch(blobUrl);
```

**R Shiny Implementation:**
```r
# Server-side secure data loading
load_customer_data <- function(storage_account_name, sas_token, container_name, ...) {
  # SAS token never exposed to client
  blob_url <- paste0("https://", storage_account_name, ".blob.core.windows.net/", ...)
  response <- GET(blob_url, timeout(30))
  # Process and return data securely
}
```

### 4. Visualization Conversion

**Observable Plot → Plotly Translation:**

| Observable.js | R Plotly | Notes |
|---------------|-----------|-------|
| `Plot.rect()` | `plot_ly(type="heatmap")` | Core heatmap visualization |
| `color.scheme = "Reds"` | Custom colorscale list | Manual color mapping |
| `title` attribute | `hovertemplate` | Interactive hover information |
| Plot layout styling | `layout()` configuration | Fonts, margins, backgrounds |

### 5. Infrastructure Changes

#### Deployment Architecture:

**Before:**
```
GitHub Actions → Quarto build → Azure Static Web Apps
```

**After:**
```
GitHub Actions → Docker build → Azure Container Registry → Azure Container Apps
```

#### New Azure Resources:
- **Container Registry**: `{CLIENT_NAME}registry` - Private image storage
- **Container Apps Environment**: `{CLIENT_NAME}-containerenv` - Hosting environment
- **Container App**: `{CLIENT_NAME}-heatmap` - Application instance
- **App Registration**: `{CLIENT_NAME}-heatmap` - Authentication integration

### 6. Provisioning Scripts

#### Created Scripts:
- `scripts/container-provisioner.sh` - Complete Container Apps deployment
- `scripts/setup-heatmap.sh` - End-to-end setup orchestration
- `.github/workflows/deploy-container-app.yml` - CI/CD automation

#### Updated Scripts:
- `scripts/lean-provisioner.sh` - Now delegates to container provisioner (backward compatibility)

### 7. Key Management (HM1_ Prefix)

All heatmap-specific secrets stored in existing `${CLIENT_NAME}-kv` with `HM1_` prefix:

```bash
# Examples of stored keys
HM1_CONTAINER_APP_FQDN="app-xyz.containerapp.io"
HM1_CONTAINER_REGISTRY_URL="clientregistry.azurecr.io"
HM1_APP_REGISTRATION_ID="12345678-abcd-1234-abcd-123456789abc"
HM1_CLIENT_SECRET="secure-client-secret"
HM1_CONTAINER_ENV_ID="/subscriptions/.../containerApps/..."
```

This prevents conflicts with existing keys and clearly identifies heatmap app resources.

## Configuration Management

### Environment Variables:
- `STORAGE_ACCOUNT` - Azure storage account name
- `IN_CONTAINER` - Blob storage container name
- `SAS_TOKEN` - Server-side secure access token
- `CLIENT_NAME` & `ORG_NAME` - Client branding

### GitHub Secrets Integration:
Leverages existing `scripts/github-secrets-sync.sh` pattern to pull configuration from Azure Key Vault and sync to GitHub environment secrets.

## Security Improvements

1. **SAS Token Security**: Tokens now handled server-side only
2. **Container Security**: Non-root user execution, health checks
3. **Network Security**: Private container registry, managed identity integration
4. **Authentication**: Maintained Microsoft Azure AD integration with role-based access

## Performance Benefits

1. **Server-side Rendering**: Eliminates client-side JavaScript computation
2. **Container Scaling**: Auto-scaling based on demand (1-3 replicas)
3. **Data Processing**: Native R performance for cohort calculations
4. **Caching**: Server-side data caching capabilities

## Development Workflow

### Local Testing:
```bash
# Run locally with R
cd shiny-app
R -e "shiny::runApp('.', host='0.0.0.0', port=3838)"
```

### Production Deployment:
```bash
# Complete setup
./scripts/setup-heatmap.sh CLIENT_NAME

# Or via GitHub Actions
# Actions → "Deploy Heatmap Container App" → Run workflow
```

## Backward Compatibility

- `scripts/lean-provisioner.sh` maintained for existing automation
- Same resource group and naming patterns preserved
- Same authentication and user group integration
- Existing Key Vault integration maintained

## Migration Notes

### Removed Components:
- `heatmap.qmd` - Observable.js source (preserved for reference)
- `_quarto.yml` - Quarto configuration
- `staticwebapp.config.json` - Static Web Apps configuration
- Observable.js runtime dependencies

### Preserved Components:
- `customer_data.json` - Development data (still used for local testing)
- `scripts/github-secrets-sync.sh` - Configuration management
- Existing authentication patterns and user management

## Testing Strategy

- **Local Development**: Native R Shiny testing (no Docker in dev container)
- **Container Testing**: GitHub Actions environment only
- **Integration Testing**: Full deployment via CI/CD pipeline
- **Data Testing**: Both local JSON and production blob storage scenarios

## Documentation Updates

- `README.md` - Comprehensive rewrite for container architecture
- File structure documentation updated
- Setup process streamlined
- Development workflow documented

## Future Considerations

1. **Custom Domain**: Could be configured with Container Apps custom domains
2. **SSL Certificates**: Managed certificates integration
3. **Monitoring**: Application Insights integration
4. **Scaling**: Auto-scaling configuration optimization
5. **Multi-region**: Container Apps multi-region deployment

## Success Metrics

- ✅ Maintained visual fidelity (Averia Sans Libre font, color scheme)
- ✅ Preserved all interactive functionality (segment selection, hover details)
- ✅ Improved security (server-side SAS token handling)
- ✅ Enhanced performance (server-side rendering)
- ✅ Scalable infrastructure (Container Apps auto-scaling)
- ✅ Maintained authentication integration
- ✅ Preserved existing key management patterns

This conversion successfully modernizes the application architecture while maintaining all existing functionality and improving security, performance, and scalability.