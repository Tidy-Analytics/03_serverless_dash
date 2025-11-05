# Customer Segment Heatmap Analysis - R Shiny App
# Converted from Observable.js to R Shiny + Plotly

library(shiny)
library(plotly)
library(data.table)
library(httr)
library(jsonlite)

setwd("/home/joel/03_serverless_dash")

# Data utilities for Azure Blob Storage access
#' Load customer data from Azure Blob Storage or local fallback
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

      response <- httr::GET(blob_url, httr::timeout(30))

      if (httr::status_code(response) == 200) {
        data <- jsonlite::fromJSON(httr::content(response, "text", encoding = "UTF-8"))
        message("Loaded ", nrow(data), " customer records from blob storage")
        return(as.data.table(data))
      } else {
        warning("Failed to load from blob storage, status: ", httr::status_code(response))
      }
    }, error = function(e) {
      warning("Error loading from blob storage: ", e$message)
    })
  }

  # Fallback to local data
  if (file.exists(local_fallback_path)) {
    message("Using local customer data file: ", local_fallback_path)
    data <- jsonlite::fromJSON(local_fallback_path)
    return(as.data.table(data))
  }

  stop("Could not load customer data from blob storage or local file")
}

#' Parse configuration from environment variables or config
get_storage_config <- function() {
  list(
    storage_account_name = Sys.getenv("STORAGE_ACCOUNT", ""),
    container_name = Sys.getenv("IN_CONTAINER", ""),
    sas_token = Sys.getenv("SAS_TOKEN", ""),
    client_name = Sys.getenv("CLIENT_NAME", ""),
    org_name = Sys.getenv("ORG_NAME", "Demo Organization")
  )
}

# Load data globally before UI/server definition
config <- get_storage_config()

customer_data_global <- load_customer_data(
  storage_account_name = if(config$storage_account_name != "") config$storage_account_name else NULL,
  sas_token = if(config$sas_token != "") config$sas_token else NULL,
  container_name = if(config$container_name != "") config$container_name else NULL,
  local_fallback_path = "./customer_data.json"
)

available_segments <- sort(unique(customer_data_global$segment_code))

# Custom CSS
css <- "
@import url('https://fonts.googleapis.com/css2?family=Averia+Sans+Libre:wght@300;400;700&display=swap');

body, h1, h2, h3, h4, h5, h6, p, .shiny-input-container label, .selectize-input {
  font-family: 'Averia Sans Libre', cursive !important;
}

body {
  background-color: #f5f2e8 !important;
  color: #333;
}

.main-container {
  max-width: 1400px;
  margin: 0 auto;
  padding: 20px;
}

.form-control, .selectize-input {
  font-size: 16px;
  padding: 10px 15px;
  border: 2px solid #e0e0e0;
  border-radius: 8px;
  background-color: white;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
  transition: all 0.3s ease;
  min-width: 250px;
  font-family: 'Averia Sans Libre', cursive !important;
}

.shiny-input-container label {
  font-size: 16px;
  font-weight: 600;
  color: #333;
  margin-bottom: 8px;
  display: block;
  font-family: 'Averia Sans Libre', cursive !important;
}

.plot-container {
  background-color: #f5f2e8;
  padding: 20px;
  border-radius: 12px;
  margin: 20px 0;
}

h1, h2, h3 {
  color: #2c3e50;
  font-weight: 600;
}

.well {
  background-color: rgba(255, 255, 255, 0.8);
  border: 1px solid #ddd;
  border-radius: 8px;
}

.loading-text {
  font-style: italic;
  color: #666;
  margin: 10px 0;
}
"

# Define UI
ui <- fluidPage(
  # Include custom CSS
  tags$head(tags$style(HTML(css))),

  div(class = "main-container",
    # Title
    h1("Customer Segment Heatmap Analysis", class = "main-title"),

    sidebarLayout(
      sidebarPanel(
        width = 3,

        # Segment selector
        selectInput("selectedSegment",
                   "Select Customer Segment:",
                   choices = available_segments,
                   selected = available_segments[1]),

        # Status display
        h4("Status"),
        textOutput("statusText"),

        # Summary stats (optional)
        conditionalPanel(
          condition = "output.dataLoaded",
          h4("Segment Summary"),
          tableOutput("summaryStats")
        )
      ),

      mainPanel(
        width = 9,

        # Main heatmap plot
        div(class = "plot-container",
          plotlyOutput("heatmapPlot", height = "600px")
        ),

        # Debug info (can be hidden in production)
        conditionalPanel(
          condition = "false", # Set to "true" for debugging
          h4("Debug Information"),
          verbatimTextOutput("debugInfo")
        )
      )
    )
  )
)

# Define server logic
server <- function(input, output, session) {

  # Load data within server function to ensure proper scoping
  config <- get_storage_config()

  customer_data <- load_customer_data(
    storage_account_name = if(config$storage_account_name != "") config$storage_account_name else NULL,
    sas_token = if(config$sas_token != "") config$sas_token else NULL,
    container_name = if(config$container_name != "") config$container_name else NULL,
    local_fallback_path = "./customer_data.json"
  )

  segments <- sort(unique(customer_data$segment_code))

  # Filter data based on selected segment
  filteredData <- reactive({
    req(input$selectedSegment)

    filtered <- customer_data[segment_code == input$selectedSegment]

    filtered
  })

  # Calculate cohort averages for heatmap with cumulative values
  heatmapData <- reactive({
    req(filteredData())

    # Get all unique combinations of cohort and elapsed week
    cohort_weeks <- unique(filteredData()[elapsed_week <= customer_tenure_week,
                                         .(customer_tenure_week, elapsed_week)])[order(customer_tenure_week, elapsed_week)]
    
    # Calculate cumulative totals for each combination
    heatmap_results <- data.table()
    
    for(i in seq_along(cohort_weeks$customer_tenure_week)) {
      cohort <- cohort_weeks$customer_tenure_week[i]
      elapsed <- cohort_weeks$elapsed_week[i]
      
      # Get cumulative totals per customer for this cohort up to this elapsed week
      customer_cumulative <- filteredData()[customer_tenure_week == cohort & elapsed_week <= elapsed,
                         .(customer_total = sum(amount, na.rm = TRUE)),
                         by = customer_id]
      
      # Calculate aggregated values
      result_row <- data.table(
      customer_tenure_week = cohort,
      elapsed_week = elapsed,
      total_cumulative = sum(customer_cumulative$customer_total, na.rm = TRUE),
      unique_customers = nrow(customer_cumulative),
      avg_amount = sum(customer_cumulative$customer_total, na.rm = TRUE) / nrow(customer_cumulative),
      count = nrow(customer_cumulative)
      )

      heatmap_results <- rbindlist(list(heatmap_results, result_row))
    }
    
    heatmap_results
    })

  # Create the plotly heatmap
  output$heatmapPlot <- renderPlotly({
    req(heatmapData(), input$selectedSegment)

    heatmap_data <- heatmapData()

    # Create a complete grid of all possible combinations
    max_tenure <- max(heatmap_data$customer_tenure_week, na.rm = TRUE)
    max_elapsed <- max(heatmap_data$elapsed_week, na.rm = TRUE)
    
    # Create complete grid and merge with actual data
    complete_grid <- CJ(customer_tenure_week = 1:max_tenure, elapsed_week = 1:max_elapsed)
    complete_grid <- complete_grid[elapsed_week <= customer_tenure_week]
    complete_grid <- merge(complete_grid, heatmap_data,
                          by = c("customer_tenure_week", "elapsed_week"),
                          all.x = TRUE)

    # Create the heatmap using plotly
    p <- plotly::plot_ly(
      data = complete_grid,
      x = ~elapsed_week,
      y = ~customer_tenure_week,
      z = ~avg_amount,
      type = "heatmap",
      colorscale = list(
        c(0, "#fff5f0"),
        c(0.2, "#fee0d2"),
        c(0.4, "#fcbba1"),
        c(0.6, "#fc9272"),
        c(0.8, "#fb6a4a"),
        c(1, "#cb181d")
      ),
      hovertemplate = paste(
        "<b>Cohort %{y}, Week %{x}</b><br>",
        "%{customdata}<br>",
        "<extra></extra>"
      ),
      customdata = ~ifelse(is.na(avg_amount), 
                          "No data available", 
                          paste0("Average Amount: $", round(avg_amount, 2), "<br>Count: ", count)),
      showscale = TRUE
    ) %>%
      plotly::add_annotations(
        data = complete_grid %>% filter(!is.na(avg_amount)),
        x = ~elapsed_week,
        y = ~customer_tenure_week,
        text = ~round(avg_amount, 0),
        showarrow = FALSE,
        font = list(
          color = "white",
          size = 12,
          family = "Averia Sans Libre"
        )
      ) %>%
      plotly::layout(
        title = list(
          text = paste(input$selectedSegment, "Segment: Cohort Performance Over Time"),
          font = list(
            family = "Averia Sans Libre",
            size = 20,
            color = "#2c3e50"
          )
        ),
        xaxis = list(
          title = "Elapsed Week →",
          titlefont = list(size = 16, family = "Averia Sans Libre"),
          tickfont = list(size = 14, family = "Averia Sans Libre"),
          tickprefix = "W",
          dtick = 1,
          range = c(0.5, max_elapsed + 0.5),
          type = "linear"
        ),
        yaxis = list(
          title = "↑ Customer Tenure Week (Cohort)",
          titlefont = list(size = 16, family = "Averia Sans Libre"),
          tickfont = list(size = 14, family = "Averia Sans Libre"),
          tickprefix = "Cohort ",
          dtick = 1,
          range = c(0.5, max_tenure + 0.5),
          type = "linear"
        ),
        plot_bgcolor = "#f5f2e8",
        paper_bgcolor = "#f5f2e8",
        font = list(family = "Averia Sans Libre"),
        margin = list(l = 80, r = 50, t = 80, b = 60)
      ) %>%
      plotly::config(displayModeBar = TRUE, displaylogo = FALSE)

    p
  })

  # Summary statistics
  output$summaryStats <- renderTable({
    req(filteredData())

    filtered <- filteredData()

    summary_data <- data.frame(
      Metric = c("Total Customers", "Total Observations", "Average Amount", "Tenure Weeks Range", "Elapsed Weeks Range"),
      Value = c(
        filtered[, uniqueN(customer_id)],
        nrow(filtered),
        paste0("$", round(filtered[, mean(amount, na.rm = TRUE)], 2)),
        paste0(filtered[, min(customer_tenure_week)], " - ", filtered[, max(customer_tenure_week)]),
        paste0(filtered[, min(elapsed_week)], " - ", filtered[, max(elapsed_week)])
      )
    )

    summary_data
  }, striped = TRUE, hover = TRUE)

  # Status text output
  output$statusText <- renderText({
    paste("Successfully loaded", nrow(customer_data), "records,",
          length(segments), "segments")
  })

  # Debug information output
  output$debugInfo <- renderText({
    paste("Data loaded globally with", nrow(customer_data), "records",
          "and segments:", paste(segments, collapse = ", "))
  })
}

# Run the application
shinyApp(ui = ui, server = server)