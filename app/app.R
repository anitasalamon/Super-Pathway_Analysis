# Super-Pathway Analysis Shiny App
# Interactive visualization and analysis of pathway enrichment results

# ============================================================
# Load Required Packages
# ============================================================

library(shiny)
library(shinydashboard)
library(shinyWidgets)
library(colourpicker)
library(DT)
library(ggplot2)
library(dplyr)
library(tidyr)
library(plotly)
library(RColorBrewer)

# Source analysis functions from parent directory
app_dir <- getwd()
parent_dir <- dirname(app_dir)

# Check if we're running from the app directory or project root
if (file.exists(file.path(parent_dir, "R"))) {
  r_dir <- file.path(parent_dir, "R")
  cache_dir <- file.path(parent_dir, "test_cache")
} else if (file.exists("R")) {
  r_dir <- "R"
  cache_dir <- "test_cache"
} else {
  stop("Cannot find R directory with analysis functions")
}

# Source all R files
r_files <- list.files(r_dir, pattern = "\\.R$", full.names = TRUE)
for (f in r_files) {
  tryCatch(source(f), error = function(e) message("Note: Could not source ", basename(f)))
}

# Load annotation packages
suppressPackageStartupMessages({
  library(AnnotationDbi)
  if (requireNamespace("org.Mm.eg.db", quietly = TRUE)) library(org.Mm.eg.db)
  if (requireNamespace("org.Hs.eg.db", quietly = TRUE)) library(org.Hs.eg.db)
})

# ============================================================
# Color Palettes - Scientific Theme
# ============================================================

# Primary palette from Adobe Color
colors_primary <- list(
  deep_teal = "#012326",      # Dark background, headers
  teal = "#449CA6",           # Primary accent, buttons
  light_teal = "#A0D9D9",     # Highlights, hover states
  deep_red = "#A60303",       # Secondary accent, alerts
  burgundy = "#400101"        # Dark accent
)

# Group colors for visualizations
default_group_colors <- c(
  "#449CA6", "#A60303", "#012326", "#A0D9D9",
  "#6B8E8E", "#8B3A3A", "#2D5A5A", "#C45050"
)

# Heatmap diverging colors (teal to white to red)
heatmap_colors <- c("#012326", "#449CA6", "#A0D9D9", "white", "#C45050", "#A60303", "#400101")

# ============================================================
# UI
# ============================================================

ui <- dashboardPage(
  skin = "black",  # Use black skin as base, we'll override with custom CSS

  # Header
  dashboardHeader(
    title = span(
      icon("dna", class = "fa-lg"),
      " Super-Pathway Analysis",
      style = "font-size: 16px; font-weight: 600; letter-spacing: 0.5px;"
    ),
    titleWidth = 300
  ),

  # Sidebar
  dashboardSidebar(
    width = 300,
    sidebarMenu(
      id = "sidebar",

      menuItem("About", tabName = "about", icon = icon("flask")),
      menuItem("Upload & Analyze", tabName = "upload", icon = icon("cloud-upload-alt")),
      menuItem("Level 1 Analysis", tabName = "heatmap_level1", icon = icon("th")),
      menuItem("Level 2 Analysis", tabName = "heatmap_level2", icon = icon("th-large")),
      menuItem("Lollipop Plots", tabName = "lollipop", icon = icon("chart-bar")),
      menuItem("Pathway Explorer", tabName = "explorer", icon = icon("microscope")),
      menuItem("Download Results", tabName = "download", icon = icon("file-download")),

      hr(style = "border-color: #449CA6; margin: 15px;"),

      # Analysis Parameters section
      div(
        style = "padding: 0 15px;",
        h5(icon("sliders-h"), " Analysis Parameters",
           style = "color: #A0D9D9; font-weight: 600; margin-bottom: 15px; letter-spacing: 0.5px;")
      ),

      selectInput(
        "species",
        label = span(icon("paw"), " Species:"),
        choices = c("Mouse" = "mouse", "Human" = "human"),
        selected = "mouse"
      ),

      selectInput(
        "reactome_version",
        label = span(icon("database"), " Reactome Version:"),
        choices = c("V95 (Current)" = "V95", "V94" = "V94", "V93" = "V93", "V92" = "V92", "V91" = "V91"),
        selected = "V95"
      ),

      numericInput(
        "padj_threshold",
        label = span(icon("filter"), " Adj. P-value threshold:"),
        value = 0.05,
        min = 0.001,
        max = 0.1,
        step = 0.01
      ),

      numericInput(
        "min_effect_size",
        label = span(icon("percentage"), " Min Gene Ratio:"),
        value = 0.2,
        min = 0.05,
        max = 0.5,
        step = 0.05
      ),

      numericInput(
        "min_pathway_size",
        label = span(icon("sitemap"), " Min Pathway Size:"),
        value = 10,
        min = 5,
        max = 50,
        step = 5
      ),

      numericInput(
        "min_de_genes",
        label = span(icon("dna"), " Min DE Genes:"),
        value = 2,
        min = 1,
        max = 10,
        step = 1
      ),

      hr(style = "border-color: #449CA6; margin: 15px;"),

      # Dark Mode Toggle
      div(
        style = "padding: 0 15px;",
        materialSwitch(
          inputId = "dark_mode",
          label = span(icon("moon"), " Dark Mode"),
          status = "info",
          value = FALSE
        )
      ),

      # GitHub and Links section
      div(
        style = "padding: 10px 15px;",
        tags$a(
          href = "https://github.com/anitasalamon/Super-Pathway_Analysis",
          target = "_blank",
          style = "color: #A0D9D9; text-decoration: none; display: flex; align-items: center; font-size: 12px;",
          icon("github", style = "margin-right: 8px; font-size: 16px;"),
          " GitHub Repository"
        )
      ),

      # Version info at bottom of sidebar
      div(
        style = "position: absolute; bottom: 15px; left: 0; right: 0; text-align: center;",
        div(
          style = "color: #449CA6; font-size: 10px; letter-spacing: 1px; text-transform: uppercase;",
          "Version 1.0.0"
        ),
        div(
          style = "color: #A0D9D9; font-size: 9px; margin-top: 3px;",
          "Owens Laboratory | UVA"
        )
      )
    )
  ),

  # Body
  dashboardBody(
    # Custom CSS - Scientific Theme
    tags$head(
      # Google Fonts
      tags$link(href = "https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&family=JetBrains+Mono:wght@400;500&display=swap", rel = "stylesheet"),
      tags$style(HTML("
        /* ===== Base Styles ===== */
        body, .content-wrapper, .right-side, .main-footer {
          font-family: 'Inter', -apple-system, BlinkMacSystemFont, sans-serif;
        }

        /* ===== Header ===== */
        .main-header .logo {
          background: linear-gradient(135deg, #012326 0%, #023535 100%) !important;
          color: #A0D9D9 !important;
          border-bottom: 2px solid #449CA6 !important;
        }
        .main-header .logo:hover {
          background: linear-gradient(135deg, #023535 0%, #012326 100%) !important;
        }
        .main-header .navbar {
          background: linear-gradient(135deg, #012326 0%, #034545 100%) !important;
          border-bottom: 2px solid #449CA6 !important;
        }
        .main-header .sidebar-toggle {
          color: #A0D9D9 !important;
        }
        .main-header .sidebar-toggle:hover {
          background-color: rgba(68, 156, 166, 0.2) !important;
        }

        /* ===== Sidebar ===== */
        .main-sidebar, .left-side {
          background: linear-gradient(180deg, #012326 0%, #011a1c 100%) !important;
        }
        .sidebar-menu > li > a {
          font-size: 13px;
          font-weight: 500;
          color: #A0D9D9 !important;
          border-left: 3px solid transparent;
          transition: all 0.3s ease;
        }
        .sidebar-menu > li > a:hover {
          background-color: rgba(68, 156, 166, 0.15) !important;
          border-left-color: #449CA6;
          color: #ffffff !important;
        }
        .sidebar-menu > li.active > a {
          background: linear-gradient(90deg, rgba(68, 156, 166, 0.3) 0%, transparent 100%) !important;
          border-left-color: #A60303 !important;
          color: #ffffff !important;
        }
        .sidebar-menu > li > a > .fa, .sidebar-menu > li > a > .fas, .sidebar-menu > li > a > .far {
          color: #449CA6;
          width: 25px;
        }
        .sidebar-form, .sidebar-menu > li.header {
          color: #6B8E8E;
        }
        .sidebar .form-control {
          background-color: rgba(68, 156, 166, 0.1);
          border: 1px solid #449CA6;
          color: #A0D9D9;
        }
        .sidebar .form-control:focus {
          border-color: #A0D9D9;
          box-shadow: 0 0 0 2px rgba(160, 217, 217, 0.2);
        }
        .sidebar label {
          color: #A0D9D9 !important;
          font-size: 12px;
          font-weight: 500;
        }

        /* ===== Content Area ===== */
        .content-wrapper {
          background: linear-gradient(135deg, #f0f5f5 0%, #e8f0f0 100%) !important;
        }

        /* ===== Boxes ===== */
        .box {
          border-radius: 12px;
          box-shadow: 0 4px 20px rgba(1, 35, 38, 0.08);
          border: none;
          overflow: hidden;
        }
        .box.box-primary {
          border-top: 4px solid #449CA6;
        }
        .box.box-info {
          border-top: 4px solid #012326;
        }
        .box.box-success {
          border-top: 4px solid #449CA6;
        }
        .box.box-warning {
          border-top: 4px solid #A60303;
        }
        .box.box-danger {
          border-top: 4px solid #400101;
        }
        .box-header {
          background: linear-gradient(135deg, #fafcfc 0%, #f5f9f9 100%);
          border-bottom: 1px solid rgba(68, 156, 166, 0.2) !important;
          padding: 15px 20px;
        }
        .box-header.with-border {
          border-bottom: 2px solid rgba(68, 156, 166, 0.3) !important;
        }
        .box-title {
          font-weight: 600;
          color: #012326;
          font-size: 15px;
          letter-spacing: 0.3px;
        }
        .box-body {
          padding: 20px;
        }

        /* ===== Buttons ===== */
        .btn-primary {
          background: linear-gradient(135deg, #449CA6 0%, #3a8a93 100%);
          border: none;
          font-weight: 500;
          letter-spacing: 0.5px;
          transition: all 0.3s ease;
        }
        .btn-primary:hover {
          background: linear-gradient(135deg, #3a8a93 0%, #449CA6 100%);
          transform: translateY(-1px);
          box-shadow: 0 4px 12px rgba(68, 156, 166, 0.4);
        }
        .btn-success {
          background: linear-gradient(135deg, #449CA6 0%, #012326 100%);
          border: none;
          font-weight: 600;
          letter-spacing: 0.5px;
        }
        .btn-success:hover {
          background: linear-gradient(135deg, #012326 0%, #449CA6 100%);
          transform: translateY(-1px);
          box-shadow: 0 4px 15px rgba(1, 35, 38, 0.4);
        }
        .btn-danger {
          background: linear-gradient(135deg, #A60303 0%, #400101 100%);
          border: none;
        }

        /* ===== Data Tables ===== */
        .dataTables_wrapper {
          font-size: 12px;
        }
        .dataTable thead th {
          background: linear-gradient(135deg, #012326 0%, #023535 100%);
          color: #A0D9D9;
          font-weight: 600;
          border-bottom: 2px solid #449CA6 !important;
        }
        .dataTable tbody tr:hover {
          background-color: rgba(68, 156, 166, 0.08) !important;
        }
        .dataTable tbody tr.selected {
          background-color: rgba(68, 156, 166, 0.2) !important;
        }

        /* ===== Info Boxes ===== */
        .info-box {
          min-height: 90px;
          border-radius: 10px;
          box-shadow: 0 4px 15px rgba(1, 35, 38, 0.1);
        }
        .info-box-icon {
          height: 90px;
          line-height: 90px;
          border-radius: 10px 0 0 10px;
        }
        .info-box-content {
          padding: 12px 15px;
        }
        .bg-aqua { background-color: #449CA6 !important; }
        .bg-teal { background-color: #012326 !important; }
        .bg-red { background-color: #A60303 !important; }

        /* ===== Equations ===== */
        .equation-box {
          background: linear-gradient(135deg, #f8fafa 0%, #f0f5f5 100%);
          border: 1px solid rgba(68, 156, 166, 0.3);
          border-left: 4px solid #449CA6;
          border-radius: 8px;
          padding: 18px 25px;
          margin: 15px 0;
          font-family: 'JetBrains Mono', 'Courier New', monospace;
          font-size: 14px;
          text-align: center;
          color: #012326;
        }
        .equation-label {
          font-weight: 600;
          color: #A60303;
          margin-right: 20px;
          font-family: 'Inter', sans-serif;
        }

        /* ===== Developer Card ===== */
        .developer-card {
          background: linear-gradient(135deg, #012326 0%, #023535 50%, #012326 100%);
          color: #A0D9D9;
          border-radius: 15px;
          padding: 25px;
          margin: 10px 0;
          border: 1px solid rgba(68, 156, 166, 0.3);
          box-shadow: 0 8px 25px rgba(1, 35, 38, 0.3);
        }
        .developer-card h4, .developer-card h5 {
          color: #A0D9D9;
          font-weight: 600;
        }
        .developer-card a {
          color: #449CA6;
          text-decoration: none;
          transition: all 0.2s ease;
        }
        .developer-card a:hover {
          color: #A0D9D9;
          text-decoration: underline;
        }
        .developer-card hr {
          border-color: rgba(68, 156, 166, 0.3);
        }
        .developer-card .fa, .developer-card .fas {
          color: #449CA6;
        }

        /* ===== Hero Section ===== */
        .hero-box {
          background: linear-gradient(135deg, #012326 0%, #023535 50%, #012326 100%);
          border: none !important;
          border-radius: 15px;
          padding: 40px;
          text-align: center;
          position: relative;
          overflow: hidden;
        }
        .hero-box::before {
          content: '';
          position: absolute;
          top: 0;
          left: 0;
          right: 0;
          bottom: 0;
          background: url('data:image/svg+xml,<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 100 100\"><circle cx=\"20\" cy=\"20\" r=\"1\" fill=\"rgba(68,156,166,0.1)\"/><circle cx=\"80\" cy=\"40\" r=\"1.5\" fill=\"rgba(160,217,217,0.1)\"/><circle cx=\"40\" cy=\"70\" r=\"1\" fill=\"rgba(68,156,166,0.1)\"/><circle cx=\"90\" cy=\"80\" r=\"1\" fill=\"rgba(160,217,217,0.08)\"/></svg>');
          opacity: 0.5;
        }
        .hero-title {
          color: #A0D9D9;
          font-size: 2.5em;
          font-weight: 700;
          margin-bottom: 10px;
          text-shadow: 0 2px 10px rgba(0,0,0,0.3);
          position: relative;
        }
        .hero-subtitle {
          color: #449CA6;
          font-size: 1.1em;
          font-weight: 400;
          letter-spacing: 2px;
          text-transform: uppercase;
          position: relative;
        }
        .hero-icon {
          font-size: 3em;
          color: #449CA6;
          margin-bottom: 20px;
          position: relative;
        }

        /* ===== Section Headers ===== */
        .section-header {
          color: #012326;
          font-weight: 600;
          font-size: 1.3em;
          margin: 25px 0 15px 0;
          padding-bottom: 10px;
          border-bottom: 2px solid #449CA6;
          display: flex;
          align-items: center;
        }
        .section-header .fa {
          color: #449CA6;
          margin-right: 10px;
        }

        /* ===== Quick Start Box ===== */
        .quickstart-box {
          background: linear-gradient(135deg, rgba(68, 156, 166, 0.1) 0%, rgba(160, 217, 217, 0.05) 100%);
          border: 1px solid rgba(68, 156, 166, 0.3);
          border-radius: 12px;
          padding: 20px;
        }
        .quickstart-box ol {
          margin: 0;
          padding-left: 25px;
        }
        .quickstart-box li {
          margin: 10px 0;
          color: #012326;
        }

        /* ===== Notifications ===== */
        .shiny-notification {
          position: fixed;
          top: 50%;
          left: 50%;
          transform: translate(-50%, -50%);
          background: #012326;
          color: #A0D9D9;
          border: 1px solid #449CA6;
          border-radius: 10px;
        }
        .progress-bar {
          background: linear-gradient(90deg, #449CA6, #A0D9D9);
        }

        /* ===== Scrollbar ===== */
        ::-webkit-scrollbar {
          width: 8px;
          height: 8px;
        }
        ::-webkit-scrollbar-track {
          background: #f0f5f5;
        }
        ::-webkit-scrollbar-thumb {
          background: #449CA6;
          border-radius: 4px;
        }
        ::-webkit-scrollbar-thumb:hover {
          background: #012326;
        }

        /* ===== File Input ===== */
        .btn-file {
          background: linear-gradient(135deg, #449CA6 0%, #3a8a93 100%);
          border: none;
          color: white;
        }

        /* ===== Select Inputs ===== */
        .selectize-input {
          border: 1px solid rgba(68, 156, 166, 0.3);
          border-radius: 6px;
        }
        .selectize-input.focus {
          border-color: #449CA6;
          box-shadow: 0 0 0 2px rgba(68, 156, 166, 0.2);
        }

        /* ===== Hierarchy SVG Visualization ===== */
        .hierarchy-container {
          max-width: 100%;
          overflow-x: auto;
          padding: 10px;
          background: linear-gradient(135deg, rgba(160, 217, 217, 0.1) 0%, rgba(68, 156, 166, 0.05) 100%);
          border-radius: 12px;
          border: 1px solid rgba(68, 156, 166, 0.2);
        }
        .hierarchy-svg {
          max-width: 100%;
          height: auto;
          min-height: 300px;
        }
        .pathway-cell {
          cursor: pointer;
          transition: all 0.3s ease;
          opacity: 0.9;
        }
        .pathway-cell:hover {
          opacity: 1;
          transform: scale(1.02);
          filter: brightness(1.1);
        }
        .highlight-cell {
          animation: pulse 2s infinite;
        }
        @keyframes pulse {
          0%, 100% { opacity: 0.95; }
          50% { opacity: 1; filter: brightness(1.15); }
        }
        .terminal {
          animation: glow 3s infinite;
        }
        @keyframes glow {
          0%, 100% { filter: drop-shadow(0 0 2px rgba(166, 3, 3, 0.3)); }
          50% { filter: drop-shadow(0 0 8px rgba(166, 3, 3, 0.6)); }
        }
        .arrow-group {
          animation: arrowPulse 2s infinite;
        }
        @keyframes arrowPulse {
          0%, 100% { opacity: 0.7; }
          50% { opacity: 1; }
        }
        .arrow-line {
          stroke-dasharray: 10;
          animation: arrowFlow 1s linear infinite;
        }
        @keyframes arrowFlow {
          from { stroke-dashoffset: 20; }
          to { stroke-dashoffset: 0; }
        }
        .gene-indicator {
          animation: fadeInOut 3s infinite;
        }
        @keyframes fadeInOut {
          0%, 100% { opacity: 0.7; }
          50% { opacity: 1; }
        }
        .level1-group, .level2-group, .level3-group {
          transition: all 0.3s ease;
        }
        .level1-group:hover, .level2-group:hover, .level3-group:hover {
          transform: scale(1.01);
        }

        /* ===== Dark Mode Styles ===== */
        body.dark-mode .content-wrapper {
          background: linear-gradient(135deg, #1a1a2e 0%, #16213e 100%) !important;
        }
        body.dark-mode .box {
          background-color: #1a1a2e;
          border-color: #449CA6;
        }
        body.dark-mode .box-header {
          background: linear-gradient(135deg, #16213e 0%, #1a1a2e 100%);
          border-bottom: 1px solid rgba(68, 156, 166, 0.3) !important;
        }
        body.dark-mode .box-title {
          color: #A0D9D9;
        }
        body.dark-mode .box-body {
          color: #e0e0e0;
        }
        body.dark-mode .box-body p, body.dark-mode .box-body li {
          color: #c0c0c0;
        }
        body.dark-mode .section-header {
          color: #A0D9D9;
        }
        body.dark-mode .equation-box {
          background: linear-gradient(135deg, #1a1a2e 0%, #16213e 100%);
          border-color: rgba(68, 156, 166, 0.4);
          color: #A0D9D9;
        }
        body.dark-mode .quickstart-box {
          background: linear-gradient(135deg, rgba(68, 156, 166, 0.15) 0%, rgba(22, 33, 62, 0.5) 100%);
          border-color: rgba(68, 156, 166, 0.3);
        }
        body.dark-mode .quickstart-box li {
          color: #c0c0c0;
        }
        body.dark-mode .hierarchy-container {
          background: linear-gradient(135deg, rgba(26, 26, 46, 0.8) 0%, rgba(22, 33, 62, 0.8) 100%);
          border-color: rgba(68, 156, 166, 0.3);
        }
        body.dark-mode .dataTable thead th {
          background: linear-gradient(135deg, #012326 0%, #023535 100%);
        }
        body.dark-mode .dataTable tbody tr {
          background-color: #1a1a2e;
          color: #e0e0e0;
        }
        body.dark-mode .dataTable tbody tr:hover {
          background-color: rgba(68, 156, 166, 0.15) !important;
        }
        body.dark-mode .dataTables_wrapper {
          color: #A0D9D9;
        }
        body.dark-mode .dataTables_filter input,
        body.dark-mode .dataTables_length select {
          background-color: #16213e;
          color: #A0D9D9;
          border: 1px solid #449CA6;
        }
        body.dark-mode .info-box {
          background-color: #1a1a2e;
        }
        body.dark-mode .info-box-content {
          color: #e0e0e0;
        }
        body.dark-mode ::-webkit-scrollbar-track {
          background: #1a1a2e;
        }
        body.dark-mode h1, body.dark-mode h2, body.dark-mode h3,
        body.dark-mode h4, body.dark-mode h5, body.dark-mode h6 {
          color: #A0D9D9;
        }
        body.dark-mode a {
          color: #449CA6;
        }
        body.dark-mode .form-control {
          background-color: #16213e;
          color: #A0D9D9;
          border-color: #449CA6;
        }
        body.dark-mode .selectize-input {
          background-color: #16213e;
          color: #A0D9D9;
          border-color: #449CA6;
        }
        body.dark-mode .selectize-dropdown {
          background-color: #1a1a2e;
          color: #A0D9D9;
          border-color: #449CA6;
        }
        body.dark-mode .selectize-dropdown-content .option {
          color: #A0D9D9;
        }
        body.dark-mode .selectize-dropdown-content .option:hover,
        body.dark-mode .selectize-dropdown-content .option.active {
          background-color: rgba(68, 156, 166, 0.3);
        }
      ")),
      # Dark mode toggle script
      tags$script(HTML("
        Shiny.addCustomMessageHandler('toggleDarkMode', function(isDark) {
          if (isDark) {
            document.body.classList.add('dark-mode');
          } else {
            document.body.classList.remove('dark-mode');
          }
        });
      "))
    ),

    tabItems(
      # ============================================================
      # Tab 0: About
      # ============================================================
      tabItem(
        tabName = "about",

        # Hero Section
        fluidRow(
          column(
            width = 12,
            div(
              class = "hero-box",
              div(class = "hero-icon", icon("dna")),
              h1(class = "hero-title", "Super-Pathway Analysis"),
              p(class = "hero-subtitle", "Hierarchical Pathway Enrichment Analysis")
            )
          )
        ),

        br(),

        # Pathway Hierarchy Visualization
        fluidRow(
          box(
            title = span(icon("project-diagram"), " Pathway Hierarchy Concept"),
            status = "primary",
            solidHeader = TRUE,
            width = 12,
            collapsible = TRUE,

            fluidRow(
              column(
                width = 12,
                div(
                  style = "text-align: center; padding: 20px;",
                  p(style = "color: #012326; font-size: 14px; margin-bottom: 20px;",
                    "Super-pathway analysis leverages the hierarchical structure of the ",
                    tags$a(href = "https://reactome.org/PathwayBrowser/#/", "Reactome Pathway Database",
                           target = "_blank", style = "color: #449CA6; font-weight: 600;"),
                    ". Click through the levels below to see how pathways are organized:"),

                  # Animated SVG Hierarchy Diagram
                  HTML('
                    <div class="hierarchy-container">
                      <svg viewBox="0 0 900 320" class="hierarchy-svg">
                        <!-- Definitions for gradients and filters -->
                        <defs>
                          <linearGradient id="tealGrad" x1="0%" y1="0%" x2="100%" y2="100%">
                            <stop offset="0%" style="stop-color:#449CA6;stop-opacity:1" />
                            <stop offset="100%" style="stop-color:#012326;stop-opacity:1" />
                          </linearGradient>
                          <linearGradient id="lightTealGrad" x1="0%" y1="0%" x2="100%" y2="100%">
                            <stop offset="0%" style="stop-color:#A0D9D9;stop-opacity:1" />
                            <stop offset="100%" style="stop-color:#449CA6;stop-opacity:1" />
                          </linearGradient>
                          <linearGradient id="redGrad" x1="0%" y1="0%" x2="100%" y2="100%">
                            <stop offset="0%" style="stop-color:#A60303;stop-opacity:1" />
                            <stop offset="100%" style="stop-color:#400101;stop-opacity:1" />
                          </linearGradient>
                          <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
                            <feDropShadow dx="2" dy="2" stdDeviation="3" flood-opacity="0.3"/>
                          </filter>
                        </defs>

                        <!-- Level Labels -->
                        <text x="150" y="25" fill="#012326" font-size="14" font-weight="600" text-anchor="middle">LEVEL 1</text>
                        <text x="150" y="42" fill="#449CA6" font-size="11" text-anchor="middle">Super-pathways</text>

                        <text x="450" y="25" fill="#012326" font-size="14" font-weight="600" text-anchor="middle">LEVEL 2</text>
                        <text x="450" y="42" fill="#449CA6" font-size="11" text-anchor="middle">Sub-pathways</text>

                        <text x="750" y="25" fill="#012326" font-size="14" font-weight="600" text-anchor="middle">LEVEL 3</text>
                        <text x="750" y="42" fill="#449CA6" font-size="11" text-anchor="middle">Terminal Pathways</text>

                        <!-- Level 1: Super-pathways (Voronoi-style cells) -->
                        <g class="level1-group" filter="url(#shadow)">
                          <polygon points="50,70 130,55 180,90 170,140 100,160 40,130" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Signal Transduction</title>
                          </polygon>
                          <text x="105" y="110" fill="white" font-size="9" text-anchor="middle" font-weight="500">Signal</text>
                          <text x="105" y="122" fill="white" font-size="9" text-anchor="middle" font-weight="500">Transduction</text>

                          <polygon points="180,90 250,60 280,100 260,150 170,140" fill="url(#lightTealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell highlight-cell">
                            <title>Metabolism (Selected)</title>
                          </polygon>
                          <text x="215" y="105" fill="#012326" font-size="10" text-anchor="middle" font-weight="700">Metabolism</text>

                          <polygon points="40,130 100,160 90,210 30,200" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Immune System</title>
                          </polygon>
                          <text x="65" y="180" fill="white" font-size="8" text-anchor="middle">Immune</text>
                          <text x="65" y="190" fill="white" font-size="8" text-anchor="middle">System</text>

                          <polygon points="100,160 170,140 200,180 180,230 90,210" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Cell Cycle</title>
                          </polygon>
                          <text x="145" y="190" fill="white" font-size="9" text-anchor="middle">Cell Cycle</text>

                          <polygon points="170,140 260,150 250,200 200,180" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Hemostasis</title>
                          </polygon>
                          <text x="220" y="175" fill="white" font-size="8" text-anchor="middle">Hemostasis</text>

                          <polygon points="130,55 180,90 170,140 100,160 90,210 130,240 200,260 250,230 260,150 280,100 250,60 180,50" fill="none" stroke="#012326" stroke-width="2" stroke-dasharray="5,3" opacity="0.3"/>
                        </g>

                        <!-- Arrow 1 -->
                        <g class="arrow-group">
                          <line x1="285" y1="150" x2="340" y2="150" stroke="#449CA6" stroke-width="3" class="arrow-line"/>
                          <polygon points="340,145 355,150 340,155" fill="#449CA6" class="arrow-head"/>
                          <text x="312" y="140" fill="#449CA6" font-size="9" text-anchor="middle">zoom</text>
                        </g>

                        <!-- Level 2: Sub-pathways within Metabolism -->
                        <g class="level2-group" filter="url(#shadow)">
                          <polygon points="360,60 420,55 470,85 460,130 400,145 350,120" fill="url(#lightTealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell highlight-cell">
                            <title>Metabolism of lipids (Selected)</title>
                          </polygon>
                          <text x="405" y="95" fill="#012326" font-size="8" text-anchor="middle" font-weight="600">Metabolism</text>
                          <text x="405" y="107" fill="#012326" font-size="8" text-anchor="middle" font-weight="600">of lipids</text>

                          <polygon points="470,85 530,70 560,110 540,150 460,130" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Biological oxidations</title>
                          </polygon>
                          <text x="505" y="110" fill="white" font-size="7" text-anchor="middle">Biological</text>
                          <text x="505" y="120" fill="white" font-size="7" text-anchor="middle">oxidations</text>

                          <polygon points="350,120 400,145 390,190 340,180" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Carbohydrate metabolism</title>
                          </polygon>
                          <text x="370" y="155" fill="white" font-size="6" text-anchor="middle">Carbohydrate</text>
                          <text x="370" y="165" fill="white" font-size="6" text-anchor="middle">metabolism</text>

                          <polygon points="400,145 460,130 480,170 450,200 390,190" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Amino acid metabolism</title>
                          </polygon>
                          <text x="435" y="165" fill="white" font-size="7" text-anchor="middle">Amino acid</text>
                          <text x="435" y="175" fill="white" font-size="7" text-anchor="middle">metabolism</text>

                          <polygon points="460,130 540,150 520,195 480,170" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Nucleotide metabolism</title>
                          </polygon>
                          <text x="500" y="165" fill="white" font-size="6" text-anchor="middle">Nucleotide</text>
                          <text x="500" y="175" fill="white" font-size="6" text-anchor="middle">metabolism</text>

                          <polygon points="390,190 450,200 440,240 380,230" fill="url(#tealGrad)" stroke="#012326" stroke-width="1" class="pathway-cell">
                            <title>Integration of energy</title>
                          </polygon>
                          <text x="415" y="218" fill="white" font-size="6" text-anchor="middle">Energy</text>
                        </g>

                        <!-- Arrow 2 -->
                        <g class="arrow-group">
                          <line x1="565" y1="150" x2="620" y2="150" stroke="#449CA6" stroke-width="3" class="arrow-line"/>
                          <polygon points="620,145 635,150 620,155" fill="#449CA6" class="arrow-head"/>
                          <text x="592" y="140" fill="#449CA6" font-size="9" text-anchor="middle">zoom</text>
                        </g>

                        <!-- Level 3: Terminal Pathways within Metabolism of lipids -->
                        <g class="level3-group" filter="url(#shadow)">
                          <polygon points="650,55 700,50 740,75 730,115 680,125 640,100" fill="url(#redGrad)" stroke="#400101" stroke-width="1" class="pathway-cell terminal">
                            <title>Fatty acid metabolism (Terminal - has genes)</title>
                          </polygon>
                          <text x="690" y="85" fill="white" font-size="7" text-anchor="middle" font-weight="500">Fatty acid</text>
                          <text x="690" y="95" fill="white" font-size="7" text-anchor="middle" font-weight="500">metabolism</text>

                          <polygon points="740,75 800,60 840,90 820,130 730,115" fill="url(#redGrad)" stroke="#400101" stroke-width="1" class="pathway-cell terminal">
                            <title>Sphingolipid metabolism (Terminal)</title>
                          </polygon>
                          <text x="785" y="95" fill="white" font-size="7" text-anchor="middle">Sphingolipid</text>
                          <text x="785" y="105" fill="white" font-size="7" text-anchor="middle">metabolism</text>

                          <polygon points="640,100 680,125 670,165 630,155" fill="url(#redGrad)" stroke="#400101" stroke-width="1" class="pathway-cell terminal">
                            <title>Phospholipid metabolism (Terminal)</title>
                          </polygon>
                          <text x="655" y="135" fill="white" font-size="6" text-anchor="middle">Phospholipid</text>

                          <polygon points="680,125 730,115 750,150 720,180 670,165" fill="url(#redGrad)" stroke="#400101" stroke-width="1" class="pathway-cell terminal">
                            <title>Triglyceride metabolism (Terminal)</title>
                          </polygon>
                          <text x="710" y="150" fill="white" font-size="7" text-anchor="middle">Triglyceride</text>

                          <polygon points="730,115 820,130 810,170 750,150" fill="url(#redGrad)" stroke="#400101" stroke-width="1" class="pathway-cell terminal">
                            <title>Steroid metabolism (Terminal)</title>
                          </polygon>
                          <text x="775" y="145" fill="white" font-size="7" text-anchor="middle">Steroid</text>

                          <polygon points="670,165 720,180 710,220 660,210" fill="url(#redGrad)" stroke="#400101" stroke-width="1" class="pathway-cell terminal">
                            <title>Ketone body metabolism (Terminal)</title>
                          </polygon>
                          <text x="690" y="195" fill="white" font-size="6" text-anchor="middle">Ketone</text>

                          <polygon points="720,180 810,170 800,220 710,220" fill="url(#redGrad)" stroke="#400101" stroke-width="1" class="pathway-cell terminal">
                            <title>Lipid particle organization (Terminal)</title>
                          </polygon>
                          <text x="760" y="200" fill="white" font-size="6" text-anchor="middle">Lipid particle</text>
                        </g>

                        <!-- Gene ratio indicator on terminal -->
                        <g class="gene-indicator">
                          <rect x="845" y="80" width="50" height="40" rx="5" fill="#012326" opacity="0.9"/>
                          <text x="870" y="95" fill="#A0D9D9" font-size="8" text-anchor="middle">GR = 0.25</text>
                          <text x="870" y="108" fill="#449CA6" font-size="7" text-anchor="middle">5/20 genes</text>
                          <line x1="840" y1="100" x2="845" y2="100" stroke="#A0D9D9" stroke-width="1"/>
                        </g>

                        <!-- Legend -->
                        <g class="legend" transform="translate(30, 260)">
                          <rect x="0" y="0" width="180" height="55" rx="8" fill="white" stroke="#012326" stroke-width="1" opacity="0.95"/>
                          <text x="90" y="15" fill="#012326" font-size="10" font-weight="600" text-anchor="middle">Legend</text>

                          <rect x="10" y="22" width="15" height="12" fill="url(#tealGrad)" rx="2"/>
                          <text x="30" y="32" fill="#012326" font-size="8">Super/Sub-pathway</text>

                          <rect x="10" y="38" width="15" height="12" fill="url(#redGrad)" rx="2"/>
                          <text x="30" y="48" fill="#012326" font-size="8">Terminal (genes assigned)</text>

                          <rect x="110" y="22" width="15" height="12" fill="url(#lightTealGrad)" stroke="#449CA6" stroke-width="2" rx="2"/>
                          <text x="130" y="32" fill="#012326" font-size="8">Selected</text>
                        </g>

                        <!-- Reactome attribution -->
                        <text x="880" y="310" fill="#6B8E8E" font-size="8" text-anchor="end" font-style="italic">
                          Inspired by Reactome Reacfoam
                        </text>
                      </svg>
                    </div>
                  '),

                  # Link to Reactome
                  div(
                    style = "margin-top: 15px;",
                    tags$a(
                      href = "https://reactome.org/PathwayBrowser/#/",
                      target = "_blank",
                      class = "btn btn-primary",
                      style = "background: linear-gradient(135deg, #449CA6 0%, #012326 100%); border: none;",
                      icon("external-link-alt"), " Explore Reactome Pathway Browser"
                    )
                  )
                )
              )
            )
          )
        ),

        br(),

        fluidRow(
          # Methodology box
          box(
            title = span(icon("calculator"), " Methodology"),
            status = "info",
            solidHeader = TRUE,
            width = 8,

            div(class = "section-header", icon("chart-line"), "Gene Ratio Calculations"),
            p("Using the abbreviation ", tags$b("GR"), " for 'gene ratio', for each terminal pathway
              (not as a parent or group of pathways), we calculate the following metrics:"),

            h5(icon("arrow-up", style = "color: #449CA6;"), " 1. Upregulated Gene Ratio (GR-UP)"),
            p("Represents the proportion of upregulated genes in the pathway:"),
            div(class = "equation-box",
                span(class = "equation-label", "Eq. 1"),
                HTML("GR-UP<sub>X</sub> = (# Upregulated Genes) / Pathway Size<sub>X</sub>")
            ),

            h5(icon("arrow-down", style = "color: #A60303;"), " 2. Downregulated Gene Ratio (GR-DOWN)"),
            p("Represents the proportion of downregulated genes (expressed as negative value):"),
            div(class = "equation-box",
                span(class = "equation-label", "Eq. 2"),
                HTML("GR-DOWN<sub>X</sub> = (-1) &times; (# Downregulated Genes) / Pathway Size<sub>X</sub>")
            ),

            h5(icon("equals", style = "color: #012326;"), " 3. Net Gene Ratio (GR)"),
            p("Represents overall pathway regulation, defined as the sum of GR-UP and GR-DOWN:"),
            div(class = "equation-box",
                span(class = "equation-label", "Eq. 3"),
                HTML("GR<sub>X</sub> = GR-UP<sub>X</sub> + GR-DOWN<sub>X</sub>")
            ),

            h5(icon("divide", style = "color: #449CA6;"), " 4. Mean Gene Ratio (MGR)"),
            p("For any super-pathway X or non-terminal sub-pathway, MGR represents the
              summation of the net gene ratio for each sub-pathway Y divided by the
              number of sub-pathways belonging to X:"),
            div(class = "equation-box",
                span(class = "equation-label", "Eq. 4"),
                HTML("MGR<sub>X</sub> = (&Sigma; GR<sub>Y</sub>) / n &nbsp;&nbsp; where {Y<sub>1</sub>, Y<sub>2</sub>, ..., Y<sub>n</sub>} &isin; X")
            ),

            h5(icon("plus", style = "color: #A60303;"), " 5. Sum of Gene Ratios (SGR)"),
            p("Represents the total sum of gene ratios across sub-pathways. This can be
              calculated for GR-UP, GR-DOWN, or net GR:"),
            div(class = "equation-box",
                span(class = "equation-label", "Eq. 5"),
                HTML("SGR<sub>X</sub> = &Sigma; GR<sub>Y</sub> &nbsp;&nbsp; where {Y<sub>1</sub>, Y<sub>2</sub>, ..., Y<sub>n</sub>} &isin; X")
            ),

            div(class = "section-header", icon("sitemap"), "Pathway Hierarchy"),
            p("Super-pathway analysis uses the Reactome database hierarchical structure:"),
            tags$ul(
              tags$li(tags$b("Super-pathways (P1):"), " Top-level categories (e.g., Signal Transduction, Metabolism, Immune System)"),
              tags$li(tags$b("Sub-pathways (C1):"), " Direct children of super-pathways (e.g., Death Receptor Signaling under Signal Transduction)"),
              tags$li(tags$b("Terminal pathways (CAll):"), " Specific pathways with gene annotations where gene ratios are calculated")
            ),

            div(class = "section-header", icon("filter"), "Filtering Criteria"),
            p("Pathways are considered significantly changed if:"),
            tags$ol(
              tags$li("Pathway size >= minimum pathway size (default: 10 genes)"),
              tags$li("At least minimum DE genes are present in the pathway (default: 2)"),
              tags$li("GR-UP >= threshold OR |GR-DOWN| >= threshold (default: 0.2)")
            ),
            div(
              style = "background: rgba(166, 3, 3, 0.08); border-left: 3px solid #A60303; padding: 12px 15px; border-radius: 0 8px 8px 0; margin-top: 15px;",
              tags$em(icon("info-circle", style = "color: #A60303;"),
                      " Note: UP and DOWN gene ratios are filtered independently - a pathway can have
                significant upregulation without significant downregulation and vice versa.")
            ),

            div(class = "section-header", icon("database"), "Data Source"),
            p("Pathway annotations are obtained directly from the ",
              tags$a(href = "https://reactome.org", "Reactome Pathway Database", target = "_blank",
                     style = "color: #449CA6; font-weight: 600;"),
              " (current version: 95).")
          ),

          # Developer info box
          column(
            width = 4,
            div(class = "developer-card",
                h4(icon("university"), " Developed at"),
                p(
                  tags$a(href = "https://www.cvrc.virginia.edu/Owens/",
                         "Gary K. Owens Laboratory", target = "_blank",
                         style = "font-size: 1.1em; font-weight: 600;"),
                  tags$br(),
                  span(style = "color: #6B8E8E;", "Robert M. Berne Cardiovascular Research Center"),
                  tags$br(),
                  span(style = "color: #6B8E8E;", "University of Virginia")
                ),

                hr(),

                h5(icon("users"), " Lead Developers"),

                div(style = "margin: 15px 0;",
                    p(style = "margin-bottom: 5px;",
                      tags$b("Anita Salamon, PhD")),
                    p(style = "font-size: 0.9em;",
                      tags$a(href = "mailto:as3gd@virginia.edu",
                             icon("envelope"), " as3gd@virginia.edu", target = "_blank"),
                      tags$br(),
                      tags$a(href = "https://scholar.google.com/citations?user=5SLvIw0AAAAJ&hl=en&inst=13751854044476728232",
                             icon("graduation-cap"), " Google Scholar", target = "_blank"))
                ),

                div(style = "margin: 15px 0;",
                    p(style = "margin-bottom: 5px;",
                      tags$b("Vlad Serbulea, PhD")),
                    p(style = "font-size: 0.9em;",
                      tags$a(href = "mailto:vs9ck@virginia.edu",
                             icon("envelope"), " vs9ck@virginia.edu", target = "_blank"),
                      tags$br(),
                      tags$a(href = "https://scholar.google.com/citations?user=Jb7HzpMAAAAJ&hl=en&inst=13751854044476728232",
                             icon("graduation-cap"), " Google Scholar", target = "_blank"))
                )
            ),

            br(),

            box(
              title = span(icon("rocket"), " Quick Start"),
              status = "primary",
              solidHeader = TRUE,
              width = 12,

              div(class = "quickstart-box",
                  tags$ol(
                    tags$li("Navigate to ", tags$b("Upload & Analyze"), " tab"),
                    tags$li("Upload your DE result file(s) in CSV format"),
                    tags$li("Adjust analysis parameters in the sidebar"),
                    tags$li("Click ", tags$b("Run Analysis"), " to process"),
                    tags$li("Explore results via Heatmap, Lollipop, and Explorer tabs")
                  )
              )
            ),

            box(
              title = span(icon("quote-left"), " Citation"),
              status = "info",
              solidHeader = TRUE,
              width = 12,
              collapsible = TRUE,
              collapsed = TRUE,

              p("If you use this tool in your research, please cite:"),
              p(tags$em("[Citation information will be added upon publication]"))
            )
          )
        )
      ),

      # ============================================================
      # Tab 1: Upload & Analyze
      # ============================================================
      tabItem(
        tabName = "upload",

        fluidRow(
          box(
            title = "Upload Differential Expression Files",
            status = "primary",
            solidHeader = TRUE,
            width = 6,

            fileInput(
              "de_files",
              "Choose CSV/Excel File(s):",
              multiple = TRUE,
              accept = c(".csv", ".xlsx", ".xls", ".txt", ".tsv")
            ),

            helpText(
              "Upload one or more DE result files. Each file should contain:",
              tags$ul(
                tags$li("Gene column (gene, symbol, gene_symbol, etc.)"),
                tags$li("Log2 fold change column (log2FC, avg_log2FC, etc.)"),
                tags$li("Adjusted p-value column (padj, p_val_adj, FDR, etc.)")
              )
            ),

            hr(),

            textInput(
              "group_names",
              "Group names (comma-separated, optional):",
              placeholder = "e.g., Treatment1, Treatment2, Control"
            ),

            helpText("Leave empty to use file names as group names."),

            hr(),

            actionButton(
              "run_analysis",
              "Run Analysis",
              icon = icon("play"),
              class = "btn-success btn-lg",
              style = "width: 100%;"
            )
          ),

          box(
            title = "Analysis Status",
            status = "info",
            solidHeader = TRUE,
            width = 6,

            verbatimTextOutput("analysis_log"),

            hr(),

            uiOutput("analysis_summary_boxes")
          )
        ),

        fluidRow(
          box(
            title = "Uploaded Files Preview",
            status = "primary",
            width = 12,
            collapsible = TRUE,
            collapsed = TRUE,

            DT::dataTableOutput("uploaded_preview")
          )
        )
      ),

      # ============================================================
      # Tab 2: Heatmap
      # ============================================================
      # Level 1 Analysis Tab (Super-pathways)
      # ============================================================
      tabItem(
        tabName = "heatmap_level1",

        # Common controls for all visualizations
        fluidRow(
          box(
            title = span(icon("sliders-h"), " Level 1 Analysis Options"),
            status = "primary",
            solidHeader = TRUE,
            width = 12,

            fluidRow(
              column(
                width = 2,
                selectInput(
                  "l1_group",
                  "Select Group:",
                  choices = NULL
                )
              ),
              column(
                width = 2,
                selectInput(
                  "l1_direction_filter",
                  "Direction:",
                  choices = c("All" = "all", "UP only" = "up", "DOWN only" = "down")
                )
              ),
              column(
                width = 2,
                sliderInput(
                  "l1_min_pathways",
                  "Min Pathways per Super-pathway:",
                  min = 1, max = 10, value = 1, step = 1
                )
              ),
              column(
                width = 2,
                sliderInput(
                  "l1_max_pathways",
                  "Max Pathways per Super-pathway:",
                  min = 5, max = 50, value = 20, step = 5
                )
              ),
              column(
                width = 2,
                checkboxInput("l1_show_values", "Show Values", value = TRUE)
              )
            ),
            fluidRow(
              column(
                width = 4,
                spectrumInput(
                  inputId = "l1_sp_color",
                  label = "Super-pathway Color Palette:",
                  choices = list(
                    list("#66C2A5", "#FC8D62", "#8DA0CB", "#E78AC3",
                         "#A6D854", "#FFD92F", "#E5C494", "#B3B3B3"),
                    list("#E41A1C", "#377EB8", "#4DAF4A", "#984EA3",
                         "#FF7F00", "#FFFF33", "#A65628", "#F781BF"),
                    list("#1B9E77", "#D95F02", "#7570B3", "#E7298A",
                         "#66A61E", "#E6AB02", "#A6761D", "#666666")
                  ),
                  selected = "#66C2A5",
                  options = list(`toggle-palette-more-text` = "More colors")
                )
              ),
              column(
                width = 4,
                div(
                  style = "margin-top: 25px;",
                  actionButton(
                    "l1_customize_colors",
                    label = span(icon("palette"), " Customize Individual Colors"),
                    class = "btn-info"
                  )
                )
              )
            )
          )
        ),

        # Tabbed visualizations
        fluidRow(
          tabBox(
            id = "l1_viz_tabs",
            width = 12,

            # Tab 1: Heatmap
            tabPanel(
              title = span(icon("th"), " Heatmap"),
              value = "heatmap",

              fluidRow(
                column(
                  width = 3,
                  selectInput(
                    "l1_net_value",
                    "Display Value:",
                    choices = c(
                      "Mean Gene Ratio" = "mean_gr",
                      "Sum of Gene Ratios" = "sum_gr",
                      "Pathway Count" = "n_pathways"
                    ),
                    selected = "mean_gr"
                  )
                ),
                column(
                  width = 2,
                  sliderInput(
                    "l1_heatmap_height",
                    "Plot Height (px):",
                    min = 300, max = 800, value = 400, step = 50
                  )
                ),
                column(
                  width = 2,
                  sliderInput(
                    "l1_heatmap_width",
                    "Plot Width (px):",
                    min = 400, max = 1200, value = 800, step = 50
                  )
                ),
                column(
                  width = 3,
                  div(
                    style = "margin-top: 25px;",
                    downloadButton("download_l1_heatmap", "Download Plot",
                                   class = "btn-primary")
                  )
                )
              ),
              hr(),
              h4("Net Gene Ratios"),
              uiOutput("l1_net_heatmap_ui"),
              hr(),
              fluidRow(
                column(
                  width = 6,
                  h4(icon("arrow-up"), " Upregulated"),
                  selectInput(
                    "l1_up_value",
                    "Display Value:",
                    choices = c(
                      "Mean UP Gene Ratio" = "mean_gr_up",
                      "Sum of UP Gene Ratios" = "sum_gr_up",
                      "UP Pathway Count" = "n_pathways_up"
                    ),
                    selected = "mean_gr_up"
                  ),
                  uiOutput("l1_up_heatmap_ui")
                ),
                column(
                  width = 6,
                  h4(icon("arrow-down"), " Downregulated"),
                  selectInput(
                    "l1_down_value",
                    "Display Value:",
                    choices = c(
                      "Mean DOWN Gene Ratio" = "mean_gr_down",
                      "Sum of DOWN Gene Ratios" = "sum_gr_down",
                      "DOWN Pathway Count" = "n_pathways_down"
                    ),
                    selected = "mean_gr_down"
                  ),
                  uiOutput("l1_down_heatmap_ui")
                )
              )
            ),

            # Tab 2: Faceted Strip Plot
            tabPanel(
              title = span(icon("braille"), " Faceted Strip"),
              value = "strip",

              fluidRow(
                column(
                  width = 3,
                  sliderInput(
                    "l1_strip_height",
                    "Plot Height (px):",
                    min = 400, max = 1200, value = 600, step = 50
                  )
                ),
                column(
                  width = 3,
                  sliderInput(
                    "l1_strip_width",
                    "Plot Width (px):",
                    min = 600, max = 1600, value = 1000, step = 50
                  )
                ),
                column(
                  width = 3,
                  div(
                    style = "margin-top: 25px;",
                    downloadButton("download_l1_strip_pdf", "Download PDF",
                                   class = "btn-primary")
                  )
                )
              ),
              uiOutput("l1_strip_plot_ui")
            )
          )
        )
      ),

      # ============================================================
      # Level 2 Analysis Tab (Sub-pathways)
      # ============================================================
      tabItem(
        tabName = "heatmap_level2",

        # Common controls for all visualizations
        fluidRow(
          box(
            title = span(icon("sliders-h"), " Level 2 Analysis Options"),
            status = "primary",
            solidHeader = TRUE,
            width = 12,

            fluidRow(
              column(
                width = 2,
                selectInput(
                  "l2_group",
                  "Select Group:",
                  choices = NULL
                )
              ),
              column(
                width = 2,
                selectInput(
                  "l2_superpathway",
                  "Super-pathway:",
                  choices = c("All" = "all")
                )
              ),
              column(
                width = 2,
                selectInput(
                  "l2_direction_filter",
                  "Direction:",
                  choices = c("All" = "all", "UP only" = "up", "DOWN only" = "down")
                )
              ),
              column(
                width = 2,
                sliderInput(
                  "l2_min_pathways",
                  "Min Pathways per Sub-pathway:",
                  min = 1, max = 10, value = 1, step = 1
                )
              ),
              column(
                width = 2,
                sliderInput(
                  "l2_max_pathways",
                  "Max Pathways per Sub-pathway:",
                  min = 5, max = 50, value = 20, step = 5
                )
              ),
              column(
                width = 2,
                checkboxInput("l2_show_values", "Show Values", value = TRUE)
              )
            ),
            fluidRow(
              column(
                width = 4,
                spectrumInput(
                  inputId = "l2_subp_color",
                  label = "Sub-pathway Color Palette:",
                  choices = list(
                    list("#66C2A5", "#FC8D62", "#8DA0CB", "#E78AC3",
                         "#A6D854", "#FFD92F", "#E5C494", "#B3B3B3"),
                    list("#E41A1C", "#377EB8", "#4DAF4A", "#984EA3",
                         "#FF7F00", "#FFFF33", "#A65628", "#F781BF"),
                    list("#1B9E77", "#D95F02", "#7570B3", "#E7298A",
                         "#66A61E", "#E6AB02", "#A6761D", "#666666")
                  ),
                  selected = "#66C2A5",
                  options = list(`toggle-palette-more-text` = "More colors")
                )
              ),
              column(
                width = 4,
                div(
                  style = "margin-top: 25px;",
                  actionButton(
                    "l2_customize_colors",
                    label = span(icon("palette"), " Customize Individual Colors"),
                    class = "btn-info"
                  )
                )
              )
            )
          )
        ),

        # Tabbed visualizations
        fluidRow(
          tabBox(
            id = "l2_viz_tabs",
            width = 12,

            # Tab 1: Heatmap
            tabPanel(
              title = span(icon("th"), " Heatmap"),
              value = "heatmap",

              fluidRow(
                column(
                  width = 3,
                  selectInput(
                    "l2_net_value",
                    "Display Value:",
                    choices = c(
                      "Mean Gene Ratio" = "mean_gr",
                      "Sum of Gene Ratios" = "sum_gr",
                      "Pathway Count" = "n_pathways"
                    ),
                    selected = "mean_gr"
                  )
                ),
                column(
                  width = 2,
                  sliderInput(
                    "l2_heatmap_height",
                    "Plot Height (px):",
                    min = 300, max = 800, value = 400, step = 50
                  )
                ),
                column(
                  width = 2,
                  sliderInput(
                    "l2_heatmap_width",
                    "Plot Width (px):",
                    min = 400, max = 1200, value = 800, step = 50
                  )
                ),
                column(
                  width = 3,
                  div(
                    style = "margin-top: 25px;",
                    downloadButton("download_l2_heatmap", "Download Plot",
                                   class = "btn-primary")
                  )
                )
              ),
              hr(),
              h4("Net Gene Ratios"),
              uiOutput("l2_net_heatmap_ui"),
              hr(),
              fluidRow(
                column(
                  width = 6,
                  h4(icon("arrow-up"), " Upregulated"),
                  selectInput(
                    "l2_up_value",
                    "Display Value:",
                    choices = c(
                      "Mean UP Gene Ratio" = "mean_gr_up",
                      "Sum of UP Gene Ratios" = "sum_gr_up",
                      "UP Pathway Count" = "n_pathways_up"
                    ),
                    selected = "mean_gr_up"
                  ),
                  uiOutput("l2_up_heatmap_ui")
                ),
                column(
                  width = 6,
                  h4(icon("arrow-down"), " Downregulated"),
                  selectInput(
                    "l2_down_value",
                    "Display Value:",
                    choices = c(
                      "Mean DOWN Gene Ratio" = "mean_gr_down",
                      "Sum of DOWN Gene Ratios" = "sum_gr_down",
                      "DOWN Pathway Count" = "n_pathways_down"
                    ),
                    selected = "mean_gr_down"
                  ),
                  uiOutput("l2_down_heatmap_ui")
                )
              )
            ),

            # Tab 2: Grouped Lollipop Plot
            tabPanel(
              title = span(icon("chart-bar"), " Grouped Lollipop"),
              value = "lollipop",

              div(
                style = "margin-bottom: 10px;",
                p(
                  icon("info-circle"),
                  " Pathway counts per sub-pathway. Left = downregulated, ",
                  "Right = upregulated. Circle size indicates mean gene ratio.",
                  style = "color: #666; font-size: 12px;"
                )
              ),
              plotlyOutput("l2_grouped_lollipop", height = "800px")
            ),

            # Tab 3: Faceted Strip Plot
            tabPanel(
              title = span(icon("braille"), " Faceted Strip"),
              value = "strip",

              fluidRow(
                column(
                  width = 3,
                  sliderInput(
                    "l2_strip_height",
                    "Plot Height (px):",
                    min = 400, max = 1200, value = 600, step = 50
                  )
                ),
                column(
                  width = 3,
                  sliderInput(
                    "l2_strip_width",
                    "Plot Width (px):",
                    min = 600, max = 1600, value = 1000, step = 50
                  )
                ),
                column(
                  width = 3,
                  div(
                    style = "margin-top: 25px;",
                    downloadButton("download_strip_pdf", "Download PDF",
                                   class = "btn-primary")
                  )
                )
              ),
              uiOutput("l2_strip_plot_ui")
            ),

            # Tab 4: Circular Plot
            tabPanel(
              title = span(icon("circle-notch"), " Circular"),
              value = "circular",

              div(
                style = "margin-bottom: 10px;",
                p(
                  icon("info-circle"),
                  " Circular view with sub-pathways as segments. ",
                  "Bar height shows gene ratio magnitude, color shows direction.",
                  style = "color: #666; font-size: 12px;"
                )
              ),
              plotlyOutput("l2_circular_plot", height = "700px")
            )
          )
        )
      ),

      # ============================================================
      # Tab 3: Lollipop Plots
      # ============================================================
      tabItem(
        tabName = "lollipop",

        fluidRow(
          box(
            title = "Lollipop Plot Options",
            status = "primary",
            solidHeader = TRUE,
            width = 12,

            fluidRow(
              column(
                width = 3,
                selectInput(
                  "lollipop_group",
                  "Select Group:",
                  choices = NULL
                )
              ),
              column(
                width = 3,
                selectInput(
                  "lollipop_superpathway",
                  "Filter by Super-pathway:",
                  choices = c("All" = "all"),
                  selected = "all"
                )
              ),
              column(
                width = 3,
                sliderInput(
                  "lollipop_top_n",
                  "Top N Pathways:",
                  min = 10,
                  max = 100,
                  value = 30,
                  step = 5
                )
              ),
              column(
                width = 3,
                downloadButton("download_lollipop", "Download Plot", class = "btn-primary")
              )
            )
          )
        ),

        fluidRow(
          box(
            title = "Lollipop Plot",
            status = "primary",
            solidHeader = TRUE,
            width = 12,

            plotlyOutput("lollipop_plot", height = "700px")
          )
        )
      ),

      # ============================================================
      # Tab 4: Pathway Explorer
      # ============================================================
      tabItem(
        tabName = "explorer",

        fluidRow(
          box(
            title = "Explore Pathways",
            status = "primary",
            solidHeader = TRUE,
            width = 12,

            fluidRow(
              column(
                width = 4,
                selectInput(
                  "explorer_superpathway",
                  "Super-pathway:",
                  choices = c("All" = "all")
                )
              ),
              column(
                width = 4,
                selectInput(
                  "explorer_group",
                  "Group:",
                  choices = c("All" = "all")
                )
              ),
              column(
                width = 4,
                selectInput(
                  "explorer_direction",
                  "Direction:",
                  choices = c("All" = "all", "UP" = "up", "DOWN" = "down")
                )
              )
            ),

            hr(),

            DT::dataTableOutput("pathway_table")
          )
        ),

        fluidRow(
          box(
            title = "Pathway Details (Click a row above)",
            status = "info",
            solidHeader = TRUE,
            width = 12,
            collapsible = TRUE,

            fluidRow(
              column(
                width = 6,
                h4("Pathway Information"),
                verbatimTextOutput("pathway_details")
              ),
              column(
                width = 6,
                h4("Genes in Pathway"),
                DT::dataTableOutput("pathway_genes")
              )
            )
          )
        )
      ),

      # ============================================================
      # Tab 5: Download Results
      # ============================================================
      tabItem(
        tabName = "download",

        fluidRow(
          box(
            title = "Download Analysis Results",
            status = "primary",
            solidHeader = TRUE,
            width = 6,

            h4("Data Files"),

            downloadButton(
              "download_filtered_csv",
              "Download Filtered Results (CSV)",
              class = "btn-primary btn-block",
              style = "margin-bottom: 10px;"
            ),

            downloadButton(
              "download_all_csv",
              "Download All Pathway Results (CSV)",
              class = "btn-info btn-block",
              style = "margin-bottom: 10px;"
            ),

            downloadButton(
              "download_summary_csv",
              "Download Summary Statistics (CSV)",
              class = "btn-info btn-block"
            ),

            hr(),

            h4("Plots"),

            downloadButton(
              "download_all_plots",
              "Download All Plots (ZIP)",
              class = "btn-success btn-block"
            )
          ),

          box(
            title = "Analysis Summary",
            status = "info",
            solidHeader = TRUE,
            width = 6,

            tableOutput("download_summary_table")
          )
        )
      )
    )
  )
)

# ============================================================
# Server
# ============================================================

server <- function(input, output, session) {

  # Reactive values to store analysis results
  rv <- reactiveValues(
    de_data = NULL,
    results = NULL,
    combined_filtered = NULL,
    combined_all = NULL,
    groups = NULL,
    group_colors = NULL,
    analysis_complete = FALSE,
    log_messages = "",
    # Custom colors for individual pathways
    l1_custom_colors = NULL,
    l2_custom_colors = NULL
  )

  # ============================================================
  # Dark Mode Toggle
  # ============================================================

  observeEvent(input$dark_mode, {
    session$sendCustomMessage('toggleDarkMode', input$dark_mode)
  })

  # ============================================================
  # File Upload Handler
  # ============================================================

  observeEvent(input$de_files, {
    req(input$de_files)

    files <- input$de_files
    de_list <- list()

    for (i in seq_len(nrow(files))) {
      file_path <- files$datapath[i]
      file_name <- tools::file_path_sans_ext(files$name[i])

      # Determine file type and read
      if (grepl("\\.csv$", files$name[i], ignore.case = TRUE)) {
        df <- read.csv(file_path, stringsAsFactors = FALSE)
      } else if (grepl("\\.xlsx?$", files$name[i], ignore.case = TRUE)) {
        if (requireNamespace("readxl", quietly = TRUE)) {
          df <- readxl::read_excel(file_path)
        } else {
          showNotification("Package 'readxl' required for Excel files", type = "error")
          next
        }
      } else if (grepl("\\.(txt|tsv)$", files$name[i], ignore.case = TRUE)) {
        df <- read.delim(file_path, stringsAsFactors = FALSE)
      } else {
        showNotification(paste("Unknown file type:", files$name[i]), type = "warning")
        next
      }

      de_list[[file_name]] <- df
    }

    rv$de_data <- de_list

    # Update group names
    if (nchar(input$group_names) > 0) {
      custom_names <- trimws(strsplit(input$group_names, ",")[[1]])
      if (length(custom_names) == length(de_list)) {
        names(rv$de_data) <- custom_names
      }
    }

    rv$groups <- names(rv$de_data)
    rv$group_colors <- setNames(default_group_colors[seq_along(rv$groups)], rv$groups)

    showNotification(
      paste("Loaded", length(de_list), "file(s)"),
      type = "message"
    )
  })

  # Preview uploaded data
  output$uploaded_preview <- DT::renderDataTable({
    req(rv$de_data)

    # Show first file as preview
    first_df <- rv$de_data[[1]]

    DT::datatable(
      head(first_df, 100),
      options = list(
        scrollX = TRUE,
        pageLength = 10
      ),
      caption = paste("Preview of:", names(rv$de_data)[1], "(first 100 rows)")
    )
  })

  # ============================================================
  # Run Analysis
  # ============================================================

  observeEvent(input$run_analysis, {
    req(rv$de_data)

    rv$log_messages <- ""
    rv$analysis_complete <- FALSE

    # Create progress
    withProgress(message = "Running analysis...", value = 0, {

      all_filtered <- list()
      all_results <- list()

      n_groups <- length(rv$de_data)

      for (i in seq_along(rv$de_data)) {
        group_name <- names(rv$de_data)[i]
        de_data <- rv$de_data[[i]]

        incProgress(1/n_groups, detail = paste("Processing", group_name))

        rv$log_messages <- paste0(rv$log_messages, "\n", "Processing: ", group_name, "...")

        tryCatch({
          results <- run_reactome_analysis(
            de_data = de_data,
            species = input$species,
            reactome_version = input$reactome_version,
            padj_threshold = input$padj_threshold,
            cache_dir = cache_dir,
            output_dir = tempdir(),
            min_pathway_size = input$min_pathway_size,
            min_de_genes = input$min_de_genes,
            min_effect_size = input$min_effect_size,
            group_name = group_name
          )

          all_results[[group_name]] <- results

          filtered <- results$pathway_results_filtered
          filtered$group <- group_name
          all_filtered[[group_name]] <- filtered

          rv$log_messages <- paste0(
            rv$log_messages, "\n  ",
            "Found ", nrow(filtered), " significant pathways"
          )

        }, error = function(e) {
          rv$log_messages <- paste0(rv$log_messages, "\n  ERROR: ", e$message)
          showNotification(paste("Error processing", group_name, ":", e$message), type = "error")
        })
      }

      # Combine results
      rv$results <- all_results
      rv$combined_filtered <- do.call(rbind, all_filtered)

      # Combine all pathway results
      all_pathway_level <- lapply(names(all_results), function(g) {
        df <- all_results[[g]]$pathway_level
        df$group <- g
        df
      })
      rv$combined_all <- do.call(rbind, all_pathway_level)

      rv$analysis_complete <- TRUE

      rv$log_messages <- paste0(
        rv$log_messages, "\n\n",
        "=== Analysis Complete ===\n",
        "Total significant pathways: ", nrow(rv$combined_filtered), "\n",
        "Groups analyzed: ", paste(rv$groups, collapse = ", ")
      )
    })

    # Update UI controls
    updateSelectInput(session, "lollipop_group", choices = rv$groups)
    updateSelectInput(session, "explorer_group", choices = c("All" = "all", setNames(rv$groups, rv$groups)))

    superpathways <- unique(rv$combined_filtered$super_pathway)
    updateSelectInput(session, "lollipop_superpathway",
                      choices = c("All" = "all", setNames(superpathways, superpathways)))
    updateSelectInput(session, "explorer_superpathway",
                      choices = c("All" = "all", setNames(superpathways, superpathways)))
    updateSelectInput(session, "l2_superpathway",
                      choices = c("All" = "all", setNames(superpathways, superpathways)))

    showNotification("Analysis complete!", type = "message")
  })

  # Analysis log output
  output$analysis_log <- renderText({
    rv$log_messages
  })

  # Summary boxes
  output$analysis_summary_boxes <- renderUI({
    req(rv$analysis_complete)

    n_pathways <- nrow(rv$combined_filtered)
    n_groups <- length(rv$groups)
    n_superpathways <- length(unique(rv$combined_filtered$super_pathway))

    fluidRow(
      infoBox("Significant Pathways", n_pathways, icon = icon("chart-line"), color = "blue", width = 4),
      infoBox("Groups", n_groups, icon = icon("layer-group"), color = "green", width = 4),
      infoBox("Super-pathways", n_superpathways, icon = icon("sitemap"), color = "purple", width = 4)
    )
  })

  # ============================================================
  # Level 1 Analysis Tab (Super-pathways)
  # ============================================================

  # Helper function to create super-pathway heatmap
  create_superpathway_heatmap <- function(data, value_col, show_values,
                                          color_scale = "diverging",
                                          title_suffix = "") {
    req(nrow(data) > 0)

    # Order super-pathways by total absolute value
    sp_order <- data %>%
      dplyr::group_by(super_pathway) %>%
      dplyr::summarise(total = sum(abs(display_value), na.rm = TRUE)) %>%
      dplyr::arrange(dplyr::desc(total)) %>%
      dplyr::pull(super_pathway)

    data$super_pathway <- factor(data$super_pathway, levels = rev(sp_order))

    max_val <- max(abs(data$display_value), na.rm = TRUE)
    if (is.na(max_val) || max_val == 0) max_val <- 1

    p <- ggplot(data, aes(x = group, y = super_pathway, fill = display_value,
                          text = paste0(
                            "Super-pathway: ", super_pathway, "\n",
                            "Group: ", group, "\n",
                            "Value: ", round(display_value, 3), "\n",
                            "Pathways: ", n_pathways
                          ))) +
      geom_tile(color = "white", linewidth = 0.5)

    if (show_values) {
      p <- p + geom_text(aes(label = round(display_value, 2)), size = 3)
    }

    # Color scale based on type
    if (color_scale == "diverging") {
      p <- p + scale_fill_gradient2(
        low = "#2166AC", mid = "white", high = "#B2182B",
        midpoint = 0, limits = c(-max_val, max_val),
        name = "Value"
      )
    } else if (color_scale == "up") {
      p <- p + scale_fill_gradient(
        low = "white", high = "#B2182B",
        limits = c(0, max_val),
        name = "Value"
      )
    } else if (color_scale == "down") {
      p <- p + scale_fill_gradient(
        low = "white", high = "#2166AC",
        limits = c(0, max_val),
        name = "Value"
      )
    }

    p <- p +
      labs(x = "Group", y = "Super-pathway") +
      theme_minimal() +
      theme(
        axis.text.x = element_text(angle = 45, hjust = 1),
        axis.text.y = element_text(size = 10),
        panel.grid = element_blank()
      )

    ggplotly(p, tooltip = "text") %>%
      layout(hoverlabel = list(bgcolor = "white"))
  }

  # Level 1: Net Gene Ratios Heatmap
output$l1_net_heatmap <- renderPlotly({
    req(rv$combined_filtered)
    req(nrow(rv$combined_filtered) > 0)

    sp_summary <- rv$combined_filtered %>%
      dplyr::group_by(super_pathway, group) %>%
      dplyr::summarise(
        mean_gr = mean(gene_ratio, na.rm = TRUE),
        sum_gr = sum(gene_ratio, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      )

    value_col <- input$l1_net_value
    sp_summary$display_value <- sp_summary[[value_col]]

    create_superpathway_heatmap(sp_summary, value_col, input$l1_show_values,
                                color_scale = "diverging")
  })

  # Level 1: Upregulated Genes Heatmap
  output$l1_up_heatmap <- renderPlotly({
    req(rv$combined_filtered)
    req(nrow(rv$combined_filtered) > 0)

    sp_summary <- rv$combined_filtered %>%
      dplyr::group_by(super_pathway, group) %>%
      dplyr::summarise(
        mean_gr_up = mean(gene_ratio_up, na.rm = TRUE),
        sum_gr_up = sum(gene_ratio_up, na.rm = TRUE),
        n_pathways_up = sum(gene_ratio_up > 0, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      )

    value_col <- input$l1_up_value
    sp_summary$display_value <- sp_summary[[value_col]]

    create_superpathway_heatmap(sp_summary, value_col, input$l1_show_values,
                                color_scale = "up")
  })

  # Level 1: Downregulated Genes Heatmap
  output$l1_down_heatmap <- renderPlotly({
    req(rv$combined_filtered)
    req(nrow(rv$combined_filtered) > 0)

    sp_summary <- rv$combined_filtered %>%
      dplyr::group_by(super_pathway, group) %>%
      dplyr::summarise(
        mean_gr_down = mean(abs(gene_ratio_down), na.rm = TRUE),
        sum_gr_down = sum(abs(gene_ratio_down), na.rm = TRUE),
        n_pathways_down = sum(gene_ratio_down < 0, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      )

    value_col <- input$l1_down_value
    sp_summary$display_value <- sp_summary[[value_col]]

    create_superpathway_heatmap(sp_summary, value_col, input$l1_show_values,
                                color_scale = "down")
  })

  # Dynamic UI for Level 1 heatmaps with resizable dimensions
  output$l1_net_heatmap_ui <- renderUI({
    height_val <- if (is.null(input$l1_heatmap_height)) 400 else {
      input$l1_heatmap_height
    }
    width_val <- if (is.null(input$l1_heatmap_width)) 800 else {
      input$l1_heatmap_width
    }
    plotlyOutput("l1_net_heatmap",
                 height = paste0(height_val, "px"),
                 width = paste0(width_val, "px"))
  })

  output$l1_up_heatmap_ui <- renderUI({
    height_val <- if (is.null(input$l1_heatmap_height)) 350 else {
      as.integer(input$l1_heatmap_height * 0.875)
    }
    width_val <- if (is.null(input$l1_heatmap_width)) 400 else {
      as.integer(input$l1_heatmap_width * 0.5)
    }
    plotlyOutput("l1_up_heatmap",
                 height = paste0(height_val, "px"),
                 width = "100%")
  })

  output$l1_down_heatmap_ui <- renderUI({
    height_val <- if (is.null(input$l1_heatmap_height)) 350 else {
      as.integer(input$l1_heatmap_height * 0.875)
    }
    width_val <- if (is.null(input$l1_heatmap_width)) 400 else {
      as.integer(input$l1_heatmap_width * 0.5)
    }
    plotlyOutput("l1_down_heatmap",
                 height = paste0(height_val, "px"),
                 width = "100%")
  })

  # ============================================================
  # Level 1 Analysis - Additional Visualizations
  # ============================================================

  # Update Level 1 group choices
  observeEvent(rv$combined_filtered, {
    req(rv$combined_filtered)
    groups <- unique(rv$combined_filtered$group)
    updateSelectInput(session, "l1_group", choices = groups,
                      selected = groups[1])
  })

  # Reactive data for Level 1 plots (faceted strip)
  l1_plot_data <- reactive({
    req(rv$combined_filtered)
    req(input$l1_group)

    df <- rv$combined_filtered %>%
      dplyr::filter(group == input$l1_group)

    if (nrow(df) == 0) return(NULL)

    # Reshape to long format for UP/DOWN
    plot_long <- df %>%
      dplyr::select(super_pathway, pathway,
                    gene_ratio_up, gene_ratio_down, n_de_genes_total) %>%
      tidyr::pivot_longer(
        cols = c(gene_ratio_up, gene_ratio_down),
        names_to = "direction",
        values_to = "gene_ratio"
      ) %>%
      dplyr::filter(!is.na(gene_ratio)) %>%
      dplyr::mutate(
        direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
        abs_ratio = abs(gene_ratio)
      )

    # Apply direction filter
    if (!is.null(input$l1_direction_filter)) {
      if (input$l1_direction_filter == "up") {
        plot_long <- plot_long %>% dplyr::filter(direction == "UP")
      } else if (input$l1_direction_filter == "down") {
        plot_long <- plot_long %>% dplyr::filter(direction == "DOWN")
      }
    }

    if (nrow(plot_long) == 0) return(NULL)

    # Apply min/max pathways per super-pathway
    min_pathways <- if (!is.null(input$l1_min_pathways)) {
      input$l1_min_pathways
    } else {
      1
    }
    max_pathways <- if (!is.null(input$l1_max_pathways)) {
      input$l1_max_pathways
    } else {
      20
    }

    # Filter super-pathways with at least min_pathways
    sp_counts <- plot_long %>%
      dplyr::group_by(super_pathway) %>%
      dplyr::summarise(n = dplyr::n(), .groups = "drop") %>%
      dplyr::filter(n >= min_pathways)

    plot_long <- plot_long %>%
      dplyr::filter(super_pathway %in% sp_counts$super_pathway)

    if (nrow(plot_long) == 0) return(NULL)

    # Limit to top max_pathways per super-pathway
    plot_long <- plot_long %>%
      dplyr::group_by(super_pathway) %>%
      dplyr::arrange(dplyr::desc(abs_ratio)) %>%
      dplyr::slice_head(n = max_pathways) %>%
      dplyr::ungroup()

    plot_long
  })

  # Generate distinct colors for super-pathways (Level 1)
  get_l1_superpathway_colors <- reactive({
    req(l1_plot_data())
    superpaths <- unique(l1_plot_data()$super_pathway)
    n_colors <- length(superpaths)

    if (n_colors == 0) return(NULL)

    # Check for custom colors first
    if (!is.null(rv$l1_custom_colors)) {
      custom <- rv$l1_custom_colors
      # Use custom colors for pathways that have them
      colors <- sapply(superpaths, function(sp) {
        if (sp %in% names(custom) && !is.null(custom[[sp]])) {
          custom[[sp]]
        } else {
          NA
        }
      })
      # Fill in missing colors with generated palette
      missing <- is.na(colors)
      if (any(missing)) {
        n_missing <- sum(missing)
        base_color <- input$l1_sp_color
        if (!is.null(base_color) && base_color != "") {
          base_rgb <- col2rgb(base_color)
          base_hsl <- rgb2hsv(base_rgb)
          hues <- seq(base_hsl[1, 1], base_hsl[1, 1] + 0.8,
                      length.out = n_missing)
          hues <- hues %% 1
          fill_colors <- hsv(hues, base_hsl[2, 1], base_hsl[3, 1])
        } else {
          fill_colors <- RColorBrewer::brewer.pal(
            max(3, n_missing), "Set2"
          )[1:n_missing]
        }
        colors[missing] <- fill_colors
      }
      names(colors) <- superpaths
      return(colors)
    }

    # Use user-selected base color if available
    base_color <- input$l1_sp_color
    if (!is.null(base_color) && base_color != "") {
      # Generate palette based on selected color
      base_rgb <- col2rgb(base_color)
      base_hsl <- rgb2hsv(base_rgb)

      # Generate colors with varied hue
      hues <- seq(base_hsl[1, 1], base_hsl[1, 1] + 0.8, length.out = n_colors)
      hues <- hues %% 1  # Wrap around
      colors <- hsv(hues, base_hsl[2, 1], base_hsl[3, 1])
    } else {
      # Default palette
      if (n_colors <= 8) {
        colors <- RColorBrewer::brewer.pal(max(3, n_colors), "Set2")[1:n_colors]
      } else if (n_colors <= 12) {
        colors <- RColorBrewer::brewer.pal(n_colors, "Set3")
      } else {
        colors <- grDevices::colorRampPalette(
          RColorBrewer::brewer.pal(12, "Set3")
        )(n_colors)
      }
    }
    names(colors) <- superpaths
    colors
  })

  # Modal for Level 1 individual color customization
  observeEvent(input$l1_customize_colors, {
    req(rv$combined_filtered)
    superpaths <- sort(unique(rv$combined_filtered$super_pathway))

    # Get current colors
    current_colors <- get_l1_superpathway_colors()

    # Create color inputs for each super-pathway
    color_inputs <- lapply(seq_along(superpaths), function(i) {
      sp <- superpaths[i]
      current_col <- if (!is.null(current_colors) && sp %in% names(current_colors)) {
        current_colors[[sp]]
      } else {
        "#66C2A5"
      }

      fluidRow(
        column(6, tags$label(sp, style = "font-size: 12px; padding-top: 8px;")),
        column(6, colourInput(
          inputId = paste0("l1_color_", i),
          label = NULL,
          value = current_col,
          showColour = "both"
        ))
      )
    })

    showModal(modalDialog(
      title = span(icon("palette"), " Customize Super-pathway Colors"),
      size = "m",
      div(
        style = "max-height: 400px; overflow-y: auto;",
        color_inputs
      ),
      footer = tagList(
        actionButton("l1_apply_colors", "Apply Colors", class = "btn-primary"),
        actionButton("l1_reset_colors", "Reset to Default", class = "btn-warning"),
        modalButton("Cancel")
      )
    ))
  })

  # Apply custom Level 1 colors
  observeEvent(input$l1_apply_colors, {
    req(rv$combined_filtered)
    superpaths <- sort(unique(rv$combined_filtered$super_pathway))

    custom_colors <- list()
    for (i in seq_along(superpaths)) {
      color_val <- input[[paste0("l1_color_", i)]]
      if (!is.null(color_val)) {
        custom_colors[[superpaths[i]]] <- color_val
      }
    }
    rv$l1_custom_colors <- custom_colors
    removeModal()
  })

  # Reset Level 1 colors
  observeEvent(input$l1_reset_colors, {
    rv$l1_custom_colors <- NULL
    removeModal()
  })

  # Level 1 Plot: Faceted Strip Plot
  output$l1_strip_plot <- renderPlotly({
    plot_long <- l1_plot_data()
    sp_colors <- get_l1_superpathway_colors()

    if (is.null(plot_long) || nrow(plot_long) == 0 || is.null(sp_colors)) {
      return(plotly_empty() %>%
               layout(title = "No data for selected filters"))
    }

    # Create hover text
    plot_long <- plot_long %>%
      dplyr::mutate(
        hover_text = paste0(
          "<b>", pathway, "</b><br>",
          "Super-pathway: ", super_pathway, "<br>",
          "Direction: ", direction, "<br>",
          "Gene Ratio: ", round(gene_ratio, 3)
        )
      )

    p <- ggplot(plot_long, aes(x = super_pathway, y = gene_ratio,
                               text = hover_text)) +
      geom_hline(yintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_jitter(aes(color = super_pathway),
                  shape = 16, size = 4, alpha = 0.7, width = 0.25) +
      scale_color_manual(values = sp_colors, name = "Super-pathways") +
      labs(
        title = paste0("Gene Ratio Distribution by Super-pathway (",
                       input$l1_group, ")"),
        x = "Super-pathway",
        y = "\u2193 DOWNREGULATED | Gene Ratio | UPREGULATED \u2191"
      ) +
      theme_minimal() +
      theme(
        axis.text.x = element_text(angle = 45, hjust = 1, size = 8),
        axis.title.y = element_text(size = 10, face = "bold"),
        panel.grid.major.x = element_blank(),
        legend.position = "right"
      )

    ggplotly(p, tooltip = "text") %>%
      layout(showlegend = TRUE)
  })

  # Dynamic UI for Level 1 Faceted Strip Plot with resizable dimensions
  output$l1_strip_plot_ui <- renderUI({
    height_val <- if (is.null(input$l1_strip_height)) 600 else {
      input$l1_strip_height
    }
    width_val <- if (is.null(input$l1_strip_width)) 1000 else {
      input$l1_strip_width
    }

    plotlyOutput("l1_strip_plot",
                 height = paste0(height_val, "px"),
                 width = paste0(width_val, "px"))
  })

  # Store the ggplot object for PDF download (Level 1)
  l1_strip_ggplot <- reactive({
    plot_long <- l1_plot_data()
    sp_colors <- get_l1_superpathway_colors()

    if (is.null(plot_long) || nrow(plot_long) == 0 || is.null(sp_colors)) {
      return(NULL)
    }

    p <- ggplot(plot_long, aes(x = super_pathway, y = gene_ratio)) +
      geom_hline(yintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_jitter(aes(color = super_pathway),
                  shape = 16, size = 4, alpha = 0.7, width = 0.25) +
      scale_color_manual(values = sp_colors, name = "Super-pathways") +
      labs(
        title = paste0("Gene Ratio Distribution by Super-pathway (",
                       input$l1_group, ")"),
        x = "Super-pathway",
        y = "\u2193 DOWNREGULATED | Gene Ratio | UPREGULATED \u2191"
      ) +
      theme_minimal() +
      theme(
        axis.text.x = element_text(angle = 45, hjust = 1, size = 8),
        axis.title.y = element_text(size = 10, face = "bold"),
        panel.grid.major.x = element_blank(),
        legend.position = "right"
      )

    p
  })

  # PDF download handler for Level 1 Faceted Strip Plot
  output$download_l1_strip_pdf <- downloadHandler(
    filename = function() {
      paste0("faceted_strip_L1_", input$l1_group, "_",
             format(Sys.time(), "%Y%m%d_%H%M%S"), ".pdf")
    },
    content = function(file) {
      p <- l1_strip_ggplot()
      if (!is.null(p)) {
        width_in <- if (is.null(input$l1_strip_width)) 10 else {
          input$l1_strip_width / 100
        }
        height_in <- if (is.null(input$l1_strip_height)) 6 else {
          input$l1_strip_height / 100
        }

        ggsave(file, plot = p, device = "pdf",
               width = width_in, height = height_in, units = "in")
      }
    }
  )

  # ============================================================
  # Level 2 Heatmap Tab (Sub-pathways)
  # ============================================================

  # Helper function to create sub-pathway heatmap
  create_subpathway_heatmap <- function(data, value_col, show_values,
                                        color_scale = "diverging") {
    req(nrow(data) > 0)

    # Order subcategories by total absolute value
    subcat_order <- data %>%
      dplyr::group_by(subcategory) %>%
      dplyr::summarise(total = sum(abs(display_value), na.rm = TRUE)) %>%
      dplyr::arrange(dplyr::desc(total)) %>%
      dplyr::pull(subcategory)

    data$subcategory <- factor(data$subcategory, levels = rev(subcat_order))

    max_val <- max(abs(data$display_value), na.rm = TRUE)
    if (is.na(max_val) || max_val == 0) max_val <- 1

    p <- ggplot(data, aes(x = group, y = subcategory, fill = display_value,
                          text = paste0(
                            "Sub-pathway: ", subcategory, "\n",
                            "Group: ", group, "\n",
                            "Value: ", round(display_value, 3), "\n",
                            "Pathways: ", n_pathways
                          ))) +
      geom_tile(color = "white", linewidth = 0.5)

    if (show_values) {
      p <- p + geom_text(aes(label = round(display_value, 2)), size = 2.5)
    }

    if (color_scale == "diverging") {
      p <- p + scale_fill_gradient2(
        low = "#2166AC", mid = "white", high = "#B2182B",
        midpoint = 0, limits = c(-max_val, max_val),
        name = "Value"
      )
    } else if (color_scale == "up") {
      p <- p + scale_fill_gradient(
        low = "white", high = "#B2182B",
        limits = c(0, max_val),
        name = "Value"
      )
    } else if (color_scale == "down") {
      p <- p + scale_fill_gradient(
        low = "white", high = "#2166AC",
        limits = c(0, max_val),
        name = "Value"
      )
    }

    p <- p +
      labs(x = "Group", y = "Sub-pathway") +
      theme_minimal() +
      theme(
        axis.text.x = element_text(angle = 45, hjust = 1),
        axis.text.y = element_text(size = 9),
        panel.grid = element_blank()
      )

    ggplotly(p, tooltip = "text") %>%
      layout(hoverlabel = list(bgcolor = "white"))
  }

  # Level 2: Net Gene Ratios Heatmap
  output$l2_net_heatmap <- renderPlotly({
    req(rv$combined_filtered)
    req(nrow(rv$combined_filtered) > 0)

    plot_data <- rv$combined_filtered

    # Filter by group if selected
    if (!is.null(input$l2_group) && input$l2_group != "") {
      plot_data <- plot_data[plot_data$group == input$l2_group, ]
    }

    # Filter by super-pathway if selected
    if (!is.null(input$l2_superpathway) && input$l2_superpathway != "all") {
      plot_data <- plot_data[plot_data$super_pathway == input$l2_superpathway, ]
    }

    if (nrow(plot_data) == 0) {
      return(plotly_empty() %>%
               layout(title = "No data for selected super-pathway"))
    }

    # Get min/max pathway filters
    min_pw <- if (!is.null(input$l2_min_pathways)) input$l2_min_pathways else 1
    max_pw <- if (!is.null(input$l2_max_pathways)) input$l2_max_pathways else 50

    subcat_summary <- plot_data %>%
      dplyr::group_by(subcategory, group) %>%
      dplyr::summarise(
        mean_gr = mean(gene_ratio, na.rm = TRUE),
        sum_gr = sum(gene_ratio, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      ) %>%
      # Filter by min/max pathways per sub-pathway
      dplyr::filter(n_pathways >= min_pw, n_pathways <= max_pw)

    if (nrow(subcat_summary) == 0) {
      return(plotly_empty() %>%
               layout(title = "No sub-pathways match the min/max filters"))
    }

    value_col <- input$l2_net_value
    subcat_summary$display_value <- subcat_summary[[value_col]]

    create_subpathway_heatmap(subcat_summary, value_col, input$l2_show_values,
                              color_scale = "diverging")
  })

  # Level 2: Upregulated Genes Heatmap
  output$l2_up_heatmap <- renderPlotly({
    req(rv$combined_filtered)
    req(nrow(rv$combined_filtered) > 0)

    plot_data <- rv$combined_filtered

    # Filter by group if selected
    if (!is.null(input$l2_group) && input$l2_group != "") {
      plot_data <- plot_data[plot_data$group == input$l2_group, ]
    }

    if (!is.null(input$l2_superpathway) && input$l2_superpathway != "all") {
      plot_data <- plot_data[plot_data$super_pathway == input$l2_superpathway, ]
    }

    if (nrow(plot_data) == 0) {
      return(plotly_empty() %>%
               layout(title = "No data for selected super-pathway"))
    }

    # Get min/max pathway filters
    min_pw <- if (!is.null(input$l2_min_pathways)) input$l2_min_pathways else 1
    max_pw <- if (!is.null(input$l2_max_pathways)) input$l2_max_pathways else 50

    subcat_summary <- plot_data %>%
      dplyr::group_by(subcategory, group) %>%
      dplyr::summarise(
        mean_gr_up = mean(gene_ratio_up, na.rm = TRUE),
        sum_gr_up = sum(gene_ratio_up, na.rm = TRUE),
        n_pathways_up = sum(gene_ratio_up > 0, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      ) %>%
      dplyr::filter(n_pathways >= min_pw, n_pathways <= max_pw)

    if (nrow(subcat_summary) == 0) {
      return(plotly_empty() %>%
               layout(title = "No sub-pathways match the min/max filters"))
    }

    value_col <- input$l2_up_value
    subcat_summary$display_value <- subcat_summary[[value_col]]

    create_subpathway_heatmap(subcat_summary, value_col, input$l2_show_values,
                              color_scale = "up")
  })

  # Level 2: Downregulated Genes Heatmap
  output$l2_down_heatmap <- renderPlotly({
    req(rv$combined_filtered)
    req(nrow(rv$combined_filtered) > 0)

    plot_data <- rv$combined_filtered

    # Filter by group if selected
    if (!is.null(input$l2_group) && input$l2_group != "") {
      plot_data <- plot_data[plot_data$group == input$l2_group, ]
    }

    if (!is.null(input$l2_superpathway) && input$l2_superpathway != "all") {
      plot_data <- plot_data[plot_data$super_pathway == input$l2_superpathway, ]
    }

    if (nrow(plot_data) == 0) {
      return(plotly_empty() %>%
               layout(title = "No data for selected super-pathway"))
    }

    # Get min/max pathway filters
    min_pw <- if (!is.null(input$l2_min_pathways)) input$l2_min_pathways else 1
    max_pw <- if (!is.null(input$l2_max_pathways)) input$l2_max_pathways else 50

    subcat_summary <- plot_data %>%
      dplyr::group_by(subcategory, group) %>%
      dplyr::summarise(
        mean_gr_down = mean(abs(gene_ratio_down), na.rm = TRUE),
        sum_gr_down = sum(abs(gene_ratio_down), na.rm = TRUE),
        n_pathways_down = sum(gene_ratio_down < 0, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      ) %>%
      dplyr::filter(n_pathways >= min_pw, n_pathways <= max_pw)

    if (nrow(subcat_summary) == 0) {
      return(plotly_empty() %>%
               layout(title = "No sub-pathways match the min/max filters"))
    }

    value_col <- input$l2_down_value
    subcat_summary$display_value <- subcat_summary[[value_col]]

    create_subpathway_heatmap(subcat_summary, value_col, input$l2_show_values,
                              color_scale = "down")
  })

  # Dynamic UI for Level 2 heatmaps with resizable dimensions
  output$l2_net_heatmap_ui <- renderUI({
    height_val <- if (is.null(input$l2_heatmap_height)) 400 else {
      input$l2_heatmap_height
    }
    width_val <- if (is.null(input$l2_heatmap_width)) 800 else {
      input$l2_heatmap_width
    }
    plotlyOutput("l2_net_heatmap",
                 height = paste0(height_val, "px"),
                 width = paste0(width_val, "px"))
  })

  output$l2_up_heatmap_ui <- renderUI({
    height_val <- if (is.null(input$l2_heatmap_height)) 350 else {
      as.integer(input$l2_heatmap_height * 0.875)
    }
    plotlyOutput("l2_up_heatmap",
                 height = paste0(height_val, "px"),
                 width = "100%")
  })

  output$l2_down_heatmap_ui <- renderUI({
    height_val <- if (is.null(input$l2_heatmap_height)) 350 else {
      as.integer(input$l2_heatmap_height * 0.875)
    }
    plotlyOutput("l2_down_heatmap",
                 height = paste0(height_val, "px"),
                 width = "100%")
  })

  # ============================================================
  # Lollipop Tab
  # ============================================================

  output$lollipop_plot <- renderPlotly({
    req(rv$combined_filtered)
    req(input$lollipop_group)

    # Filter data
    plot_data <- rv$combined_filtered[rv$combined_filtered$group == input$lollipop_group, ]

    if (input$lollipop_superpathway != "all") {
      plot_data <- plot_data[plot_data$super_pathway == input$lollipop_superpathway, ]
    }

    if (nrow(plot_data) == 0) {
      return(plotly_empty() %>% layout(title = "No data for selected filters"))
    }

    # Reshape to long format for UP/DOWN
    plot_long <- plot_data %>%
      dplyr::select(super_pathway, pathway, gene_ratio_up, gene_ratio_down) %>%
      tidyr::pivot_longer(
        cols = c(gene_ratio_up, gene_ratio_down),
        names_to = "direction",
        values_to = "gene_ratio"
      ) %>%
      dplyr::filter(!is.na(gene_ratio)) %>%
      dplyr::mutate(
        direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
        abs_ratio = abs(gene_ratio)
      )

    # Select top N pathways
    top_pathways <- plot_long %>%
      dplyr::group_by(pathway) %>%
      dplyr::summarise(max_ratio = max(abs_ratio)) %>%
      dplyr::slice_max(order_by = max_ratio, n = input$lollipop_top_n) %>%
      dplyr::pull(pathway)

    plot_long <- plot_long[plot_long$pathway %in% top_pathways, ]

    # Order pathways
    pathway_order <- plot_long %>%
      dplyr::arrange(super_pathway, dplyr::desc(gene_ratio)) %>%
      dplyr::pull(pathway) %>%
      unique()

    plot_long$pathway <- factor(plot_long$pathway, levels = rev(pathway_order))

    # Create lollipop plot
    p <- ggplot(plot_long, aes(x = gene_ratio, y = pathway,
                               text = paste0(
                                 "Pathway: ", pathway, "\n",
                                 "Direction: ", direction, "\n",
                                 "Gene Ratio: ", round(gene_ratio, 3), "\n",
                                 "Super-pathway: ", super_pathway
                               ))) +
      geom_segment(aes(x = 0, xend = gene_ratio, y = pathway, yend = pathway),
                   color = "grey60", linewidth = 0.5) +
      geom_point(aes(size = abs_ratio, color = direction), alpha = 0.8) +
      geom_vline(xintercept = 0, linetype = "dashed", color = "grey40") +
      scale_color_manual(values = c("UP" = "#D73027", "DOWN" = "#4575B4")) +
      scale_size_continuous(range = c(3, 10)) +
      labs(
        title = paste("Pathway Gene Ratios:", input$lollipop_group),
        x = "Gene Ratio",
        y = NULL
      ) +
      theme_minimal() +
      theme(
        axis.text.y = element_text(size = 8),
        panel.grid.major.y = element_blank()
      )

    ggplotly(p, tooltip = "text") %>%
      layout(showlegend = TRUE)
  })

  # ============================================================
  # Level 2 Analysis - Additional Visualizations
  # ============================================================

  # Update Level 2 group choices
  observeEvent(rv$combined_filtered, {
    req(rv$combined_filtered)
    groups <- unique(rv$combined_filtered$group)
    updateSelectInput(session, "l2_group", choices = groups,
                      selected = groups[1])
  })

  # Update Level 2 super-pathway choices based on selected group
  observeEvent(input$l2_group, {
    req(rv$combined_filtered)
    req(input$l2_group)

    df <- rv$combined_filtered[rv$combined_filtered$group == input$l2_group, ]
    superpathways <- c("All" = "all", setNames(
      sort(unique(df$super_pathway)),
      sort(unique(df$super_pathway))
    ))
    updateSelectInput(session, "l2_superpathway",
                      choices = superpathways,
                      selected = "all")
  })

  # Reactive data for Level 2 plots (lollipop, strip, circular)
  l2_plot_data <- reactive({
    req(rv$combined_filtered)
    req(input$l2_group)

    df <- rv$combined_filtered %>%
      dplyr::filter(group == input$l2_group)

    # Filter by super-pathway if selected
    if (!is.null(input$l2_superpathway) && input$l2_superpathway != "all") {
      df <- df %>%
        dplyr::filter(super_pathway == input$l2_superpathway)
    }

    if (nrow(df) == 0) return(NULL)

    # Reshape to long format for UP/DOWN
    plot_long <- df %>%
      dplyr::select(super_pathway, subcategory, pathway,
                    gene_ratio_up, gene_ratio_down, n_de_genes_total) %>%
      tidyr::pivot_longer(
        cols = c(gene_ratio_up, gene_ratio_down),
        names_to = "direction",
        values_to = "gene_ratio"
      ) %>%
      dplyr::filter(!is.na(gene_ratio)) %>%
      dplyr::mutate(
        direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
        abs_ratio = abs(gene_ratio)
      )

    # Apply direction filter
    if (!is.null(input$l2_direction_filter)) {
      if (input$l2_direction_filter == "up") {
        plot_long <- plot_long %>% dplyr::filter(direction == "UP")
      } else if (input$l2_direction_filter == "down") {
        plot_long <- plot_long %>% dplyr::filter(direction == "DOWN")
      }
    }

    if (nrow(plot_long) == 0) return(NULL)

    # Apply min/max pathways per sub-pathway
    min_pathways <- if (!is.null(input$l2_min_pathways)) input$l2_min_pathways else 1
    max_pathways <- if (!is.null(input$l2_max_pathways)) input$l2_max_pathways else 20

    # Filter sub-pathways with at least min_pathways
    subcat_counts <- plot_long %>%
      dplyr::group_by(subcategory) %>%
      dplyr::summarise(n = dplyr::n(), .groups = "drop") %>%
      dplyr::filter(n >= min_pathways)

    plot_long <- plot_long %>%
      dplyr::filter(subcategory %in% subcat_counts$subcategory)

    if (nrow(plot_long) == 0) return(NULL)

    # Limit to top max_pathways per sub-pathway
    plot_long <- plot_long %>%
      dplyr::group_by(subcategory) %>%
      dplyr::arrange(dplyr::desc(abs_ratio)) %>%
      dplyr::slice_head(n = max_pathways) %>%
      dplyr::ungroup()

    plot_long
  })

  # Generate distinct colors for sub-pathways (Level 2)
  get_l2_subpathway_colors <- reactive({
    req(l2_plot_data())
    subcats <- unique(l2_plot_data()$subcategory)
    n_colors <- length(subcats)

    if (n_colors == 0) return(NULL)

    # Check for custom colors first
    if (!is.null(rv$l2_custom_colors)) {
      custom <- rv$l2_custom_colors
      colors <- sapply(subcats, function(sc) {
        if (sc %in% names(custom) && !is.null(custom[[sc]])) {
          custom[[sc]]
        } else {
          NA
        }
      })
      # Fill in missing colors with generated ones
      missing <- is.na(colors)
      if (any(missing)) {
        n_missing <- sum(missing)
        if (n_missing <= 8) {
          fill_colors <- RColorBrewer::brewer.pal(max(3, n_missing), "Set2")[1:n_missing]
        } else {
          fill_colors <- grDevices::colorRampPalette(
            RColorBrewer::brewer.pal(8, "Set2")
          )(n_missing)
        }
        colors[missing] <- fill_colors
      }
      names(colors) <- subcats
      return(colors)
    }

    # Use user-selected base color if available
    base_color <- input$l2_subp_color
    if (!is.null(base_color) && base_color != "") {
      # Generate palette based on selected color
      base_rgb <- col2rgb(base_color)
      base_hsl <- rgb2hsv(base_rgb)

      # Generate colors with varied hue
      hues <- seq(base_hsl[1, 1], base_hsl[1, 1] + 0.8, length.out = n_colors)
      hues <- hues %% 1  # Wrap around
      colors <- hsv(hues, base_hsl[2, 1], base_hsl[3, 1])
    } else {
      # Default palette
      if (n_colors <= 8) {
        colors <- RColorBrewer::brewer.pal(max(3, n_colors), "Set2")[1:n_colors]
      } else if (n_colors <= 12) {
        colors <- RColorBrewer::brewer.pal(n_colors, "Set3")
      } else {
        colors <- grDevices::colorRampPalette(
          RColorBrewer::brewer.pal(12, "Set3")
        )(n_colors)
      }
    }
    names(colors) <- subcats
    colors
  })

  # Modal for Level 2 individual color customization
  observeEvent(input$l2_customize_colors, {
    req(l2_plot_data())
    subcats <- sort(unique(l2_plot_data()$subcategory))

    # Get current colors
    current_colors <- get_l2_subpathway_colors()

    # Create color inputs for each sub-pathway
    color_inputs <- lapply(seq_along(subcats), function(i) {
      sc <- subcats[i]
      current_col <- if (!is.null(current_colors) && sc %in% names(current_colors)) {
        current_colors[[sc]]
      } else {
        "#66C2A5"
      }

      fluidRow(
        column(6, tags$label(sc, style = "font-size: 12px; padding-top: 8px;")),
        column(6, colourInput(
          inputId = paste0("l2_color_", i),
          label = NULL,
          value = current_col,
          showColour = "both"
        ))
      )
    })

    showModal(modalDialog(
      title = span(icon("palette"), " Customize Sub-pathway Colors"),
      size = "m",
      div(
        style = "max-height: 400px; overflow-y: auto;",
        color_inputs
      ),
      footer = tagList(
        actionButton("l2_apply_colors", "Apply Colors", class = "btn-primary"),
        actionButton("l2_reset_colors", "Reset to Default", class = "btn-warning"),
        modalButton("Cancel")
      )
    ))
  })

  # Apply custom Level 2 colors
  observeEvent(input$l2_apply_colors, {
    req(l2_plot_data())
    subcats <- sort(unique(l2_plot_data()$subcategory))

    custom_colors <- list()
    for (i in seq_along(subcats)) {
      color_val <- input[[paste0("l2_color_", i)]]
      if (!is.null(color_val)) {
        custom_colors[[subcats[i]]] <- color_val
      }
    }
    rv$l2_custom_colors <- custom_colors
    removeModal()
  })

  # Reset Level 2 colors
  observeEvent(input$l2_reset_colors, {
    rv$l2_custom_colors <- NULL
    removeModal()
  })

  # Level 2 Plot: Grouped Lollipop Plot
  # Shows pathway counts per sub-pathway: UP (positive) vs DOWN (negative)
  # Circle size indicates mean gene ratio
  output$l2_grouped_lollipop <- renderPlotly({
    plot_long <- l2_plot_data()
    subcat_colors <- get_l2_subpathway_colors()

    if (is.null(plot_long) || nrow(plot_long) == 0 || is.null(subcat_colors)) {
      return(plotly_empty() %>%
               layout(title = "No data for selected filters"))
    }

    # Summarize by sub-pathway: count UP and DOWN pathways, mean gene ratio
    subcat_summary <- plot_long %>%
      dplyr::group_by(subcategory) %>%
      dplyr::summarise(
        n_up = sum(direction == "UP", na.rm = TRUE),
        n_down = sum(direction == "DOWN", na.rm = TRUE),
        mean_gr_up = mean(abs(gene_ratio[direction == "UP"]), na.rm = TRUE),
        mean_gr_down = mean(abs(gene_ratio[direction == "DOWN"]), na.rm = TRUE),
        total_pathways = dplyr::n(),
        .groups = "drop"
      ) %>%
      dplyr::mutate(
        mean_gr_up = ifelse(is.nan(mean_gr_up), 0, mean_gr_up),
        mean_gr_down = ifelse(is.nan(mean_gr_down), 0, mean_gr_down)
      )

    # Create long format for plotting UP and DOWN separately
    plot_data <- subcat_summary %>%
      tidyr::pivot_longer(
        cols = c(n_up, n_down),
        names_to = "direction",
        values_to = "n_pathways"
      ) %>%
      dplyr::mutate(
        direction_label = ifelse(direction == "n_up", "UP", "DOWN"),
        # Make downregulated negative for diverging bar
        x_value = ifelse(direction == "n_up", n_pathways, -n_pathways),
        mean_gr = ifelse(direction == "n_up", mean_gr_up, mean_gr_down)
      ) %>%
      dplyr::filter(n_pathways > 0)  # Only show if there are pathways

    if (nrow(plot_data) == 0) {
      return(plotly_empty() %>%
               layout(title = "No data for selected filters"))
    }

    # Order sub-pathways by total pathway count
    subcat_order <- subcat_summary %>%
      dplyr::arrange(dplyr::desc(total_pathways)) %>%
      dplyr::pull(subcategory)

    plot_data$subcategory <- factor(plot_data$subcategory, levels = rev(subcat_order))

    # Determine title
    sp_title <- if (!is.null(input$l2_superpathway) &&
                    input$l2_superpathway != "all") {
      input$l2_superpathway
    } else {
      "All Super-pathways"
    }

    # Create the lollipop plot
    p <- ggplot(plot_data, aes(x = x_value, y = subcategory)) +
      geom_vline(xintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_segment(aes(x = 0, xend = x_value, y = subcategory, yend = subcategory,
                       color = subcategory),
                   linewidth = 1, alpha = 0.7) +
      geom_point(aes(color = subcategory, size = mean_gr,
                     text = paste0(
                       "<b>", subcategory, "</b><br>",
                       "Direction: ", direction_label, "<br>",
                       "# Pathways: ", n_pathways, "<br>",
                       "Mean Gene Ratio: ", round(mean_gr, 3)
                     )),
                 shape = 16, alpha = 0.9) +
      scale_color_manual(values = subcat_colors, guide = "none") +
      scale_size_continuous(
        range = c(4, 15),
        name = "Mean Gene Ratio",
        breaks = pretty(range(plot_data$mean_gr, na.rm = TRUE), n = 3)
      ) +
      labs(
        title = paste0("Pathway Counts by Sub-pathway (", input$l2_group, ")"),
        subtitle = sp_title,
        x = paste0("\u2190 DOWNREGULATED (# pathways)",
                   "     |     ",
                   "UPREGULATED (# pathways) \u2192"),
        y = "Sub-pathway"
      ) +
      theme_minimal() +
      theme(
        axis.text.y = element_text(size = 9),
        axis.title.x = element_text(size = 10, face = "bold"),
        axis.title.y = element_text(size = 10, face = "bold"),
        panel.grid.major.y = element_line(color = "grey90", linetype = "dotted"),
        panel.grid.minor.x = element_blank(),
        legend.position = "right"
      )

    # Convert to plotly
    n_subcats <- length(unique(plot_data$subcategory))
    fig <- ggplotly(p, tooltip = "text",
                    height = max(400, n_subcats * 40))

    fig %>% layout(showlegend = TRUE)
  })

  # Level 2 Plot: Faceted Strip Plot
  output$l2_strip_plot <- renderPlotly({
    plot_long <- l2_plot_data()
    subcat_colors <- get_l2_subpathway_colors()

    if (is.null(plot_long) || nrow(plot_long) == 0 || is.null(subcat_colors)) {
      return(plotly_empty() %>%
               layout(title = "No data for selected filters"))
    }

    # Create hover text
    plot_long <- plot_long %>%
      dplyr::mutate(
        hover_text = paste0(
          "<b>", pathway, "</b><br>",
          "Sub-pathway: ", subcategory, "<br>",
          "Direction: ", direction, "<br>",
          "Gene Ratio: ", round(gene_ratio, 3)
        )
      )

    p <- ggplot(plot_long, aes(x = subcategory, y = gene_ratio, text = hover_text)) +
      geom_hline(yintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_jitter(aes(color = subcategory),
                  shape = 16, size = 4, alpha = 0.7, width = 0.25) +
      scale_color_manual(values = subcat_colors, name = "Sub-pathways") +
      labs(
        title = paste0("Gene Ratio Distribution by Sub-pathway (",
                       input$l2_group, ")"),
        x = "Sub-pathway",
        y = "\u2193 DOWNREGULATED | Gene Ratio | UPREGULATED \u2191"
      ) +
      theme_minimal() +
      theme(
        axis.text.x = element_text(angle = 45, hjust = 1, size = 8),
        axis.title.y = element_text(size = 10, face = "bold"),
        panel.grid.major.x = element_blank(),
        legend.position = "right"
      )

    ggplotly(p, tooltip = "text") %>%
      layout(showlegend = TRUE)
  })

  # Dynamic UI for Faceted Strip Plot with resizable dimensions
  output$l2_strip_plot_ui <- renderUI({
    height_val <- if (is.null(input$l2_strip_height)) 600 else input$l2_strip_height
    width_val <- if (is.null(input$l2_strip_width)) 1000 else input$l2_strip_width

    plotlyOutput("l2_strip_plot",
                 height = paste0(height_val, "px"),
                 width = paste0(width_val, "px"))
  })

  # Store the ggplot object for PDF download
  l2_strip_ggplot <- reactive({
    plot_long <- l2_plot_data()
    subcat_colors <- get_l2_subpathway_colors()

    if (is.null(plot_long) || nrow(plot_long) == 0 || is.null(subcat_colors)) {
      return(NULL)
    }

    p <- ggplot(plot_long, aes(x = subcategory, y = gene_ratio)) +
      geom_hline(yintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_jitter(aes(color = subcategory),
                  shape = 16, size = 4, alpha = 0.7, width = 0.25) +
      scale_color_manual(values = subcat_colors, name = "Sub-pathways") +
      labs(
        title = paste0("Gene Ratio Distribution by Sub-pathway (",
                       input$l2_group, ")"),
        x = "Sub-pathway",
        y = "\u2193 DOWNREGULATED | Gene Ratio | UPREGULATED \u2191"
      ) +
      theme_minimal() +
      theme(
        axis.text.x = element_text(angle = 45, hjust = 1, size = 8),
        axis.title.y = element_text(size = 10, face = "bold"),
        panel.grid.major.x = element_blank(),
        legend.position = "right"
      )

    p
  })

  # PDF download handler for Faceted Strip Plot
  output$download_strip_pdf <- downloadHandler(
    filename = function() {
      paste0("faceted_strip_", input$l2_group, "_",
             format(Sys.time(), "%Y%m%d_%H%M%S"), ".pdf")
    },
    content = function(file) {
      p <- l2_strip_ggplot()
      if (!is.null(p)) {
        # Use slider values for PDF dimensions (convert px to inches approx)
        width_in <- if (is.null(input$l2_strip_width)) 10 else input$l2_strip_width / 100
        height_in <- if (is.null(input$l2_strip_height)) 6 else input$l2_strip_height / 100

        ggsave(file, plot = p, device = "pdf",
               width = width_in, height = height_in, units = "in")
      }
    }
  )

  # Level 2 Plot: Circular/Polar Bar Plot (using plotly directly)
  output$l2_circular_plot <- renderPlotly({
    plot_long <- l2_plot_data()
    subcat_colors <- get_l2_subpathway_colors()

    if (is.null(plot_long) || nrow(plot_long) == 0) {
      return(plotly_empty() %>%
               layout(title = "No data for selected filters"))
    }

    # Prepare data for polar plot - order by subcategory and ratio
    plot_long <- plot_long %>%
      dplyr::arrange(subcategory, dplyr::desc(abs_ratio))

    # Add pathway_id as sequence
    plot_long$pathway_id <- seq_len(nrow(plot_long))

    # Calculate theta (angle) for each bar
    n_bars <- nrow(plot_long)
    plot_long$theta <- (plot_long$pathway_id - 0.5) * (360 / n_bars)

    # Determine title
    sp_title <- if (!is.null(input$l2_superpathway) &&
                    input$l2_superpathway != "all") {
      input$l2_superpathway
    } else {
      "All Super-pathways"
    }

    # Create polar bar chart using plotly barpolar
    fig <- plot_ly() %>%
      add_trace(
        type = "barpolar",
        r = plot_long$abs_ratio,
        theta = plot_long$theta,
        marker = list(
          color = ifelse(plot_long$direction == "UP", "#D73027", "#4575B4"),
          line = list(color = "white", width = 0.5)
        ),
        text = paste0(
          "<b>", plot_long$pathway, "</b><br>",
          "Sub-pathway: ", plot_long$subcategory, "<br>",
          "Direction: ", plot_long$direction, "<br>",
          "Gene Ratio: ", round(plot_long$gene_ratio, 3)
        ),
        hoverinfo = "text",
        showlegend = FALSE
      ) %>%
      # Add dummy traces for legend
      add_trace(
        type = "barpolar",
        r = 0, theta = 0,
        marker = list(color = "#D73027"),
        name = "UP",
        showlegend = TRUE
      ) %>%
      add_trace(
        type = "barpolar",
        r = 0, theta = 0,
        marker = list(color = "#4575B4"),
        name = "DOWN",
        showlegend = TRUE
      ) %>%
      layout(
        title = list(
          text = paste0("Circular View: ", sp_title, " (", input$l2_group, ")"),
          font = list(size = 14)
        ),
        polar = list(
          radialaxis = list(
            visible = TRUE,
            title = "Gene Ratio",
            tickfont = list(size = 10)
          ),
          angularaxis = list(
            visible = FALSE,
            direction = "clockwise"
          )
        ),
        showlegend = TRUE,
        legend = list(
          title = list(text = "Direction"),
          orientation = "v",
          x = 1.05, y = 0.5
        ),
        annotations = list(
          list(
            x = 0.5, y = -0.1,
            text = paste("Sub-pathways:",
                         paste(unique(plot_long$subcategory), collapse = " | ")),
            showarrow = FALSE,
            xref = "paper", yref = "paper",
            font = list(size = 9)
          )
        )
      )

    fig
  })

  # ============================================================
  # Pathway Explorer Tab
  # ============================================================

  filtered_pathways <- reactive({
    req(rv$combined_filtered)

    df <- rv$combined_filtered

    if (input$explorer_superpathway != "all") {
      df <- df[df$super_pathway == input$explorer_superpathway, ]
    }

    if (input$explorer_group != "all") {
      df <- df[df$group == input$explorer_group, ]
    }

    if (input$explorer_direction == "up") {
      df <- df[!is.na(df$gene_ratio_up), ]
    } else if (input$explorer_direction == "down") {
      df <- df[!is.na(df$gene_ratio_down), ]
    }

    df
  })

  output$pathway_table <- DT::renderDataTable({
    req(filtered_pathways())

    df <- filtered_pathways() %>%
      dplyr::select(group, super_pathway, subcategory, pathway,
             gene_ratio, gene_ratio_up, gene_ratio_down,
             n_de_genes_total, n_pathway_genes) %>%
      dplyr::mutate(dplyr::across(where(is.numeric), ~round(., 3)))

    DT::datatable(
      df,
      selection = "single",
      options = list(
        scrollX = TRUE,
        pageLength = 15,
        order = list(list(4, "desc"))
      ),
      filter = "top"
    )
  })

  # Pathway details on row click
  output$pathway_details <- renderText({
    req(input$pathway_table_rows_selected)

    df <- filtered_pathways()
    selected_row <- df[input$pathway_table_rows_selected, ]

    paste0(
      "Pathway: ", selected_row$pathway, "\n",
      "Super-pathway: ", selected_row$super_pathway, "\n",
      "Sub-pathway: ", selected_row$subcategory, "\n",
      "Group: ", selected_row$group, "\n\n",
      "Net Gene Ratio: ", round(selected_row$gene_ratio, 3), "\n",
      "GR-UP: ", ifelse(is.na(selected_row$gene_ratio_up), "NA", round(selected_row$gene_ratio_up, 3)), "\n",
      "GR-DOWN: ", ifelse(is.na(selected_row$gene_ratio_down), "NA", round(selected_row$gene_ratio_down, 3)), "\n\n",
      "DE Genes in Pathway: ", selected_row$n_de_genes_total, "\n",
      "Total Pathway Size: ", selected_row$n_pathway_genes
    )
  })

  output$pathway_genes <- DT::renderDataTable({
    req(input$pathway_table_rows_selected)

    df <- filtered_pathways()
    selected_row <- df[input$pathway_table_rows_selected, ]

    # Parse gene lists
    up_genes <- if (!is.na(selected_row$overlapping_genes_up)) {
      gsub("^UP:", "", selected_row$overlapping_genes_up)
    } else { "" }

    down_genes <- if (!is.na(selected_row$overlapping_genes_down)) {
      gsub("^DOWN:", "", selected_row$overlapping_genes_down)
    } else { "" }

    up_list <- if (nchar(up_genes) > 0) strsplit(up_genes, ",")[[1]] else character(0)
    down_list <- if (nchar(down_genes) > 0) strsplit(down_genes, ",")[[1]] else character(0)

    gene_df <- data.frame(
      Gene = c(up_list, down_list),
      Direction = c(rep("UP", length(up_list)), rep("DOWN", length(down_list))),
      stringsAsFactors = FALSE
    )

    DT::datatable(
      gene_df,
      options = list(pageLength = 10, dom = "tp")
    )
  })

  # ============================================================
  # Download Tab
  # ============================================================

  output$download_summary_table <- renderTable({
    req(rv$analysis_complete)

    summary_df <- data.frame(
      Metric = c("Total Groups", "Total Significant Pathways",
                 "Super-pathways", "Species", "P-value Threshold", "Min Gene Ratio"),
      Value = c(
        length(rv$groups),
        nrow(rv$combined_filtered),
        length(unique(rv$combined_filtered$super_pathway)),
        input$species,
        input$padj_threshold,
        input$min_effect_size
      )
    )

    summary_df
  })

  output$download_filtered_csv <- downloadHandler(
    filename = function() {
      paste0("SuperPathway_Filtered_Results_", Sys.Date(), ".csv")
    },
    content = function(file) {
      write.csv(rv$combined_filtered, file, row.names = FALSE)
    }
  )

  output$download_all_csv <- downloadHandler(
    filename = function() {
      paste0("SuperPathway_All_Results_", Sys.Date(), ".csv")
    },
    content = function(file) {
      write.csv(rv$combined_all, file, row.names = FALSE)
    }
  )

  output$download_summary_csv <- downloadHandler(
    filename = function() {
      paste0("SuperPathway_Summary_", Sys.Date(), ".csv")
    },
    content = function(file) {
      summary_df <- rv$combined_filtered %>%
        dplyr::group_by(group) %>%
        dplyr::summarise(
          n_pathways = dplyr::n(),
          n_superpathways = dplyr::n_distinct(super_pathway),
          n_up_only = sum(!is.na(gene_ratio_up) & is.na(gene_ratio_down)),
          n_down_only = sum(is.na(gene_ratio_up) & !is.na(gene_ratio_down)),
          n_both = sum(!is.na(gene_ratio_up) & !is.na(gene_ratio_down)),
          mean_gene_ratio = mean(gene_ratio, na.rm = TRUE)
        )
      write.csv(summary_df, file, row.names = FALSE)
    }
  )

  # Level 1 Analysis Download
  output$download_l1_heatmap <- downloadHandler(
    filename = function() {
      paste0("Level1_SuperPathway_Heatmap_", Sys.Date(), ".pdf")
    },
    content = function(file) {
      sp_summary <- rv$combined_filtered %>%
        dplyr::group_by(super_pathway, group) %>%
        dplyr::summarise(
          mean_gr = mean(gene_ratio, na.rm = TRUE),
          .groups = "drop"
        )

      max_val <- max(abs(sp_summary$mean_gr), na.rm = TRUE)

      p <- ggplot(sp_summary,
                  aes(x = group, y = super_pathway, fill = mean_gr)) +
        geom_tile(color = "white") +
        geom_text(aes(label = round(mean_gr, 2)), size = 3) +
        scale_fill_gradient2(
          low = "#2166AC", mid = "white", high = "#B2182B",
          midpoint = 0, limits = c(-max_val, max_val)
        ) +
        theme_minimal() +
        theme(axis.text.x = element_text(angle = 45, hjust = 1)) +
        labs(title = "Level 1: Super-pathway Net Gene Ratios",
             x = "Group", y = "Super-pathway")

      ggsave(file, p, width = 10, height = 12)
    }
  )

  # Level 2 Heatmap Download
  output$download_l2_heatmap <- downloadHandler(
    filename = function() {
      paste0("Level2_SubPathway_Heatmap_", Sys.Date(), ".pdf")
    },
    content = function(file) {
      plot_data <- rv$combined_filtered

      if (!is.null(input$l2_superpathway) && input$l2_superpathway != "all") {
        plot_data <- plot_data[plot_data$super_pathway == input$l2_superpathway, ]
      }

      subcat_summary <- plot_data %>%
        dplyr::group_by(subcategory, group) %>%
        dplyr::summarise(
          mean_gr = mean(gene_ratio, na.rm = TRUE),
          .groups = "drop"
        )

      max_val <- max(abs(subcat_summary$mean_gr), na.rm = TRUE)

      p <- ggplot(subcat_summary,
                  aes(x = group, y = subcategory, fill = mean_gr)) +
        geom_tile(color = "white") +
        geom_text(aes(label = round(mean_gr, 2)), size = 2.5) +
        scale_fill_gradient2(
          low = "#2166AC", mid = "white", high = "#B2182B",
          midpoint = 0, limits = c(-max_val, max_val)
        ) +
        theme_minimal() +
        theme(axis.text.x = element_text(angle = 45, hjust = 1),
              axis.text.y = element_text(size = 8)) +
        labs(title = "Level 2: Sub-pathway Net Gene Ratios",
             x = "Group", y = "Sub-pathway")

      ggsave(file, p, width = 10, height = 14)
    }
  )

  output$download_lollipop <- downloadHandler(
    filename = function() {
      paste0("Lollipop_", input$lollipop_group, "_", Sys.Date(), ".pdf")
    },
    content = function(file) {
      # Recreate lollipop for download
      plot_data <- rv$combined_filtered[rv$combined_filtered$group == input$lollipop_group, ]

      plot_long <- plot_data %>%
        dplyr::select(super_pathway, pathway, gene_ratio_up, gene_ratio_down) %>%
        tidyr::pivot_longer(
          cols = c(gene_ratio_up, gene_ratio_down),
          names_to = "direction",
          values_to = "gene_ratio"
        ) %>%
        dplyr::filter(!is.na(gene_ratio)) %>%
        dplyr::mutate(direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"))

      p <- ggplot(plot_long, aes(x = gene_ratio, y = reorder(pathway, gene_ratio))) +
        geom_segment(aes(x = 0, xend = gene_ratio, yend = reorder(pathway, gene_ratio)),
                     color = "grey60") +
        geom_point(aes(size = abs(gene_ratio), color = direction), alpha = 0.8) +
        geom_vline(xintercept = 0, linetype = "dashed") +
        scale_color_manual(values = c("UP" = "#D73027", "DOWN" = "#4575B4")) +
        facet_grid(super_pathway ~ ., scales = "free_y", space = "free_y") +
        theme_minimal() +
        labs(title = paste("Pathway Gene Ratios:", input$lollipop_group))

      ggsave(file, p, width = 12, height = max(10, nrow(plot_long) * 0.15))
    }
  )

  output$download_all_plots <- downloadHandler(
    filename = function() {
      paste0("SuperPathway_Plots_", Sys.Date(), ".zip")
    },
    content = function(file) {
      temp_dir <- tempdir()
      plot_files <- c()

      # Generate all plots
      # ... (simplified for now)

      # Create zip
      zip(file, plot_files, flags = "-j")
    }
  )
}

# ============================================================
# Run App
# ============================================================

shinyApp(ui = ui, server = server)
