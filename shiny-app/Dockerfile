# Dockerfile for Customer Heatmap Shiny App
FROM rocker/r-ver:4.3

# Install system dependencies
RUN apt-get update && apt-get install -y \
    libcurl4-openssl-dev \
    libxml2-dev \
    libssl-dev \
    libfontconfig1-dev \
    libharfbuzz-dev \
    libfribidi-dev \
    libfreetype6-dev \
    libpng-dev \
    libtiff5-dev \
    libjpeg-dev \
    pandoc \
    && rm -rf /var/lib/apt/lists/*

# Install R packages for Shiny app
RUN install2.r \
    shiny \
    plotly \
    dplyr \
    httr \
    jsonlite \
    DT \
    htmlwidgets

# Create app directory
WORKDIR /app

# Copy the Shiny app files
COPY app.R /app/
COPY data_utils.R /app/
COPY www/ /app/www/

# Copy customer data as fallback
COPY ../customer_data.json /app/customer_data.json

# Create non-root user for security
RUN groupadd -r shiny && useradd -r -g shiny shiny
RUN chown -R shiny:shiny /app
USER shiny

# Expose port 3838 for Shiny
EXPOSE 3838

# Set environment variables
ENV R_SHINY_HOST=0.0.0.0
ENV R_SHINY_PORT=3838

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:3838/ || exit 1

# Run the Shiny app
CMD ["R", "-e", "shiny::runApp('/app', host='0.0.0.0', port=3838)"]