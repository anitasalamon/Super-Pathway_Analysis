# Run SuperPathway Analysis Shiny App
# Execute this script to launch the app

# Set working directory to project root
if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
  setwd(dirname(rstudioapi::getActiveDocumentContext()$path))
} else {
  # If not in RStudio, assume we're in the project root
  if (!file.exists("app/app.R")) {
    stop("Please run from the project root directory")
  }
}

# Launch the app
shiny::runApp("app", launch.browser = TRUE)
#test vs 02/12/2026