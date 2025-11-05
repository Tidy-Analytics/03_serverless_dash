# Data utilities for Azure Blob Storage access
# Based on the data loading pattern from heatmap.qmd

library(httr)
library(jsonlite)

#' Load customer data from Azure Blob Storage or local fallback
#' @param storage_account_name Azure storage account name
#' @param sas_token SAS token for blob access
#' @param container_name Container name (typically "CLIENT_NAME-in")
#' @param data_file_name Data file name (default: "customer_data.json")
#' @param local_fallback_path Local fallback file path
#' @return Data frame with customer data
load_customer_data <- function(storage_account_name = NULL,
                              sas_token = NULL,
                              container_name = NULL,
                              data_file_name = "customer_data.json",
                              local_fallback_path = "customer_data.json") {

  # Try to load from Azure Blob Storage first
  if (!is.null(storage_account_name) && !is.null(sas_token) && !is.null(container_name)) {
    tryCatch({
      blob_url <- paste0("https://", storage_account_name, ".blob.core.windows.net/",
                        container_name, "/", data_file_name, "?", sas_token)

      response <- GET(blob_url, timeout(30))

      if (status_code(response) == 200) {
        data <- fromJSON(content(response, "text", encoding = "UTF-8"))
        message("Loaded ", nrow(data), " customer records from blob storage")
        return(as.data.frame(data))
      } else {
        warning("Failed to load from blob storage, status: ", status_code(response))
        
      }
    }, error = function(e) {
      warning("Error loading from blob storage: ", e$message)
    })
  }

  # Fallback to local data
  if (file.exists(local_fallback_path)) {
    message("Using local customer data file: ", local_fallback_path)
    data <- fromJSON(local_fallback_path)
    return(as.data.frame(data))
  }

  stop("Could not load customer data from blob storage or local file")
}

#' Parse configuration from environment variables or config
#' @return List with storage configuration
get_storage_config <- function() {
  list(
    storage_account_name = Sys.getenv("STORAGE_ACCOUNT", ""),
    container_name = Sys.getenv("IN_CONTAINER", ""),
    sas_token = Sys.getenv("SAS_TOKEN", ""),
    client_name = Sys.getenv("CLIENT_NAME", ""),
    org_name = Sys.getenv("ORG_NAME", "Demo Organization")
  )
}