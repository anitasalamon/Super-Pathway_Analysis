# Run SuperPathway Analysis Shiny App
# Execute this script to launch the app

# Set working directory to project root
setwd(dirname(rstudioapi::getSourceEditorContext()$path))
# Launch the app
shiny::runApp("app", launch.browser = TRUE)
#Updated 03/06/2026