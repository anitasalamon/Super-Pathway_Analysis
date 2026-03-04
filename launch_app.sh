#!/bin/bash
# Launch SuperPathway Analysis Shiny App

cd "$(dirname "$0")"

echo "=========================================="
echo "  SuperPathway Analysis Shiny App"
echo "=========================================="
echo ""
echo "Starting app..."
echo "The app will open in your default browser."
echo ""

Rscript -e 'shiny::runApp("app", launch.browser = TRUE, port = 3838)'
