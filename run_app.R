# Run SuperPathway Analysis Shiny App
# Execute this script to launch the app

# Set working directory to project root
setwd(dirname(rstudioapi::getSourceEditorContext()$path))

# Or manually set if not using RStudio:
# setwd("/home/anita/Documents/SMC-SuperPathway-Analysis")

# Launch the app
shiny::runApp("app", launch.browser = TRUE)
