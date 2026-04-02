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

# Primary palette — Black & Peach
colors_primary <- list(
  deep_teal = "#0f172a",      # Dark background, headers
  teal = "#0f172a",           # Primary accent (Black)
  light_teal = "#1e293b",    # Buttons/links
  deep_red = "#e11d48",       # Data UP / alerts (Rose-600)
  burgundy = "#6366f1"        # Data DOWN (Indigo-500)
)

# Group colors for visualizations
default_group_colors <- c(
  "#0f172a", "#e11d48", "#6366f1", "#059669",
  "#1e293b", "#f43f5e", "#818cf8", "#10b981"
)

# Heatmap diverging colors (indigo to white to rose)
heatmap_colors <- c("#312e81", "#6366f1", "#a5b4fc", "white", "#fda4af", "#e11d48", "#9f1239")

# ============================================================
# UI
# ============================================================

ui <- dashboardPage(
  skin = "black",  # Use black skin as base, we'll override with custom CSS

  # Header
  dashboardHeader(
    title = span(
      icon("dna"),
      " SuperPathway",
      style = "font-size: 14px; font-weight: 600; letter-spacing: -0.02em;"
    ),
    titleWidth = 260
  ),

  # Sidebar
  dashboardSidebar(
    width = 260,
    sidebarMenu(
      id = "sidebar",

      menuItem("Home", tabName = "about", icon = icon("home")),
      menuItem("Upload & Analyze", tabName = "upload", icon = icon("cloud-upload-alt")),
      menuItem("Pathway Change", tabName = "afc_scatter", icon = icon("crosshairs")),
      menuItem("Cross-Compare", tabName = "cross_compare", icon = icon("arrows-left-right")),
      menuItem("Super-Pathways", tabName = "heatmap_level1", icon = icon("th")),
      menuItem("Sub-pathways", tabName = "heatmap_level2", icon = icon("th-large")),
      menuItem("Lollipop Plots", tabName = "lollipop", icon = icon("chart-bar")),
      menuItem("Download Results", tabName = "download", icon = icon("file-download"))
      # (Settings moved to Upload tab; sidebar hidden but kept for Shiny tab tracking)
    )
  ),

  # Body
  dashboardBody(
    # Custom CSS - Scientific Theme
    tags$head(
      # Google Fonts
      tags$link(href = "https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700;800&family=JetBrains+Mono:wght@400;500&display=swap", rel = "stylesheet"),
      # Tailwind CSS v3 CDN
      tags$script(src = "https://cdn.tailwindcss.com"),
      tags$script(src = "https://cdn.jsdelivr.net/npm/html2canvas@1.4.1/dist/html2canvas.min.js"),
      tags$script(HTML("
        tailwind.config = {
          corePlugins: { preflight: false },
          prefix: 'tw-',
          theme: {
            extend: {
              colors: {
                border: '#e2e8f0',
                ring: '#2563eb',
                background: '#f1f5f9',
                foreground: '#0f172a',
                card: '#ffffff',
                'card-foreground': '#0f172a',
                muted: '#f8fafc',
                'muted-foreground': '#64748b',
                accent: '#2563eb',
                'accent-foreground': '#ffffff',
                destructive: '#e11d48',
                success: '#059669',
                'blue-50': '#eff6ff',
                'blue-100': '#dbeafe',
                'blue-500': '#3b82f6',
                'blue-600': '#2563eb',
              }
            }
          }
        }
      ")),
      tags$style(HTML("
        /* ============================================================
           shadcn/ui Design System for Shiny — Tailwind v3
           ============================================================ */

        /* --- Reset & Base --- */
        *, *::before, *::after { box-sizing: border-box; }
        body, .content-wrapper, .right-side, .main-footer {
          font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
          color: #0f172a;
          -webkit-font-smoothing: antialiased;
          -moz-osx-font-smoothing: grayscale;
          font-size: 14px;
          line-height: 1.6;
        }

        /* --- Header --- */
        .main-header { box-shadow: none !important; border: none !important; }
        .main-header .logo {
          background: #0f172a !important;
          color: #f1f5f9 !important;
          font-weight: 700;
          font-size: 15px;
          letter-spacing: -0.02em;
          border: none !important;
          height: 56px;
          line-height: 56px;
          cursor: pointer;
          width: auto !important;
          padding: 0 28px !important;
        }
        .main-header .navbar {
          background: #0f172a !important;
          border: none !important;
          min-height: 56px;
          margin-left: 0 !important;
        }
        .main-header .sidebar-toggle { display: none !important; }

        /* --- Sidebar (hidden — kept in DOM for Shiny tab tracking) --- */
        .main-sidebar, .left-side {
          display: none !important;
          width: 0 !important;
        }
        .content-wrapper, .right-side, .main-footer {
          margin-left: 0 !important;
        }

        /* --- Horizontal Top Navigation --- */
        .top-nav {
          background: #0f172a;
          margin: -28px -32px 28px -32px;
          padding: 0;
          border-bottom: 1px solid rgba(255,255,255,0.06);
        }
        .top-nav-inner {
          display: flex;
          align-items: center;
          gap: 0;
          max-width: 1200px;
          margin: 0 auto;
          padding: 0 8px;
          overflow-x: auto;
          -ms-overflow-style: none;
          scrollbar-width: none;
        }
        .top-nav-inner::-webkit-scrollbar { display: none; }
        .top-nav-item {
          color: #64748b;
          text-decoration: none;
          font-size: 13px;
          font-weight: 500;
          padding: 14px 18px;
          white-space: nowrap;
          transition: color 0.15s ease;
          border-bottom: 2px solid transparent;
          letter-spacing: -0.01em;
          display: flex;
          flex-direction: column;
          align-items: center;
          gap: 1px;
          line-height: 1.2;
        }
        .top-nav-step {
          font-size: 9px;
          font-weight: 600;
          letter-spacing: 0.1em;
          text-transform: uppercase;
          opacity: 0.5;
        }
        .top-nav-item.active .top-nav-step {
          opacity: 0.8;
        }
        .top-nav-item:hover,
        .top-nav-item:focus {
          color: #f1f5f9;
          text-decoration: none;
        }
        .top-nav-item.active {
          color: #f1f5f9;
          border-bottom-color: #2563eb;
          font-weight: 600;
        }

        /* Nav dropdown panels for Step 3/4 */
        .top-nav-dropdown-wrap {
          position: relative;
        }
        .top-nav-dropdown {
          display: none;
          position: absolute;
          top: 100%;
          left: 50%;
          transform: translateX(-50%);
          background: #1e293b;
          border: 1px solid #334155;
          border-radius: 8px;
          padding: 6px 0;
          min-width: 170px;
          z-index: 10001;
          box-shadow: 0 8px 24px rgba(0,0,0,0.3);
        }
        .top-nav-dropdown-wrap:hover .top-nav-dropdown,
        .top-nav-dropdown-wrap.open .top-nav-dropdown {
          display: block;
        }
        .top-nav-dropdown a {
          display: flex;
          align-items: center;
          gap: 8px;
          padding: 8px 16px;
          color: #94a3b8;
          font-size: 13px;
          font-weight: 500;
          text-decoration: none;
          white-space: nowrap;
          transition: background 0.1s, color 0.1s;
        }
        .top-nav-dropdown a:hover {
          background: #334155;
          color: #f1f5f9;
          text-decoration: none;
        }
        .top-nav-dropdown a i {
          width: 16px;
          text-align: center;
          font-size: 12px;
          opacity: 0.7;
        }

        /* File format details toggle */
        #file-format-details > summary::-webkit-details-marker { display: none; }
        #file-format-details > summary::marker { display: none; content: ''; }
        #file-format-details[open] > summary .expand-hint { display: none; }

        /* Success banner button hover */
        #upload-success-banner a:hover {
          filter: brightness(1.15);
          text-decoration: none !important;
        }

        /* --- Content Area --- */
        .content-wrapper {
          background: #f1f5f9 !important;
          padding: 0 !important;
        }
        .content-wrapper > .content {
          padding: 28px 32px;
          max-width: 1440px;
          animation: fadeInUp 0.5s cubic-bezier(0.4,0,0.2,1) both;
        }
        section.content { padding: 28px 32px; }

        /* --- Cards (shadcn) --- */
        .box {
          border-radius: 20px;
          border: none;
          box-shadow: none;
          overflow: visible;
          background: #ffffff;
          margin-bottom: 24px;
          position: relative;
          transition: box-shadow 0.25s cubic-bezier(0.4,0,0.2,1);
        }
        .box:hover { box-shadow: 0 8px 30px rgba(0,0,0,0.06); }
        .box.box-primary,
        .box.box-info,
        .box.box-success,
        .box.box-warning,
        .box.box-danger { border-top: none !important; }
        .box-header,
        .box.box-solid > .box-header,
        .box.box-solid.box-primary > .box-header,
        .box.box-solid.box-info > .box-header,
        .box.box-solid.box-success > .box-header,
        .box.box-solid.box-warning > .box-header,
        .box.box-solid.box-danger > .box-header,
        .box.box-primary > .box-header,
        .box.box-info > .box-header {
          background: transparent !important;
          border-bottom: none !important;
          padding: 24px 32px 16px;
          color: #0f172a !important;
        }
        .box-header.with-border { border-bottom: none !important; }
        .box-title,
        .box.box-solid > .box-header .box-title,
        .box.box-solid.box-primary > .box-header .box-title,
        .box.box-solid.box-info > .box-header .box-title {
          font-weight: 700;
          color: #0f172a !important;
          font-size: 16.5px;
          letter-spacing: -0.01em;
        }
        .box-body { padding: 32px; }
        .box-header > .box-tools { top: 14px; right: 16px; }
        .box-header > .box-tools .btn { color: #94a3b8; }
        .box-header > .box-tools .btn:hover { color: #0f172a; }

        /* --- Buttons (shadcn variants) --- */
        .btn {
          font-family: 'Inter', sans-serif;
          font-weight: 500;
          font-size: 13px;
          border-radius: 8px;
          padding: 9px 18px;
          transition: all 0.15s ease;
          letter-spacing: -0.01em;
          border: none;
          cursor: pointer;
          display: inline-flex;
          align-items: center;
          justify-content: center;
          gap: 8px;
          line-height: 1.25;
        }
        .btn-primary {
          background: #0f172a; color: #f1f5f9;
        }
        .btn-primary:hover, .btn-primary:focus {
          background: #1e293b; color: #f1f5f9;
          box-shadow: 0 1px 3px rgba(0,0,0,0.12);
        }
        .btn-success {
          background: #2563eb; color: #ffffff;
          font-weight: 600;
        }
        .btn-success:hover, .btn-success:focus {
          background: #1d4ed8; color: #ffffff;
          box-shadow: 0 1px 3px rgba(0,0,0,0.2);
        }
        .btn-info {
          background: transparent; color: #0f172a;
          border: 1px solid #e2e8f0;
        }
        .btn-info:hover, .btn-info:focus {
          background: #f8fafc; color: #0f172a;
        }
        .btn-danger {
          background: #e11d48; color: #fff; border-radius: 8px;
        }
        .btn-danger:hover, .btn-danger:focus { background: #be123c; color: #fff; }
        .btn-lg { padding: 12px 24px; font-size: 14px; }
        .btn-block { width: 100%; }
        .btn-file {
          background: #0f172a; border: none; color: white;
          border-radius: 8px; font-weight: 500;
        }
        .btn-file:hover { background: #1e293b; }

        /* --- Data Tables (shadcn) --- */
        .dataTables_wrapper { font-size: 13px; }
        .dataTable { border-collapse: separate; border-spacing: 0; }
        .dataTable thead th {
          background: transparent;
          color: #64748b;
          font-weight: 500;
          font-size: 12px;
          text-transform: uppercase;
          letter-spacing: 0.05em;
          padding: 12px 16px !important;
          border-bottom: 1px solid #e2e8f0 !important;
          border-top: none !important;
        }
        .dataTable tbody td {
          padding: 12px 16px !important;
          border-bottom: 1px solid #f8fafc;
          border-top: none !important;
          vertical-align: middle;
        }
        .dataTable tbody tr:hover { background-color: #f8fafc !important; }
        .dataTable tbody tr.selected { background-color: #f8fafc !important; }
        .dataTable tbody tr:last-child td { border-bottom: none; }
        .dataTables_filter input {
          border: 1px solid #e2e8f0 !important;
          border-radius: 8px !important;
          padding: 6px 12px !important;
          font-size: 13px;
          outline: none;
        }
        .dataTables_filter input:focus {
          border-color: #0f172a !important;
          box-shadow: 0 0 0 3px rgba(1,1,1,0.08);
        }
        .dataTables_length select {
          border: 1px solid #e2e8f0 !important;
          border-radius: 8px !important;
          padding: 6px 8px !important;
        }
        .dataTables_info { color: #64748b; font-size: 12px; }
        .dataTables_paginate .paginate_button {
          border-radius: 6px !important;
          border: 1px solid #e2e8f0 !important;
          padding: 4px 10px !important;
          margin: 0 2px !important;
          font-size: 12px !important;
        }
        .dataTables_paginate .paginate_button.current {
          background: #2563eb !important;
          color: #ffffff !important;
          border-color: #2563eb !important;
        }
        .dataTables_paginate .paginate_button:hover {
          background: #f8fafc !important;
          color: #0f172a !important;
          border-color: #e2e8f0 !important;
        }

        /* --- Info Boxes --- */
        .info-box {
          min-height: 64px;
          border-radius: 14px;
          box-shadow: none;
          border: 1px solid #e2e8f0;
          background: #ffffff;
          overflow: hidden;
          margin-bottom: 8px;
        }
        .info-box-icon {
          height: 64px; line-height: 64px;
          border-radius: 14px 0 0 14px;
          width: 56px;
          font-size: 20px;
        }
        .info-box-content {
          padding: 10px 14px;
          font-size: 13px;
          margin-left: 56px;
        }
        .info-box-number { font-weight: 700; font-size: 20px; color: #0f172a; }
        .info-box-text { font-weight: 500; color: #64748b; font-size: 11px; text-transform: uppercase; letter-spacing: 0.05em; }
        .bg-aqua  { background-color: #2563eb !important; }
        .bg-blue  { background-color: #2563eb !important; }
        .bg-teal  { background-color: #0f172a !important; }
        .bg-red   { background-color: #e11d48 !important; }
        .bg-green { background-color: #059669 !important; }
        .bg-purple { background-color: #2563eb !important; }

        /* --- Equations --- */
        .equation-box {
          background: #f8fafc;
          border: none;
          border-left: 3px solid #0f172a;
          border-radius: 10px;
          padding: 16px 24px;
          margin: 12px 0;
          font-family: 'JetBrains Mono', ui-monospace, monospace;
          font-size: 13.5px;
          text-align: center;
          color: #0f172a;
        }
        .equation-label {
          font-weight: 600;
          color: #0f172a;
          margin-right: 16px;
          font-family: 'Inter', sans-serif;
          font-size: 12px;
          text-transform: uppercase;
          letter-spacing: 0.05em;
        }

        /* --- Section Headers --- */
        .section-header {
          color: #0f172a;
          font-weight: 700;
          font-size: 20px;
          margin: 28px 0 12px 0;
          padding-bottom: 10px;
          border-bottom: 1px solid #e2e8f0;
          display: flex;
          align-items: center;
          letter-spacing: -0.01em;
        }
        .section-header .fa { color: #0f172a; margin-right: 10px; font-size: 14px; }

        /* --- About Page --- */
        .about-header {
          background: #0f172a;
          border-radius: 16px;
          padding: 56px 40px 48px;
          text-align: center;
          color: #f1f5f9;
          position: relative;
          overflow: hidden;
        }
        .about-header::before {
          content: '';
          position: absolute;
          top: 0; left: 0; right: 0; bottom: 0;
          background: radial-gradient(ellipse at top, rgba(37,99,235,0.15) 0%, transparent 60%);
          pointer-events: none;
        }
        .about-header h1 {
          color: #f1f5f9;
          font-size: 3.2em;
          font-weight: 800;
          margin-bottom: 8px;
          letter-spacing: -0.04em;
          position: relative;
        }
        .about-header p {
          color: #64748b;
          font-size: 14px;
          font-weight: 400;
          letter-spacing: 0.08em;
          text-transform: uppercase;
          margin: 0;
          position: relative;
        }
        .about-header .fa {
          color: #60a5fa;
          font-size: 2.5em;
          margin-bottom: 16px;
          position: relative;
        }

        /* tier-card styles removed — replaced by inline SVG diagram */

        .developer-card {
          background: #ffffff;
          color: #0f172a;
          border-radius: 16px;
          padding: 28px;
          margin: 10px 0;
          border: 1px solid #e2e8f0;
        }
        .developer-card h4, .developer-card h5 {
          color: #0f172a;
          font-weight: 600;
          letter-spacing: -0.01em;
        }
        .developer-card a {
          color: #2563eb;
          text-decoration: none;
          transition: color 0.15s ease;
        }
        .developer-card a:hover { color: #1d4ed8; }
        .developer-card hr { border-color: #e2e8f0; margin: 16px 0; }
        .developer-card .fa, .developer-card .fas { color: #2563eb; }

        /* --- Inputs (shadcn) --- */
        .selectize-input {
          border: 1px solid #e2e8f0 !important;
          border-radius: 8px !important;
          padding: 8px 12px !important;
          font-size: 13px;
          box-shadow: 0 1px 2px rgba(0,0,0,0.03);
          min-height: 38px;
          transition: border-color 0.15s ease, box-shadow 0.15s ease;
        }
        .selectize-input.focus {
          border-color: #0f172a !important;
          box-shadow: 0 0 0 3px rgba(1,1,1,0.08) !important;
        }
        .selectize-dropdown {
          border: 1px solid #e2e8f0;
          border-radius: 10px;
          margin-top: 4px;
          box-shadow: 0 10px 38px -10px rgba(0,0,0,0.1), 0 10px 20px -15px rgba(0,0,0,0.06);
          overflow: hidden;
          z-index: 10000 !important;
          position: absolute !important;
        }
        .selectize-dropdown-content {
          max-height: 320px;
          overflow-y: auto;
        }
        .selectize-dropdown-content .option {
          padding: 8px 12px;
          font-size: 13px;
          border-radius: 4px;
          margin: 2px 4px;
        }
        .selectize-dropdown-content .option:hover,
        .selectize-dropdown-content .option.active {
          background: #f8fafc;
          color: #0f172a;
        }
        .form-control {
          border: 1px solid #e2e8f0;
          border-radius: 8px;
          padding: 8px 12px;
          font-size: 13px;
          box-shadow: 0 1px 2px rgba(0,0,0,0.03);
          height: auto;
          min-height: 38px;
          transition: border-color 0.15s ease, box-shadow 0.15s ease;
        }
        .form-control:focus {
          border-color: #0f172a;
          box-shadow: 0 0 0 3px rgba(1,1,1,0.08);
          outline: none;
        }

        /* --- Nav Tabs (shadcn) --- */
        .nav-tabs-custom {
          border-radius: 20px;
          border: none;
          box-shadow: none;
          overflow: hidden;
          background: #ffffff;
        }
        .nav-tabs-custom > .nav-tabs {
          background: #f8fafc;
          border-bottom: 1px solid #e2e8f0;
          padding: 8px 12px 0;
        }
        .nav-tabs-custom > .nav-tabs > li > a {
          color: #64748b;
          font-size: 13px;
          font-weight: 500;
          padding: 10px 18px;
          border: none !important;
          border-radius: 8px 8px 0 0;
          margin-right: 2px;
          transition: all 0.15s ease;
        }
        .nav-tabs-custom > .nav-tabs > li > a:hover {
          color: #0f172a;
          background: rgba(0,0,0,0.03);
        }
        .nav-tabs-custom > .nav-tabs > li.active > a {
          border: none !important;
          border-bottom: 2px solid #0f172a !important;
          color: #0f172a;
          font-weight: 600;
          background: transparent;
        }
        .nav-tabs-custom > .tab-content { padding: 24px; }

        /* --- Notifications (shadcn toast) --- */
        .shiny-notification {
          position: fixed;
          top: 24px;
          right: 24px;
          left: auto;
          transform: none;
          background: #ffffff;
          color: #0f172a;
          border: 1px solid #e2e8f0;
          border-left: 4px solid #2563eb;
          border-radius: 12px;
          padding: 20px 24px;
          box-shadow: 0 20px 40px -8px rgba(0,0,0,0.15), 0 4px 12px rgba(0,0,0,0.08);
          font-size: 14px;
          max-width: 440px;
          min-width: 320px;
          z-index: 99999;
        }
        .shiny-notification .shiny-notification-content-text {
          font-weight: 500;
          letter-spacing: -0.01em;
        }
        .shiny-notification-close { color: #94a3b8; font-size: 16px; }
        .shiny-notification-close:hover { color: #0f172a; }
        .progress-bar {
          background: linear-gradient(90deg, #2563eb, #60a5fa);
          border-radius: 9999px;
          transition: width 0.4s ease;
        }
        .progress {
          background: #e2e8f0;
          border-radius: 9999px;
          height: 6px;
          margin-top: 8px;
        }

        /* --- Verbatim/Code Output --- */
        pre, .shiny-text-output {
          background: #f8fafc;
          border: none;
          border-radius: 10px;
          padding: 16px 20px;
          font-family: 'JetBrains Mono', ui-monospace, monospace;
          font-size: 12px;
          color: #475569;
          line-height: 1.7;
        }

        /* --- Help Text --- */
        .help-block {
          color: #64748b;
          font-size: 12.5px;
          line-height: 1.5;
          margin-top: 6px;
        }

        /* --- hr --- */
        .box-body hr {
          border-color: #f8fafc;
          margin: 20px 0;
        }

        /* --- Details/Summary (collapsible) --- */
        details summary {
          cursor: pointer;
          user-select: none;
          padding: 8px 0;
          transition: color 0.15s ease;
        }
        details summary:hover { color: #0f172a !important; }
        details[open] summary { margin-bottom: 8px; }

        /* --- Scrollbar (minimal) --- */
        ::-webkit-scrollbar { width: 6px; height: 6px; }
        ::-webkit-scrollbar-track { background: transparent; }
        ::-webkit-scrollbar-thumb { background: #e2e8f0; border-radius: 9999px; }
        ::-webkit-scrollbar-thumb:hover { background: #94a3b8; }

        /* --- Row spacing --- */
        .row { margin-left: -12px; margin-right: -12px; }
        .row > [class*='col-'] { padding-left: 12px; padding-right: 12px; }

        /* --- Animations --- */
        @keyframes fadeIn {
          from { opacity: 0; }
          to   { opacity: 1; }
        }
        .tab-pane.active { animation: fadeIn 0.3s ease both; }

        /* Scroll reveal animations */
        .reveal {
          opacity: 0;
          transform: translateY(40px);
          transition: opacity 0.8s cubic-bezier(0.16, 1, 0.3, 1),
                      transform 0.8s cubic-bezier(0.16, 1, 0.3, 1);
        }
        .reveal-left {
          opacity: 0;
          transform: translateX(-60px);
          transition: opacity 0.8s cubic-bezier(0.16, 1, 0.3, 1),
                      transform 0.8s cubic-bezier(0.16, 1, 0.3, 1);
        }
        .reveal-right {
          opacity: 0;
          transform: translateX(60px);
          transition: opacity 0.8s cubic-bezier(0.16, 1, 0.3, 1),
                      transform 0.8s cubic-bezier(0.16, 1, 0.3, 1);
        }
        .revealed, .reveal-left.revealed, .reveal-right.revealed {
          opacity: 1;
          transform: none;
        }
        /* Staggered children */
        .reveal-stagger > * {
          opacity: 0;
          transform: translateY(24px);
          transition: opacity 0.6s cubic-bezier(0.16, 1, 0.3, 1),
                      transform 0.6s cubic-bezier(0.16, 1, 0.3, 1);
        }
        .reveal-stagger.revealed > *:nth-child(1) { transition-delay: 0s; opacity: 1; transform: none; }
        .reveal-stagger.revealed > *:nth-child(2) { transition-delay: 0.1s; opacity: 1; transform: none; }
        .reveal-stagger.revealed > *:nth-child(3) { transition-delay: 0.2s; opacity: 1; transform: none; }
        .reveal-stagger.revealed > *:nth-child(4) { transition-delay: 0.3s; opacity: 1; transform: none; }
        .reveal-stagger.revealed > *:nth-child(5) { transition-delay: 0.4s; opacity: 1; transform: none; }

        /* Hero gradient pulse */
        @keyframes gradientShift {
          0%, 100% { background-position: 0% 50%; }
          50% { background-position: 100% 50%; }
        }

        /* ---- Funnel animation ---- */
        .funnel-viz {
          display: flex;
          align-items: flex-start;
          justify-content: center;
          max-width: 660px;
          margin: 40px auto 0;
        }
        /* Stages */
        .funnel-stage {
          display: flex;
          flex-direction: column;
          align-items: center;
          gap: 10px;
        }
        .funnel-stage-label {
          font-size: 10px;
          font-weight: 600;
          letter-spacing: 0.12em;
          text-transform: uppercase;
          color: #64748b;
        }
        .funnel-stage-number {
          font-size: 22px;
          font-weight: 800;
          color: #f1f5f9;
          letter-spacing: -0.03em;
        }
        /* Dots cloud for genes */
        .gene-cloud {
          position: relative;
          width: 90px;
          height: 72px;
        }
        .gene-dot {
          position: absolute;
          width: 5px;
          height: 5px;
          border-radius: 50%;
          opacity: 0;
          animation: genePulse 3s ease-in-out infinite;
        }
        @keyframes genePulse {
          0%, 100% { opacity: 0.15; transform: scale(0.8); }
          50% { opacity: 0.7; transform: scale(1.2); }
        }
        /* Pathway clusters */
        .pathway-cluster {
          display: flex;
          flex-wrap: wrap;
          gap: 4px;
          justify-content: center;
          align-content: center;
          width: 60px;
          height: 72px;
        }
        .pathway-pip {
          width: 14px;
          height: 14px;
          border-radius: 4px;
          opacity: 0;
          animation: pipFade 3s ease-in-out infinite;
        }
        @keyframes pipFade {
          0%, 100% { opacity: 0.2; transform: scale(0.9); }
          50% { opacity: 0.8; transform: scale(1); }
        }
        /* Super-pathway blocks */
        .sp-block-row {
          display: flex;
          flex-wrap: wrap;
          gap: 5px;
          justify-content: center;
          align-content: center;
          width: 55px;
          height: 72px;
        }
        .sp-block {
          width: 20px;
          height: 20px;
          border-radius: 5px;
          opacity: 0;
          animation: blockPop 3s ease-in-out infinite;
        }
        @keyframes blockPop {
          0%, 100% { opacity: 0.25; transform: scale(0.85); }
          50% { opacity: 1; transform: scale(1.05); }
        }
        /* DEG cloud */
        .deg-cloud {
          position: relative;
          width: 68px;
          height: 72px;
        }
        .deg-dot {
          position: absolute;
          width: 6px;
          height: 6px;
          border-radius: 50%;
          opacity: 0;
          animation: genePulse 3s ease-in-out infinite;
        }
        .funnel-stage-sublabel {
          font-size: 9px;
          font-weight: 500;
          letter-spacing: 0.08em;
          text-transform: uppercase;
          color: #94a3b8;
          margin-top: 2px;
        }
        /* Flow arrows */
        .funnel-arrow {
          position: relative;
          margin-top: 32px;
          width: 48px;
          flex-shrink: 0;
          height: 2px;
          background: rgba(96,165,250,0.4);
        }
        .funnel-arrow::after {
          content: '';
          position: absolute;
          right: -6px;
          top: -4px;
          border-left: 7px solid rgba(96,165,250,0.6);
          border-top: 5px solid transparent;
          border-bottom: 5px solid transparent;
        }

        /* File queue cards */
        .fq-card { background:#fff; border:1px solid #e2e8f0; border-radius:10px; padding:16px; margin-bottom:12px; transition:border-color 0.15s; }
        .fq-card:hover { border-color:#cbd5e1; }
        .fq-card-header { display:flex; align-items:center; justify-content:space-between; margin-bottom:10px; }
        .fq-card-filename { font-weight:600; color:#0f172a; font-size:13px; }
        .fq-status-dot { width:8px; height:8px; border-radius:50%; display:inline-block; margin-right:8px; }
        .fq-status-pending  { background:#94a3b8; }
        .fq-status-running  { background:#3b82f6; animation:genePulse 1.5s infinite; }
        .fq-status-complete { background:#22c55e; }
        .fq-status-error    { background:#ef4444; }
        .fq-remove-btn { background:none; border:none; color:#94a3b8; cursor:pointer; font-size:16px; padding:4px; }
        .fq-remove-btn:hover { color:#e11d48; }
        .fq-settings-row { display:flex; gap:10px; margin-bottom:10px; }
        .fq-settings-row select, .fq-settings-row input[type='text'] {
          flex:1; padding:6px 10px; border:1px solid #e2e8f0; border-radius:6px; font-size:13px; color:#0f172a;
        }
        .fq-run-btn { width:100%; padding:8px; border:none; border-radius:8px; background:#22c55e; color:#fff; font-weight:600; font-size:13px; cursor:pointer; }
        .fq-run-btn:hover { background:#16a34a; }
        .fq-run-btn:disabled { background:#cbd5e1; cursor:not-allowed; }
        .fq-status-line { font-size:12px; color:#64748b; margin-top:8px; }
        .fq-stale-warning { color:#f59e0b; font-size:11px; margin-top:4px; }

        /* Methodology cards */
        .methodology-card {
          background: #ffffff;
          border: 1px solid #e2e8f0;
          border-radius: 16px;
          padding: 28px 32px;
        }

        /* Number counter animation */
        @keyframes countUp {
          from { opacity: 0; transform: translateY(10px); }
          to { opacity: 1; transform: translateY(0); }
        }

        /* ============================================================
           Pathway Browser Styles
           ============================================================ */

        /* Search bar — Spotlight style */
        .pb-search-bar { position: relative; margin-bottom: 12px; }
        .pb-search-input-wrap {
          position: relative; display: flex; align-items: center;
        }
        .pb-search-input {
          width: 100%; padding: 14px 44px 14px 44px;
          border: 2px solid #e2e8f0; border-radius: 12px;
          font-size: 15px; background: #ffffff; color: #0f172a;
          outline: none; transition: border-color 0.2s, box-shadow 0.2s;
        }
        .pb-search-input:focus {
          border-color: #2563eb;
          box-shadow: 0 0 0 4px rgba(37,99,235,0.1);
        }
        .pb-search-input::placeholder { color: #94a3b8; font-weight: 400; }
        .pb-search-clear-btn {
          position: absolute; right: 12px; top: 50%; transform: translateY(-50%);
          border: none; background: #f1f5f9; color: #64748b; cursor: pointer;
          padding: 4px 8px; font-size: 12px; border-radius: 6px;
        }
        .pb-search-clear-btn:hover { background: #e2e8f0; color: #0f172a; }
        .pb-search-results {
          position: absolute; top: 100%; left: 0; right: 0; z-index: 100;
          background: #ffffff; border: 1px solid #e2e8f0; border-radius: 8px;
          margin-top: 4px; max-height: 320px; overflow-y: auto;
          box-shadow: 0 4px 16px rgba(0,0,0,0.08);
        }
        .pb-search-hit {
          padding: 8px 14px; cursor: pointer; font-size: 13px;
          border-bottom: 1px solid #f8fafc; transition: background 0.1s;
        }
        .pb-search-hit:last-child { border-bottom: none; }
        .pb-search-hit:hover { background: #f8fafc; }
        .pb-search-hit-name { font-weight: 600; color: #0f172a; }
        .pb-search-hit-path { font-size: 11px; color: #64748b; margin-top: 2px; }
        .pb-search-hit-type {
          display: inline-block; font-size: 10px; font-weight: 600;
          padding: 1px 6px; border-radius: 4px; margin-right: 6px;
          vertical-align: middle;
        }
        .pb-search-hit-type-gene { background: #f8fafc; color: #0f172a; }
        .pb-search-hit-type-pathway { background: #f0fdf4; color: #16a34a; }

        /* Stats bar — subtle, below search */
        .pb-stats-bar {
          display: flex; gap: 6px; padding: 6px 4px 0;
          font-size: 11px; color: #94a3b8;
        }
        .pb-stat { display: inline-flex; align-items: center; gap: 3px; }
        .pb-stat b { color: #64748b; font-weight: 600; }
        .pb-stat::after { content: '\\00b7'; margin-left: 6px; color: #cbd5e1; }
        .pb-stat:last-child::after { content: none; }

        /* Enrichment controls — compact inline */
        .pb-enrichment-controls {
          display: inline-flex; align-items: center; gap: 8px;
          padding: 6px 12px;
          background: #f8fafc; border-radius: 8px; border: 1px solid #e2e8f0;
          font-size: 12px;
        }
        .pb-enrichment-label { font-weight: 600; color: #475569; margin: 0; font-size: 11px; }
        .pb-enrichment-select {
          padding: 4px 8px; border: 1px solid #d4d4d8; border-radius: 6px;
          font-size: 12px; background: #ffffff;
          min-width: 200px; max-width: 360px;
        }
        /* Side-by-side layout */
        .pb-split-container {
          display: flex; gap: 16px; min-height: 500px;
        }
        .pb-split-left { flex: 3; min-width: 0; overflow: hidden; }
        .pb-split-right { flex: 2; min-width: 0; }
        @media (max-width: 992px) {
          .pb-split-container { flex-direction: column; }
        }

        /* Tree container */
        .pb-tree-container {
          height: 100%; max-height: calc(100vh - 320px);
          overflow-y: auto;
          border: none; border-radius: 8px;
          padding: 4px;
          background: #f8fafc;
        }

        /* P1 nodes (super-pathways) */
        .pb-p1 {
          margin-bottom: 6px; padding-bottom: 6px;
          border-bottom: 1px solid #e2e8f0;
        }
        .pb-p1:last-child { border-bottom: none; margin-bottom: 0; }
        .pb-p1-header {
          display: flex; align-items: center; gap: 8px;
          padding: 11px 14px; cursor: pointer;
          border-radius: 8px; font-size: 14px; font-weight: 700;
          color: #0f172a; background: #ffffff; border: 1px solid #e2e8f0;
          transition: all 0.15s; letter-spacing: -0.01em;
        }
        .pb-p1-header:hover { background: #f1f5f9; border-color: #cbd5e1; }
        .pb-p1.expanded > .pb-p1-header {
          background: #eef2ff; border-color: #c7d2fe; color: #0f172a;
        }

        /* C1 nodes */
        .pb-c1-list {
          max-height: 0; overflow: hidden;
          transition: max-height 0.35s cubic-bezier(0.4, 0, 0.2, 1);
          padding-left: 8px; padding-top: 4px;
          border-left: 1px solid #e2e8f0; margin-left: 18px;
        }
        .pb-p1.expanded > .pb-c1-list { max-height: 5000px; }
        .pb-c1 { margin-top: 3px; }
        .pb-c1-header {
          display: flex; align-items: center; gap: 8px;
          padding: 7px 12px; cursor: pointer;
          border-radius: 6px; font-size: 13px; font-weight: 500;
          color: #475569; background: transparent; border: 1px solid transparent;
          transition: all 0.15s;
        }
        .pb-c1-header:hover { background: #f8fafc; border-color: #e2e8f0; }
        .pb-c1.expanded > .pb-c1-header {
          background: #f8fafc; border-color: #e2e8f0; color: #0f172a;
        }

        /* CAll nodes */
        .pb-call-list {
          max-height: 0; overflow: hidden;
          transition: max-height 0.3s cubic-bezier(0.4, 0, 0.2, 1);
          padding-left: 6px;
          border-left: 1px solid #f1f5f9; margin-left: 14px;
        }
        .pb-c1.expanded > .pb-call-list { max-height: 5000px; }
        .pb-call {
          padding: 4px 10px; cursor: pointer;
          border-radius: 6px; font-size: 11.5px;
          color: #52525b; border: 1px solid transparent;
          transition: all 0.12s;
        }
        .pb-call:hover { background: #f8fafc; border-color: #e2e8f0; }
        .pb-call.selected {
          background: #f8fafc; border-color: #e2e8f0; color: #0f172a; font-weight: 500;
        }

        /* Chevron */
        .pb-chevron {
          display: inline-block; width: 16px; text-align: center;
          font-size: 11px; color: #94a3b8;
          transition: transform 0.2s;
          flex-shrink: 0;
        }
        .expanded > .pb-p1-header .pb-chevron,
        .expanded > .pb-c1-header .pb-chevron {
          transform: rotate(90deg); color: #0f172a;
        }

        /* Badges */
        .pb-badge {
          font-size: 10px; font-weight: 600; padding: 2px 7px;
          border-radius: 9999px; background: #f8fafc; color: #0f172a;
          margin-left: auto; flex-shrink: 0;
        }
        .pb-badge-genes {
          font-size: 10px; padding: 2px 7px;
          border-radius: 9999px; background: #f8fafc; color: #64748b;
          flex-shrink: 0;
        }

        /* Detail panel */
        .pb-detail {
          margin-top: 0; padding: 20px 24px;
          border: 1px solid #e2e8f0; border-radius: 12px;
          background: #ffffff;
          height: 100%; max-height: calc(100vh - 320px);
          overflow-y: auto;
          display: flex; flex-direction: column;
          box-shadow: 0 1px 3px rgba(0,0,0,0.04);
        }
        .pb-detail-empty {
          display: flex; flex-direction: column; align-items: center;
          justify-content: center; height: 100%; color: #94a3b8;
          text-align: center; padding: 40px 20px;
        }
        .pb-detail-header {
          position: sticky; top: 0; z-index: 1;
          background: #ffffff; padding-bottom: 10px;
          border-bottom: 1px solid #f1f5f9;
          display: flex; align-items: center; gap: 10px; margin-bottom: 10px;
        }
        .pb-detail-title { font-size: 16px; font-weight: 700; color: #0f172a; letter-spacing: -0.01em; }
        .pb-detail-id { font-size: 11px; color: #94a3b8; font-family: monospace; }
        .pb-detail-close {
          border: none; background: none;
          color: #94a3b8; cursor: pointer; font-size: 14px; padding: 4px;
        }
        .pb-detail-close:hover { color: #52525b; }
        .pb-detail-save-btn {
          border: none; background: none;
          color: #94a3b8; cursor: pointer; font-size: 14px; padding: 4px;
        }
        .pb-detail-save-btn:hover { color: #2563eb; }
        .pb-tree-toggle-btn:hover { background: #f1f5f9 !important; border-color: #cbd5e1 !important; color: #0f172a !important; }
        .pb-detail-path {
          font-size: 12px; color: #64748b; margin-bottom: 12px;
        }
        .pb-detail-path .pb-path-p1 {
          font-weight: 700; margin-right: 2px;
        }
        .pb-detail-path .pb-path-sep {
          margin: 0 4px; color: #cbd5e1;
        }
        /* Empty state hierarchy diagram */
        .pb-empty-hierarchy {
          display: flex; flex-direction: column; gap: 4px; margin-bottom: 16px;
        }
        .pb-empty-level {
          display: flex; align-items: center; gap: 6px; font-size: 11px; color: #94a3b8;
        }
        .pb-empty-block {
          width: 32px; height: 8px; border-radius: 3px;
        }
        .pb-empty-level-1 .pb-empty-block { background: #2563eb; width: 40px; height: 10px; }
        .pb-empty-level-2 .pb-empty-block { background: #60a5fa; width: 28px; }
        .pb-empty-level-3 .pb-empty-block { background: #bfdbfe; width: 20px; }
        .pb-detail-gene-header {
          font-size: 12px; color: #52525b; margin-bottom: 8px;
        }
        .pb-detail-search-note {
          margin-left: 8px; color: #0f172a; font-weight: 500;
        }
        .pb-detail-enrichment-info {
          font-size: 11px; color: #64748b; padding: 6px 10px;
          background: #f1f5f9; border-radius: 6px; margin-bottom: 8px;
          font-family: 'SF Mono', 'Fira Code', monospace;
        }
        .pb-detail-enrichment-info .enrich-label { font-weight: 600; color: #475569; }
        .pb-detail-enrichment-info .enrich-na { color: #94a3b8; font-style: italic; }
        .pb-gene-list {
          display: flex; flex-wrap: wrap; gap: 5px;
          max-height: 160px; overflow-y: auto;
          padding: 4px 0; flex: 0 1 auto;
        }
        .pb-gene-chip {
          display: inline-block; padding: 3px 8px;
          border-radius: 6px; font-size: 11px; font-family: monospace;
          background: #f8fafc; color: #334155;
          transition: all 0.1s;
        }
        .pb-gene-chip.highlighted {
          background: #f8fafc; color: #0f172a; font-weight: 600;
        }
        .pb-gene-chip.de-up {
          background: #fff1f2; color: #e11d48; font-weight: 600;
          border: 1px solid #fecdd3;
        }
        .pb-gene-chip.de-down {
          background: #eef2ff; color: #6366f1; font-weight: 600;
          border: 1px solid #c7d2fe;
        }
        .pb-gene-chip.de-up.highlighted {
          background: #e11d48; color: #fff;
        }
        .pb-gene-chip.de-down.highlighted {
          background: #6366f1; color: #fff;
        }
        .pb-de-legend {
          font-size: 11px; font-weight: 600; padding: 2px 8px;
          border-radius: 9999px; margin-left: 4px;
        }
        .pb-de-legend-up { background: #fff1f2; color: #e11d48; }
        .pb-de-legend-down { background: #eef2ff; color: #6366f1; }

        /* Gene FC on chips */
        .pb-gene-fc {
          font-size: 9px; opacity: 0.75; margin-left: 3px;
          font-weight: 400;
        }
        /* FC intensity levels — UP (rose) */
        .pb-gene-chip.de-up.de-intensity-1 { background: rgba(225,29,72,0.08); }
        .pb-gene-chip.de-up.de-intensity-2 { background: rgba(225,29,72,0.16); }
        .pb-gene-chip.de-up.de-intensity-3 { background: rgba(225,29,72,0.24); }
        .pb-gene-chip.de-up.de-intensity-4 { background: rgba(225,29,72,0.35); }
        /* FC intensity levels — DOWN (indigo) */
        .pb-gene-chip.de-down.de-intensity-1 { background: rgba(99,102,241,0.08); }
        .pb-gene-chip.de-down.de-intensity-2 { background: rgba(99,102,241,0.16); }
        .pb-gene-chip.de-down.de-intensity-3 { background: rgba(99,102,241,0.24); }
        .pb-gene-chip.de-down.de-intensity-4 { background: rgba(99,102,241,0.35); }

        /* Mini log2FC bar chart */
        .pb-fc-chart {
          margin-top: 10px; padding: 8px 0; border-top: 1px solid #f1f5f9;
          max-height: 200px; overflow-y: auto; flex: 0 1 auto;
        }
        .pb-fc-chart-title {
          font-size: 11px; font-weight: 600; color: #475569;
          margin-bottom: 6px; display: flex; align-items: center; gap: 6px;
        }
        .pb-fc-chart-title span { font-weight: 400; color: #94a3b8; }
        .pb-fc-row {
          display: flex; align-items: center; gap: 4px; height: 18px;
          margin-bottom: 2px;
        }
        .pb-fc-gene {
          width: 64px; font-size: 10px; font-family: monospace; color: #334155;
          text-align: right; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
          flex-shrink: 0;
        }
        .pb-fc-bar-bg {
          flex: 1; height: 12px; position: relative;
          background: #f8fafc; border-radius: 3px;
        }
        .pb-fc-bar {
          position: absolute; top: 1px; height: 10px; border-radius: 2px;
          min-width: 2px; transition: width 0.2s;
        }
        .pb-fc-bar.up { background: #e11d48; }
        .pb-fc-bar.down { background: #6366f1; }
        .pb-fc-center {
          position: absolute; left: 50%; top: 0; bottom: 0; width: 1px;
          background: #cbd5e1;
        }
        .pb-fc-val {
          width: 44px; font-size: 9px; font-family: monospace; color: #64748b;
          text-align: left; flex-shrink: 0;
        }

        /* 3-stage filtering indicator */
        .pb-stage-indicator {
          display: flex; align-items: stretch; gap: 0;
          margin: 8px 0; padding: 6px 0;
          border-top: 1px solid #f1f5f9;
          border-bottom: 1px solid #f1f5f9;
        }
        .pb-stage {
          flex: 1; display: flex; flex-direction: column; align-items: center;
          padding: 6px 4px; position: relative;
          font-size: 10px;
        }
        .pb-stage:not(:last-child)::after {
          content: ''; position: absolute; right: -1px; top: 20%; height: 60%;
          width: 1px; background: #e2e8f0;
        }
        .pb-stage-icon {
          width: 20px; height: 20px; border-radius: 50%;
          display: flex; align-items: center; justify-content: center;
          font-size: 10px; font-weight: 700; margin-bottom: 3px;
        }
        .pb-stage-icon.pass { background: #dcfce7; color: #059669; }
        .pb-stage-icon.fail { background: #fee2e2; color: #dc2626; }
        .pb-stage-icon.na { background: #f1f5f9; color: #94a3b8; }
        .pb-stage-label {
          font-size: 9px; font-weight: 600; color: #475569;
          text-transform: uppercase; letter-spacing: 0.03em;
          text-align: center; line-height: 1.2;
        }
        .pb-stage-vals {
          font-size: 9px; color: #64748b; text-align: center;
          margin-top: 2px; line-height: 1.3;
        }
        .pb-stage-vals .pass-val { color: #059669; font-weight: 600; }
        .pb-stage-vals .fail-val { color: #dc2626; font-weight: 600; }

        /* Gene FC table */
        .pb-gene-table-wrap {
          margin-top: 12px; border-top: 1px solid #e2e8f0; padding-top: 12px;
        }
        .pb-gene-table-header {
          display: flex; align-items: center; gap: 10px; margin-bottom: 8px;
        }
        .pb-gene-table-header label {
          font-size: 12px; font-weight: 600; color: #334155; margin: 0;
        }
        .pb-gene-table-group-select {
          font-size: 11px !important; padding: 2px 8px !important;
          border: 1px solid #cbd5e1 !important;
          border-radius: 6px !important; background: #fff !important;
          color: #334155 !important;
          min-width: 200px !important; max-width: 400px;
          width: auto !important; height: auto !important;
        }
        .pb-gene-table {
          width: 100%; border-collapse: collapse; font-size: 11px;
          font-family: 'SF Mono', 'Fira Code', monospace;
        }
        .pb-gene-table th {
          text-align: left; padding: 5px 8px; font-weight: 600;
          color: #64748b; border-bottom: 2px solid #e2e8f0;
          cursor: pointer; user-select: none; white-space: nowrap;
          font-size: 10px; text-transform: uppercase; letter-spacing: 0.03em;
        }
        .pb-gene-table th:hover { color: #0f172a; }
        .pb-gene-table th .sort-arrow { margin-left: 3px; font-size: 9px; }
        .pb-gene-table td {
          padding: 4px 8px; border-bottom: 1px solid #f1f5f9;
        }
        .pb-gene-table tr:hover td { background: #f8fafc; }
        .pb-gene-table .fc-up { color: #e11d48; font-weight: 600; }
        .pb-gene-table .fc-down { color: #6366f1; font-weight: 600; }
        .pb-gene-table .padj-val { color: #64748b; }
        .pb-gene-table .dir-badge {
          font-size: 9px; font-weight: 700; padding: 1px 6px;
          border-radius: 9999px; text-transform: uppercase;
        }
        .pb-gene-table .dir-badge.dir-up { background: #fff1f2; color: #e11d48; }
        .pb-gene-table .dir-badge.dir-down { background: #eef2ff; color: #6366f1; }
        .pb-gene-table-scroll {
          max-height: 300px; overflow-y: auto; flex: 0 1 auto;
        }

        /* Scatter-selected tree nodes — uses --sp-color custom property */
        .pb-call.scatter-selected {
          border-left: 3px solid var(--sp-color, #f59e0b) !important;
          background: var(--sp-bg, #fffbeb) !important;
        }
        .pb-call.scatter-selected::before {
          content: '\\2605'; margin-right: 4px; color: var(--sp-color, #f59e0b); font-size: 11px;
        }
        /* Selected count badges on P1/C1 */
        .pb-selected-count {
          font-size: 10px; font-weight: 700; padding: 1px 7px;
          border-radius: 9999px; background: #fef3c7; color: #92400e;
          margin-left: 4px; flex-shrink: 0;
        }
        /* Selected pathways summary panel in browser */
        .pb-sel-summary {
          margin-bottom: 14px; padding: 14px 16px;
          background: #f8fafc;
          border: 1px solid #e2e8f0; border-radius: 10px;
        }
        .pb-sel-summary-header {
          display: flex; align-items: center; justify-content: space-between;
          margin-bottom: 10px;
        }
        .pb-sel-summary-title {
          font-size: 13px; font-weight: 700; color: #0f172a;
        }
        .pb-sel-summary-toggle {
          font-size: 11px; color: #64748b; cursor: pointer; border: none;
          background: #e2e8f0; padding: 3px 10px; border-radius: 6px;
          font-weight: 600;
        }
        .pb-sel-summary-toggle:hover { background: #cbd5e1; }
        .pb-sel-group {
          margin-bottom: 8px;
        }
        .pb-sel-group:last-child { margin-bottom: 0; }
        .pb-sel-group-header {
          display: flex; align-items: center; gap: 6px;
          font-size: 12px; font-weight: 700; margin-bottom: 4px; padding: 2px 0;
        }
        .pb-sel-group-dot {
          width: 10px; height: 10px; border-radius: 50%; flex-shrink: 0;
        }
        .pb-sel-group-name { color: #0f172a; }
        .pb-sel-group-count { font-size: 10px; color: #64748b; font-weight: 500; }
        .pb-sel-group-items {
          display: flex; flex-wrap: wrap; gap: 4px; padding-left: 16px;
        }
        .pb-sel-chip {
          font-size: 11px; padding: 2px 8px; border-radius: 4px;
          background: rgba(255,255,255,0.7); color: #44403c;
          cursor: pointer; transition: all 0.12s;
          border: 1px solid rgba(0,0,0,0.06); max-width: 260px;
          overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
        }
        .pb-sel-chip:hover { background: #fff; border-color: #2563eb; color: #0f172a; }
        /* Selection filter bar — compact, dark-accent */
        .pb-selected-filter-wrap {
          display: inline-flex; align-items: center; gap: 8px;
          padding: 6px 12px;
          background: #0f172a; border: 1px solid #1e293b;
          border-radius: 8px; font-size: 12px;
        }
        .pb-selected-filter-badge {
          font-weight: 700; color: #fff;
          background: #2563eb; padding: 2px 8px; border-radius: 9999px;
          font-size: 11px;
        }
        .pb-selected-filter-label {
          color: #94a3b8; font-weight: 500; font-size: 11px;
        }
        .pb-selected-filter-wrap label {
          display: flex; align-items: center; gap: 4px;
          font-size: 11px; color: #cbd5e1; cursor: pointer; margin: 0;
        }
        .pb-selected-filter-wrap label input { margin: 0; }
        .pb-selected-filter-clear {
          border: none; background: none; color: #64748b;
          cursor: pointer; font-size: 12px; padding: 2px 4px;
        }
        .pb-selected-filter-clear:hover { color: #f1f5f9; }
        .pb-selected-filter-show {
          border: 1px solid #334155; background: none; color: #94a3b8;
          cursor: pointer; font-size: 10px; padding: 2px 8px; border-radius: 4px;
        }
        .pb-selected-filter-show:hover { color: #f1f5f9; border-color: #64748b; }

        /* Pathway Change toolbar */
        .afc-toolbar {
          display: flex; align-items: center; gap: 12px; flex-wrap: wrap;
          padding: 10px 16px; background: #fff; border: 1px solid #e2e8f0;
          border-radius: 10px; margin-bottom: 12px;
        }
        .afc-toolbar .form-group { margin-bottom: 0; }
        .afc-toolbar-label {
          display: block; font-size: 10px; font-weight: 600; color: #94a3b8;
          text-transform: uppercase; letter-spacing: 0.05em; margin-bottom: 2px;
        }
        .afc-toolbar .control-label { font-size: 11px; color: #64748b; font-weight: 500; }
        .afc-toolbar .selectize-input { min-height: 34px; }
        .afc-toolbar-sep { width: 1px; height: 28px; background: #e2e8f0; flex-shrink: 0; }
        .afc-toolbar-actions {
          display: flex; align-items: center; gap: 8px; margin-left: auto;
        }
        .afc-toolbar .btn-sm { padding: 5px 10px; font-size: 12px; }
        .afc-toolbar .checkbox { margin: 0; }
        .afc-toolbar .checkbox label { font-size: 12px; color: #64748b; font-weight: 500; padding-left: 20px; }
        .afc-toolbar .radio-inline { font-size: 12px; color: #64748b; font-weight: 500; padding-top: 0; }
        .afc-toolbar .shiny-input-radiogroup { margin-bottom: 0; }
        .afc-toolbar .shiny-options-group { margin-top: 0; }
        .afc-toolbar .irs { margin-top: 0; margin-bottom: 0; }
        .afc-toolbar .irs--shiny .irs-bar { background: #2563eb; }
        .afc-settings-panel {
          padding: 16px; background: #f8fafc; border: 1px solid #e2e8f0;
          border-radius: 8px; margin-bottom: 12px; display: none;
        }
        .afc-settings-panel .form-group { margin-bottom: 8px; }
        .afc-settings-panel .control-label { font-size: 11px; color: #64748b; font-weight: 500; }
        .afc-counts-badge {
          display: flex; align-items: center; gap: 10px;
          padding: 8px 14px; background: #f8fafc; border: 1px solid #e2e8f0;
          border-radius: 8px; font-size: 12px; white-space: nowrap;
        }
        .afc-counts-badge .count-num {
          font-weight: 700; font-size: 14px; color: #0f172a;
        }
        .afc-counts-badge .count-label {
          color: #64748b; font-size: 11px;
        }
        .afc-counts-badge .count-sep {
          width: 1px; height: 16px; background: #e2e8f0;
        }
        .afc-explore-bar {
          margin: 12px 0; width: 100%; box-sizing: border-box;
        }
        .afc-explore-btn {
          display: flex; align-items: center; justify-content: center; gap: 10px;
          width: 100%; padding: 14px 24px;
          background: linear-gradient(135deg, #0f172a 0%, #1e3a5f 100%);
          color: #fff; border: none; border-radius: 12px;
          font-size: 15px; font-weight: 600; cursor: pointer;
          transition: all 0.2s;
          box-shadow: 0 8px 24px rgba(0,0,0,0.15);
        }
        .afc-explore-btn:hover {
          box-shadow: 0 12px 32px rgba(0,0,0,0.25);
          transform: translateY(-1px);
        }
        .afc-explore-btn .fa, .afc-explore-btn .fas { font-size: 14px; }
        .afc-explore-count {
          display: inline-flex; align-items: center; justify-content: center;
          background: rgba(37,99,235,0.9); padding: 2px 10px;
          border-radius: 20px; font-size: 13px; font-weight: 700;
          min-width: 24px;
        }

        /* Color panel — three-mode (palette / highlight / custom) */
        .afc-color-panel-wrap {
          padding: 16px; background: #f8fafc; border: 1px solid #e2e8f0;
          border-radius: 8px; margin-bottom: 12px;
        }
        .afc-color-mode-toggle {
          display: flex; gap: 0; margin-bottom: 14px;
          border: 1px solid #e2e8f0; border-radius: 6px; overflow: hidden;
          width: fit-content;
        }
        .afc-mode-btn {
          padding: 6px 18px; font-size: 12px; font-weight: 600;
          border: none; background: #fff; color: #64748b; cursor: pointer;
          transition: all 0.15s; border-right: 1px solid #e2e8f0;
        }
        .afc-mode-btn:last-child { border-right: none; }
        .afc-mode-btn:hover { background: #f1f5f9; }
        .afc-mode-btn.afc-mode-active {
          background: #2563eb; color: #fff;
        }
        /* Palette swatches row */
        .afc-palette-section { }
        .afc-palette-row {
          display: flex; gap: 8px; flex-wrap: wrap; margin-bottom: 12px;
        }
        .afc-palette-swatch {
          display: flex; flex-direction: column; align-items: center; gap: 4px;
          padding: 8px 10px 6px; border: 2px solid #e2e8f0; border-radius: 8px;
          background: #fff; cursor: pointer; transition: all 0.15s;
          min-width: 64px;
        }
        .afc-palette-swatch:hover { border-color: #94a3b8; }
        .afc-palette-swatch.active { border-color: #2563eb; box-shadow: 0 0 0 2px rgba(37,99,235,0.2); }
        .afc-swatch-dots {
          display: flex; gap: 3px; flex-wrap: wrap; justify-content: center; max-width: 48px;
        }
        .afc-swatch-dot {
          width: 8px; height: 8px; border-radius: 50%;
        }
        .afc-swatch-label {
          font-size: 10px; font-weight: 600; color: #475569; white-space: nowrap;
        }
        /* Preview grid (shows color-to-pathway mapping) */
        .afc-preview-grid {
          display: flex; flex-wrap: wrap; gap: 6px 12px; padding: 4px 0;
        }
        .afc-preview-item {
          display: flex; align-items: center; gap: 5px; font-size: 11px; color: #475569;
        }
        .afc-preview-dot {
          width: 10px; height: 10px; border-radius: 50%; flex-shrink: 0;
        }
        /* Highlight mode */
        .afc-highlight-section { display: none; }
        .afc-highlight-row {
          display: flex; align-items: center; gap: 12px; flex-wrap: wrap; margin-bottom: 12px;
        }
        .afc-highlight-row > label {
          font-size: 11px; font-weight: 600; color: #475569; margin: 0;
        }
        .afc-highlight-row .form-group { margin-bottom: 0; }
        .afc-highlight-row .colourpicker-input-container { width: 60px; }
        .afc-highlight-row select {
          padding: 5px 8px; border: 1px solid #d4d4d8; border-radius: 6px;
          font-size: 12px; background: #fff; min-width: 180px;
        }
        .afc-highlight-row .irs { width: 120px; }
        /* Custom mode */
        .afc-custom-section { display: none; }
        .afc-custom-grid {
          max-height: 280px; overflow-y: auto; padding: 4px 0;
          display: grid; grid-template-columns: 1fr 1fr; gap: 6px 16px;
        }
        .afc-custom-item {
          display: flex; align-items: center; gap: 8px;
        }
        .afc-custom-item label {
          font-size: 11px; font-weight: 500; color: #475569; margin: 0;
          flex: 1; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
        }
        .afc-custom-item .colourpicker-input-container { width: 50px; }
        .afc-custom-item .form-group { margin-bottom: 0; }
        .afc-custom-actions {
          display: flex; gap: 8px; margin-top: 10px;
        }
        .afc-custom-actions .btn { font-size: 11px; padding: 4px 14px; }

        /* Plot footnote */
        .afc-plot-footnote {
          font-size: 11px; color: #94a3b8; padding: 8px 4px 0;
          border-top: 1px solid #f1f5f9; margin-top: 4px;
        }

        /* Enrichment overlay classes */
        .pb-enriched-up { border-left: 3px solid #e11d48 !important; }
        .pb-enriched-down { border-left: 3px solid #6366f1 !important; }
        .pb-enriched-mixed { border-left: 3px solid #64748b !important; }
        .pb-enrichment-badge {
          font-size: 9px; font-weight: 700; padding: 1px 6px;
          border-radius: 4px; margin-left: 6px; flex-shrink: 0;
        }
        .pb-enrichment-badge-up { background: #fff1f2; color: #e11d48; }
        .pb-enrichment-badge-down { background: #eef2ff; color: #6366f1; }
        .pb-enrichment-badge-mixed { background: #f8fafc; color: #0f172a; }

        /* No analysis message */
        .pb-no-analysis {
          padding: 16px; text-align: center; color: #64748b;
          font-size: 13px; font-style: italic;
        }

        /* ── Cross-Comparison Module ── */
        .cc-stat-row {
          display: flex;
          justify-content: space-between;
          padding: 4px 0;
          font-size: 13px;
        }
        .cc-empty-state {
          text-align: center;
          padding: 80px 20px;
          color: #94a3b8;
        }
        .cc-empty-state .fa {
          font-size: 48px;
          margin-bottom: 16px;
        }

        /* ── Gene Concordance Section ── */
        .gc-section-divider {
          border-top: 2px solid #e2e8f0;
          margin: 28px 0 20px;
          padding-top: 20px;
        }
        .gc-card {
          background: #fff;
          border: 1px solid #e2e8f0;
          border-radius: 12px;
          padding: 16px;
        }
        .gc-stat-row {
          display: flex;
          justify-content: space-between;
          padding: 4px 0;
          font-size: 13px;
        }
        .gc-stat-label { color: #64748b; }
        .gc-stat-value { font-weight: 600; color: #0f172a; }
        .gc-concordant { color: #10b981; }
        .gc-discordant { color: #f59e0b; }

      ")),
      # Tab switching — horizontal top nav + hidden sidebar sync
      tags$script(HTML("
        function switchToTab(tabName) {
          // Click the hidden sidebar link to trigger Shiny's native tab mechanism
          // This fires Bootstrap tab events that Shiny uses to unsuspend outputs
          var sidebarLink = $('.sidebar-menu a[data-value=\"' + tabName + '\"]');
          if (sidebarLink.length) {
            sidebarLink.click();
          }
          // Update top nav active state
          $('.top-nav-item').removeClass('active');
          $('.top-nav-item[data-tab=\"' + tabName + '\"]').addClass('active');
          // Tell Shiny which tab is active (backup)
          Shiny.setInputValue('sidebar', tabName, {priority: 'event'});
          // Scroll to top
          window.scrollTo(0, 0);
        }

        // Switch visualization sub-tab within a tabBox
        function switchVizTab(tabBoxId, tabValue) {
          // Close any open dropdown
          $('.top-nav-dropdown-wrap').removeClass('open');
          // Small delay to let the page tab switch complete first
          setTimeout(function() {
            var tabLink = $('#' + tabBoxId + ' a[data-value=\"' + tabValue + '\"]');
            if (tabLink.length) {
              tabLink.tab('show');
            }
          }, 100);
        }

        // Close nav dropdowns when clicking elsewhere
        $(document).on('click', function(e) {
          if (!$(e.target).closest('.top-nav-dropdown-wrap').length) {
            $('.top-nav-dropdown-wrap').removeClass('open');
          }
        });
        // Make the header logo navigate to Home
        $(document).on('click', '.main-header .logo', function(e) {
          e.preventDefault();
          switchToTab('about');
        });
        // Initialize: activate the About tab on page load
        $(document).ready(function() {
          setTimeout(function() {
            switchToTab('about');
          }, 200);
        });
      ")),
      # ============================================================
      # Scroll Reveal (Intersection Observer)
      # ============================================================
      tags$script(HTML("
        (function() {
          'use strict';
          function initScrollReveal() {
            var revealEls = document.querySelectorAll('.reveal, .reveal-left, .reveal-right, .reveal-stagger');
            if (!revealEls.length) return;
            var observer = new IntersectionObserver(function(entries) {
              entries.forEach(function(entry) {
                if (entry.isIntersecting) {
                  entry.target.classList.add('revealed');
                }
              });
            }, { threshold: 0.12, rootMargin: '0px 0px -40px 0px' });
            revealEls.forEach(function(el) { observer.observe(el); });
          }
          // Run on page load and also after Shiny re-renders
          if (document.readyState === 'loading') {
            document.addEventListener('DOMContentLoaded', function() {
              setTimeout(initScrollReveal, 300);
            });
          } else {
            setTimeout(initScrollReveal, 300);
          }
          // Re-init when switching to Home tab (elements may need re-observation)
          $(document).on('click', '.top-nav-item[data-tab=\"about\"]', function() {
            setTimeout(initScrollReveal, 400);
          });
        })();
      ")),
      # ============================================================
      # Pathway Browser JavaScript
      # ============================================================
      tags$script(HTML("
        (function() {
          'use strict';

          var pbTree = [];       // Full tree data
          var pbEnrichment = {}; // Enrichment overlay map
          var pbSearchGene = null; // Currently searched gene (for highlighting)
          var pbDebounceTimer = null;
          var pbStoredGeneFcData = []; // Stored for group-switching in gene table
          var pbStoredGroups = [];
          var pbGeneTableSort = {col: 'absFC', dir: 'desc'}; // Default sort
          var pbGeneTableGroup = null; // Currently selected group for gene table
          var pbSelectedPathways = {}; // Scatter-selected pathway names
          var pbFilterToSelected = false; // Whether to filter tree to selected only
          var pbSpColors = {}; // Super-pathway color map (name -> hex)
          var pbGroupingData = null; // Stored grouping data for summary panel live updates

          // ------ Custom message handlers ------

          Shiny.addCustomMessageHandler('updateBrowserTree', function(data) {
            pbTree = data;
            pbEnrichment = {};
            renderTree();
            updateStats();
            // Hide enrichment controls on reload
            var ctrl = document.getElementById('pb_enrichment_controls');
            if (ctrl) ctrl.style.display = 'none';
            // Reset detail panel to empty state
            resetDetailToEmpty();
          });

          Shiny.addCustomMessageHandler('updateBrowserGeneList', function(data) {
            var genes = Array.isArray(data.genes) ? data.genes : (data.genes ? [data.genes] : []);
            var deUp = Array.isArray(data.deUp) ? data.deUp : (data.deUp ? [data.deUp] : []);
            var deDown = Array.isArray(data.deDown) ? data.deDown : (data.deDown ? [data.deDown] : []);
            var geneFcData = data.geneFcData || [];
            var groups = data.groups || [];
            var stageData = data.stageData || null;
            renderDetailPanel(data.pathway, data.id, data.path, genes,
              data.searchGene, deUp, deDown, data.enrichment, geneFcData, groups, stageData);
          });

          Shiny.addCustomMessageHandler('updateBrowserSearchResults', function(data) {
            renderSearchResults(data);
          });

          Shiny.addCustomMessageHandler('updateBrowserEnrichmentGroups', function(groups) {
            var sel = document.getElementById('pb_enrichment_group');
            if (!sel) return;
            if (typeof groups === 'string') groups = [groups];
            if (!Array.isArray(groups)) groups = [groups];
            sel.innerHTML = '';
            for (var i = 0; i < groups.length; i++) {
              var opt = document.createElement('option');
              opt.value = groups[i];
              opt.textContent = groups[i];
              sel.appendChild(opt);
            }
            // Auto-load enrichment for first group
            if (groups.length > 0) {
              Shiny.setInputValue('pb_enrichment_request', {group: groups[0]}, {priority: 'event'});
            }
          });

          Shiny.addCustomMessageHandler('updateBrowserEnrichment', function(data) {
            pbEnrichment = {};
            // data is an array of {name, direction, gene_ratio, level}
            for (var i = 0; i < data.length; i++) {
              pbEnrichment[data[i].name] = data[i];
            }
            renderTree();
            // Show enrichment controls
            var ctrl = document.getElementById('pb_enrichment_controls');
            if (ctrl) ctrl.style.display = 'flex';
          });

          // ------ Stats ------

          function updateStats() {
            var nP1 = pbTree.length, nC1 = 0, nCAll = 0, totalGenes = new Set();
            for (var i = 0; i < pbTree.length; i++) {
              var p1 = pbTree[i];
              nC1 += p1.children ? p1.children.length : 0;
              if (p1.children) {
                for (var j = 0; j < p1.children.length; j++) {
                  nCAll += p1.children[j].children ? p1.children[j].children.length : 0;
                }
              }
            }
            var el;
            el = document.getElementById('pb_stat_p1');
            if (el) el.innerHTML = '<b>' + nP1 + '</b> Super-pathways';
            el = document.getElementById('pb_stat_c1');
            if (el) el.innerHTML = '<b>' + nC1 + '</b> Sub-pathways';
            el = document.getElementById('pb_stat_call');
            if (el) el.innerHTML = '<b>' + nCAll + '</b> Pathways';
          }

          // ------ Tree rendering ------

          function enrichClass(name) {
            var e = pbEnrichment[name];
            if (!e) return '';
            if (e.direction === 'up') return ' pb-enriched-up';
            if (e.direction === 'down') return ' pb-enriched-down';
            if (e.direction === 'mixed') return ' pb-enriched-mixed';
            return '';
          }

          function enrichBadge(name) {
            var e = pbEnrichment[name];
            if (!e) return '';
            var cls = 'pb-enrichment-badge pb-enrichment-badge-' + e.direction;
            var label = e.direction === 'up' ? 'UP' : e.direction === 'down' ? 'DOWN' : 'MIXED';
            if (e.gene_ratio) label += ' ' + e.gene_ratio;
            return '<span class=\"' + cls + '\">' + label + '</span>';
          }

          function esc(s) {
            var d = document.createElement('div');
            d.textContent = s;
            return d.innerHTML;
          }

          function countSelectedInChildren(children) {
            var count = 0;
            if (!children) return 0;
            for (var i = 0; i < children.length; i++) {
              if (children[i].children) {
                for (var j = 0; j < children[i].children.length; j++) {
                  if (pbSelectedPathways[children[i].children[j].name]) count++;
                }
              }
            }
            return count;
          }

          function countSelectedInCAll(children) {
            var count = 0;
            if (!children) return 0;
            for (var i = 0; i < children.length; i++) {
              if (pbSelectedPathways[children[i].name]) count++;
            }
            return count;
          }

          function renderTree() {
            var container = document.getElementById('pb_tree_container');
            if (!container) return;

            if (!pbTree || pbTree.length === 0) {
              container.innerHTML = '<div style=\"padding:24px;text-align:center;color:#64748b;font-size:13px;\">Loading pathway hierarchy...</div>';
              return;
            }

            var hasSelection = Object.keys(pbSelectedPathways).length > 0;

            var html = '';
            for (var i = 0; i < pbTree.length; i++) {
              var p1 = pbTree[i];
              var p1SelCount = hasSelection ? countSelectedInChildren(p1.children) : 0;

              // Filter: skip P1 nodes with no selected descendants
              if (pbFilterToSelected && hasSelection && p1SelCount === 0) continue;

              html += '<div class=\"pb-p1' + enrichClass(p1.name) + '\" data-p1=\"' + i + '\">';
              var p1Color = pbSpColors[p1.name] || '';
              var p1Style = '';
              if (p1Color) {
                p1Style = 'border-left:4px solid ' + p1Color + ';background:linear-gradient(90deg,' + hexToRgba(p1Color, 0.06) + ',transparent 60%);';
              }
              html += '<div class=\"pb-p1-header\"' + (p1Style ? ' style=\"' + p1Style + '\"' : '') + '>';
              html += '<span class=\"pb-chevron\">&#9654;</span>';
              html += '<span>' + esc(p1.name) + '</span>';
              html += enrichBadge(p1.name);
              if (hasSelection && p1SelCount > 0) {
                html += '<span class=\"pb-selected-count\">' + p1SelCount + ' selected</span>';
              }
              html += '<span class=\"pb-badge\">' + (p1.nC1 || 0) + ' sub</span>';
              html += '<span class=\"pb-badge-genes\">' + (p1.genes || 0) + ' genes</span>';
              html += '</div>';
              html += '<div class=\"pb-c1-list\">';

              if (p1.children) {
                for (var j = 0; j < p1.children.length; j++) {
                  var c1 = p1.children[j];
                  var c1SelCount = hasSelection ? countSelectedInCAll(c1.children) : 0;

                  // Filter: skip C1 nodes with no selected descendants
                  if (pbFilterToSelected && hasSelection && c1SelCount === 0) continue;

                  html += '<div class=\"pb-c1' + enrichClass(c1.name) + '\" data-c1=\"' + j + '\">';
                  html += '<div class=\"pb-c1-header\">';
                  html += '<span class=\"pb-chevron\">&#9654;</span>';
                  html += '<span>' + esc(c1.name) + '</span>';
                  html += enrichBadge(c1.name);
                  if (hasSelection && c1SelCount > 0) {
                    html += '<span class=\"pb-selected-count\">' + c1SelCount + ' selected</span>';
                  }
                  var nCAll = c1.children ? c1.children.length : 0;
                  html += '<span class=\"pb-badge\">' + nCAll + ' pathways</span>';
                  html += '<span class=\"pb-badge-genes\">' + (c1.genes || 0) + ' genes</span>';
                  html += '</div>';
                  html += '<div class=\"pb-call-list\">';

                  if (c1.children) {
                    for (var k = 0; k < c1.children.length; k++) {
                      var ca = c1.children[k];
                      var isSelected = pbSelectedPathways[ca.name];

                      // Filter: skip non-selected CAll pathways
                      if (pbFilterToSelected && hasSelection && !isSelected) continue;

                      var callCls = 'pb-call' + enrichClass(ca.name);
                      var callStyle = '';
                      if (isSelected) {
                        callCls += ' scatter-selected';
                        if (p1Color) {
                          callStyle = '--sp-color:' + p1Color + ';--sp-bg:' + hexToRgba(p1Color, 0.08) + ';';
                        }
                      }
                      html += '<div class=\"' + callCls + '\"' + (callStyle ? ' style=\"' + callStyle + '\"' : '') + ' data-call=\"' + k + '\" data-name=\"' + esc(ca.name) + '\" data-id=\"' + esc(ca.id) + '\">';
                      html += '<span>' + esc(ca.name) + '</span>';
                      html += enrichBadge(ca.name);
                      html += '<span class=\"pb-badge-genes\">' + (ca.genes || 0) + ' genes</span>';
                      html += '</div>';
                    }
                  }

                  html += '</div></div>';
                }
              }

              html += '</div></div>';
            }

            container.innerHTML = html;
          }

          // ------ Delegated click handler ------

          $(document).on('click', '#pb_tree_container .pb-p1-header', function(e) {
            $(this).parent('.pb-p1').toggleClass('expanded');
          });

          $(document).on('click', '#pb_tree_container .pb-c1-header', function(e) {
            $(this).parent('.pb-c1').toggleClass('expanded');
          });

          $(document).on('click', '#pb_tree_container .pb-call', function(e) {
            // Remove previous selection
            $('#pb_tree_container .pb-call.selected').removeClass('selected');
            $(this).addClass('selected');
            var name = $(this).data('name');
            var id = $(this).data('id');
            // Find hierarchy path
            var c1Name = $(this).closest('.pb-c1').find('.pb-c1-header span:nth-child(2)').text();
            var p1Name = $(this).closest('.pb-p1').find('.pb-p1-header span:nth-child(2)').text();
            var selGroup = document.getElementById('pb_enrichment_group');
            Shiny.setInputValue('pb_pathway_click', {
              name: name, id: id, c1: c1Name, p1: p1Name,
              enrichGroup: selGroup ? selGroup.value : null
            }, {priority: 'event'});
          });

          // ------ Detail panel ------

          function resetDetailToEmpty() {
            var empty = document.getElementById('pb_detail_empty');
            var content = document.getElementById('pb_detail_content');
            if (empty) empty.style.display = 'flex';
            if (content) content.style.display = 'none';
            var saveBtn = document.getElementById('pb_detail_save_png');
            if (saveBtn) saveBtn.style.display = 'none';
          }

          function renderDetailPanel(name, id, path, genes, searchGene, deUp, deDown, enrichment, geneFcData, groups, stageData) {
            var panel = document.getElementById('pb_detail_panel');
            if (!panel) return;
            // Hide empty state, show content
            var empty = document.getElementById('pb_detail_empty');
            var content = document.getElementById('pb_detail_content');
            if (empty) empty.style.display = 'none';
            if (content) content.style.display = 'flex';
            var saveBtn = document.getElementById('pb_detail_save_png');
            if (saveBtn) saveBtn.style.display = 'inline-block';

            // Store for group switching
            geneFcData = geneFcData || [];
            groups = groups || [];
            pbStoredGeneFcData = geneFcData;
            pbStoredGroups = groups;
            if (groups.length > 0 && !pbGeneTableGroup) pbGeneTableGroup = groups[0];

            document.getElementById('pb_detail_title').textContent = name;
            document.getElementById('pb_detail_id').textContent = id || '';
            // Colored breadcrumb: first segment (P1) gets super-pathway color
            if (path) {
              var segs = path.split(' > ');
              var pathHtml = '';
              for (var si = 0; si < segs.length; si++) {
                if (si > 0) pathHtml += '<span class=\"pb-path-sep\">&#8250;</span>';
                if (si === 0) {
                  var pColor = pbSpColors[segs[si]] || '#0f172a';
                  pathHtml += '<span class=\"pb-path-p1\" style=\"color:' + pColor + ';\">' + esc(segs[si]) + '</span>';
                } else {
                  pathHtml += esc(segs[si]);
                }
              }
              document.getElementById('pb_detail_path').innerHTML = pathHtml;
            } else {
              document.getElementById('pb_detail_path').innerHTML = '';
            }

            // Gene count + DE summary
            var countHtml = '<b>' + genes.length + '</b> genes in this pathway';
            if (deUp.length > 0 || deDown.length > 0) {
              countHtml += '&nbsp;&nbsp;';
              if (deUp.length > 0) countHtml += '<span class=\"pb-de-legend pb-de-legend-up\">' + deUp.length + ' UP</span>';
              if (deDown.length > 0) countHtml += '<span class=\"pb-de-legend pb-de-legend-down\">' + deDown.length + ' DOWN</span>';
            }
            document.getElementById('pb_detail_gene_count').innerHTML = countHtml;

            // Enrichment info line (separate element)
            var enrichInfoEl = document.getElementById('pb_detail_enrichment_info');
            var searchNote = document.getElementById('pb_detail_search_note');
            var enrichOverlayActive = Object.keys(pbEnrichment).length > 0;

            if (enrichment && enrichment.groups) {
              var grUpVal = (enrichment.gr_up !== null && enrichment.gr_up !== undefined) ? enrichment.gr_up : '&mdash;';
              var grDownVal = (enrichment.gr_down !== null && enrichment.gr_down !== undefined) ? enrichment.gr_down : '&mdash;';
              var grps = Array.isArray(enrichment.groups) ? enrichment.groups : [enrichment.groups];
              enrichInfoEl.innerHTML = '<span class=\"enrich-label\">GR-UP:</span> ' + grUpVal +
                ' &nbsp;&middot;&nbsp; <span class=\"enrich-label\">GR-DOWN:</span> ' + grDownVal +
                ' &nbsp;&middot;&nbsp; <span class=\"enrich-label\">Group:</span> ' + esc(grps.join(', '));
              enrichInfoEl.style.display = 'block';
            } else if (enrichOverlayActive) {
              enrichInfoEl.innerHTML = '<span class=\"enrich-na\">Not enriched in selected group</span>';
              enrichInfoEl.style.display = 'block';
            } else {
              enrichInfoEl.style.display = 'none';
            }

            // Search highlight note
            if (searchGene) {
              searchNote.textContent = '(highlighting: ' + searchGene + ')';
              searchNote.style.display = 'inline';
            } else {
              searchNote.style.display = 'none';
            }

            // 3-stage filtering indicator
            var stageEl = document.getElementById('pb_detail_stage_indicator');
            if (stageEl && stageData) {
              var sh = '';
              // Stage 1: QC Cutoff
              var s1Icon = stageData.s1_pass ? 'pass' : 'fail';
              var s1Check = stageData.s1_pass ? '&#10003;' : '&#10007;';
              sh += '<div class=\"pb-stage\">';
              sh += '<div class=\"pb-stage-icon ' + s1Icon + '\">' + s1Check + '</div>';
              sh += '<div class=\"pb-stage-label\">QC Cutoff</div>';
              sh += '<div class=\"pb-stage-vals\">';
              var nGenesClass = (stageData.s1_n_genes >= 10) ? 'pass-val' : 'fail-val';
              var nDeClass = (stageData.s1_n_de >= 2) ? 'pass-val' : 'fail-val';
              sh += '<span class=\"' + nGenesClass + '\">' + stageData.s1_n_genes + '</span> genes';
              sh += '<br><span class=\"' + nDeClass + '\">' + stageData.s1_n_de + '</span> DE';
              sh += '</div></div>';
              // Stage 2: Enrichment Cutoff
              var s2Icon = stageData.s2_pass ? 'pass' : (stageData.s1_pass ? 'fail' : 'na');
              var s2Check = stageData.s2_pass ? '&#10003;' : (stageData.s1_pass ? '&#10007;' : '&mdash;');
              sh += '<div class=\"pb-stage\">';
              sh += '<div class=\"pb-stage-icon ' + s2Icon + '\">' + s2Check + '</div>';
              sh += '<div class=\"pb-stage-label\">Enrichment<br>Cutoff</div>';
              sh += '<div class=\"pb-stage-vals\">';
              if (stageData.s1_pass && stageData.s2_agr !== null) {
                var agrClass = (stageData.s2_agr >= stageData.s2_agr_floor) ? 'pass-val' : 'fail-val';
                var afcClass = (stageData.s2_afc >= stageData.s2_afc_floor) ? 'pass-val' : 'fail-val';
                sh += 'AGR <span class=\"' + agrClass + '\">' + stageData.s2_agr + '</span>';
                sh += ' \\u2265 ' + stageData.s2_agr_floor;
                sh += '<br>AFC <span class=\"' + afcClass + '\">' + stageData.s2_afc + '</span>';
                sh += ' \\u2265 ' + stageData.s2_afc_floor;
              } else {
                sh += '<span style=\"color:#94a3b8;\">N/A</span>';
              }
              sh += '</div></div>';
              // Stage 3: Prioritization
              var s3Icon = stageData.s3_pass ? 'pass' : (stageData.s2_pass ? 'fail' : 'na');
              var s3Check = stageData.s3_pass ? '&#10003;' : (stageData.s2_pass ? '&#10007;' : '&mdash;');
              sh += '<div class=\"pb-stage\">';
              sh += '<div class=\"pb-stage-icon ' + s3Icon + '\">' + s3Check + '</div>';
              sh += '<div class=\"pb-stage-label\">' + stageData.s3_pctl + 'th %ile</div>';
              sh += '<div class=\"pb-stage-vals\">';
              if (stageData.s2_pass && stageData.s3_agr_cutoff !== null) {
                var a3Class = stageData.s3_pass ? 'pass-val' : 'fail-val';
                sh += 'AGR <span class=\"' + a3Class + '\">' + stageData.s2_agr + '</span>';
                sh += ' \\u2265 ' + stageData.s3_agr_cutoff;
                sh += '<br>AFC <span class=\"' + a3Class + '\">' + stageData.s2_afc + '</span>';
                sh += ' \\u2265 ' + stageData.s3_afc_cutoff;
              } else {
                sh += '<span style=\"color:#94a3b8;\">N/A</span>';
              }
              sh += '</div></div>';
              stageEl.innerHTML = sh;
              stageEl.style.display = 'flex';
            } else if (stageEl) {
              stageEl.style.display = 'none';
            }

            // Build FC lookup map: geneUpper -> {log2FC, padj, direction, group}
            var fcMap = {};
            for (var f = 0; f < geneFcData.length; f++) {
              var fc = geneFcData[f];
              var key = fc.gene.toUpperCase();
              if (!fcMap[key]) fcMap[key] = [];
              fcMap[key].push(fc);
            }

            // Build lookup sets for DE genes
            var upSet = {};
            var downSet = {};
            for (var u = 0; u < deUp.length; u++) upSet[deUp[u].toUpperCase()] = true;
            for (var d = 0; d < deDown.length; d++) downSet[deDown[d].toUpperCase()] = true;

            var geneHtml = '';
            var sg = searchGene ? searchGene.toUpperCase() : null;
            for (var i = 0; i < genes.length; i++) {
              var gUpper = genes[i].toUpperCase();
              var cls = 'pb-gene-chip';
              var isUp = upSet[gUpper];
              var isDown = downSet[gUpper];
              var tooltip = '';
              var fcLabel = '';

              if (isUp) cls += ' de-up';
              else if (isDown) cls += ' de-down';

              // Add FC intensity + label if available
              if ((isUp || isDown) && fcMap[gUpper]) {
                var best = fcMap[gUpper][0]; // first match
                var absFC = Math.abs(best.log2FC);
                var intensity = Math.min(4, Math.max(1, Math.ceil(absFC / 0.75)));
                cls += ' de-intensity-' + intensity;
                fcLabel = '<span class=\"pb-gene-fc\">' + (best.log2FC > 0 ? '+' : '') + best.log2FC.toFixed(2) + '</span>';
                tooltip = 'log2FC: ' + best.log2FC.toFixed(3);
                if (best.padj !== null && best.padj !== undefined) {
                  tooltip += ' | padj: ' + best.padj.toExponential(1);
                }
                if (best.group) tooltip += ' | ' + best.group;
              }

              if (sg && gUpper.indexOf(sg) !== -1) cls += ' highlighted';
              geneHtml += '<span class=\"' + cls + '\"' + (tooltip ? ' title=\"' + tooltip + '\"' : '') + '>' + esc(genes[i]) + fcLabel + '</span>';
            }
            document.getElementById('pb_detail_genes').innerHTML = geneHtml;

            // Mini log2FC bar chart
            renderFcChart(geneFcData, groups);

            // Build gene FC table
            var tableWrap = document.getElementById('pb_detail_gene_table');
            if (!tableWrap) return;

            if (geneFcData.length === 0) {
              tableWrap.style.display = 'none';
              return;
            }

            tableWrap.style.display = 'block';
            renderGeneTable(tableWrap, geneFcData, groups);
          }

          function renderFcChart(fcData, groups) {
            var chartEl = document.getElementById('pb_detail_fc_chart');
            if (!chartEl) return;
            // Normalize groups to array (Shiny sends single string for 1-element vectors)
            if (typeof groups === 'string') groups = [groups];
            if (!Array.isArray(groups)) groups = [];
            // Filter to current group's FC data
            var chartData = fcData;
            if (pbGeneTableGroup && groups.length > 1) {
              chartData = fcData.filter(function(d) { return d.group === pbGeneTableGroup; });
            } else if (groups.length > 0) {
              chartData = fcData.filter(function(d) { return d.group === groups[0]; });
            }
            if (chartData.length === 0) { chartEl.style.display = 'none'; return; }
            // Sort by log2FC descending (UP first, then DOWN)
            chartData.sort(function(a, b) { return b.log2FC - a.log2FC; });
            var maxFC = 0;
            for (var ci = 0; ci < chartData.length; ci++) {
              var absVal = Math.abs(chartData[ci].log2FC);
              if (absVal > maxFC) maxFC = absVal;
            }
            if (maxFC === 0) maxFC = 1;
            var ch = '<div class=\"pb-fc-chart-title\">log2FC <span>(' + chartData.length + ' DE genes)</span></div>';
            for (var ci = 0; ci < chartData.length; ci++) {
              var d = chartData[ci];
              var pct = Math.abs(d.log2FC) / maxFC * 50;
              var barStyle = '';
              if (d.log2FC > 0) {
                barStyle = 'width:' + pct + '%;left:50%;border-radius:0 2px 2px 0;';
              } else {
                barStyle = 'width:' + pct + '%;right:50%;border-radius:2px 0 0 2px;';
              }
              var barClass = d.log2FC > 0 ? 'up' : 'down';
              ch += '<div class=\"pb-fc-row\">';
              ch += '<div class=\"pb-fc-gene\" title=\"' + esc(d.gene) + '\">' + esc(d.gene) + '</div>';
              ch += '<div class=\"pb-fc-bar-bg\"><div class=\"pb-fc-center\"></div>';
              ch += '<div class=\"pb-fc-bar ' + barClass + '\" style=\"' + barStyle + '\"></div></div>';
              ch += '<div class=\"pb-fc-val\">' + (d.log2FC > 0 ? '+' : '') + d.log2FC.toFixed(2) + '</div>';
              ch += '</div>';
            }
            chartEl.innerHTML = ch;
            chartEl.style.display = 'block';
          }

          function renderGeneTable(container, fcData, groups) {
            // Normalize groups to array
            if (typeof groups === 'string') groups = [groups];
            if (!Array.isArray(groups)) groups = [];
            // Filter by selected group
            var filtered = fcData;
            if (pbGeneTableGroup && groups.length > 1) {
              filtered = fcData.filter(function(d) { return d.group === pbGeneTableGroup; });
            }

            // Hide table if no DE genes after filtering
            if (filtered.length === 0) {
              container.style.display = 'none';
              return;
            }
            container.style.display = 'block';

            // Sort
            var sortCol = pbGeneTableSort.col;
            var sortDir = pbGeneTableSort.dir;
            filtered.sort(function(a, b) {
              var va, vb;
              if (sortCol === 'gene') { va = a.gene.toUpperCase(); vb = b.gene.toUpperCase(); }
              else if (sortCol === 'log2FC') { va = a.log2FC; vb = b.log2FC; }
              else if (sortCol === 'padj') { va = a.padj || 1; vb = b.padj || 1; }
              else if (sortCol === 'absFC') { va = Math.abs(a.log2FC); vb = Math.abs(b.log2FC); }
              else if (sortCol === 'direction') { va = a.direction; vb = b.direction; }
              else { va = Math.abs(a.log2FC); vb = Math.abs(b.log2FC); }
              if (va < vb) return sortDir === 'asc' ? -1 : 1;
              if (va > vb) return sortDir === 'asc' ? 1 : -1;
              return 0;
            });

            var html = '<div class=\"pb-gene-table-header\">';
            html += '<label>DE Genes</label>';
            if (groups.length > 1) {
              html += '<select class=\"pb-gene-table-group-select\" id=\"pb_gene_table_group\">';
              for (var g = 0; g < groups.length; g++) {
                var sel = (groups[g] === pbGeneTableGroup) ? ' selected' : '';
                html += '<option value=\"' + esc(groups[g]) + '\"' + sel + '>' + esc(groups[g]) + '</option>';
              }
              html += '</select>';
            }
            html += '<span style=\"margin-left:auto;font-size:11px;color:#64748b;\">' + filtered.length + ' genes</span>';
            html += '</div>';

            function sortArrow(col) {
              if (sortCol === col) return '<span class=\"sort-arrow\">' + (sortDir === 'asc' ? '&#9650;' : '&#9660;') + '</span>';
              return '<span class=\"sort-arrow\" style=\"opacity:0.3;\">&#9650;</span>';
            }

            html += '<div class=\"pb-gene-table-scroll\"><table class=\"pb-gene-table\">';
            html += '<thead><tr>';
            html += '<th data-sort=\"gene\">Gene' + sortArrow('gene') + '</th>';
            html += '<th data-sort=\"log2FC\">log2FC' + sortArrow('log2FC') + '</th>';
            html += '<th data-sort=\"padj\">padj' + sortArrow('padj') + '</th>';
            html += '<th data-sort=\"direction\">Direction' + sortArrow('direction') + '</th>';
            html += '</tr></thead><tbody>';

            for (var i = 0; i < filtered.length; i++) {
              var d = filtered[i];
              var fcCls = d.log2FC > 0 ? 'fc-up' : 'fc-down';
              var dirCls = d.direction === 'UP' ? 'dir-up' : 'dir-down';
              html += '<tr>';
              html += '<td>' + esc(d.gene) + '</td>';
              html += '<td class=\"' + fcCls + '\">' + (d.log2FC > 0 ? '+' : '') + d.log2FC.toFixed(3) + '</td>';
              html += '<td class=\"padj-val\">' + (d.padj !== null && d.padj !== undefined ? d.padj.toExponential(1) : 'N/A') + '</td>';
              html += '<td><span class=\"dir-badge ' + dirCls + '\">' + d.direction + '</span></td>';
              html += '</tr>';
            }

            html += '</tbody></table></div>';
            container.innerHTML = html;
          }

          // Gene table sort click handler
          $(document).on('click', '.pb-gene-table th[data-sort]', function() {
            var col = $(this).data('sort');
            if (pbGeneTableSort.col === col) {
              pbGeneTableSort.dir = pbGeneTableSort.dir === 'asc' ? 'desc' : 'asc';
            } else {
              pbGeneTableSort.col = col;
              pbGeneTableSort.dir = (col === 'gene' || col === 'direction') ? 'asc' : 'desc';
            }
            var wrap = document.getElementById('pb_detail_gene_table');
            if (wrap && pbStoredGeneFcData.length > 0) {
              renderGeneTable(wrap, pbStoredGeneFcData, pbStoredGroups);
            }
          });

          // Gene table group switcher
          $(document).on('change', '#pb_gene_table_group', function() {
            pbGeneTableGroup = this.value;
            var wrap = document.getElementById('pb_detail_gene_table');
            if (wrap && pbStoredGeneFcData.length > 0) {
              renderGeneTable(wrap, pbStoredGeneFcData, pbStoredGroups);
            }
            // Also refresh bar chart
            if (pbStoredGeneFcData.length > 0) {
              renderFcChart(pbStoredGeneFcData, pbStoredGroups);
            }
          });

          $(document).on('click', '#pb_detail_close', function() {
            resetDetailToEmpty();
            $('#pb_tree_container .pb-call.selected').removeClass('selected');
          });

          // ------ Gene search ------

          $(document).on('input', '#pb_gene_search', function() {
            var query = this.value.trim();
            var clearBtn = document.getElementById('pb_search_clear');
            clearBtn.style.display = query.length > 0 ? 'block' : 'none';

            if (pbDebounceTimer) clearTimeout(pbDebounceTimer);
            if (query.length < 2) {
              document.getElementById('pb_search_results').style.display = 'none';
              return;
            }
            pbDebounceTimer = setTimeout(function() {
              Shiny.setInputValue('pb_gene_search_query', query, {priority: 'event'});
            }, 300);
          });

          $(document).on('click', '#pb_search_clear', function() {
            document.getElementById('pb_gene_search').value = '';
            document.getElementById('pb_search_clear').style.display = 'none';
            document.getElementById('pb_search_results').style.display = 'none';
            pbSearchGene = null;
          });

          // Close search dropdown when clicking outside
          $(document).on('click', function(e) {
            if (!$(e.target).closest('.pb-search-bar').length) {
              document.getElementById('pb_search_results').style.display = 'none';
            }
          });

          function renderSearchResults(results) {
            var container = document.getElementById('pb_search_results');
            if (!results || results.length === 0) {
              container.innerHTML = '<div class=\"pb-search-hit\" style=\"color:#64748b;cursor:default;\">No results found</div>';
              container.style.display = 'block';
              return;
            }
            var html = '';
            for (var i = 0; i < results.length; i++) {
              var r = results[i];
              var typeCls = r.type === 'gene' ? 'pb-search-hit-type-gene' : 'pb-search-hit-type-pathway';
              html += '<div class=\"pb-search-hit\" data-p1=\"' + esc(r.p1 || '') + '\" data-c1=\"' + esc(r.c1 || '') + '\" data-call=\"' + esc(r.pathway || '') + '\" data-type=\"' + (r.type || '') + '\" data-gene=\"' + esc(r.gene || '') + '\">';
              html += '<span class=\"pb-search-hit-type ' + typeCls + '\">' + (r.type === 'gene' ? 'GENE' : 'PATHWAY') + '</span>';
              html += '<span class=\"pb-search-hit-name\">' + esc(r.pathway || '') + '</span>';
              html += '<div class=\"pb-search-hit-path\">' + esc(r.p1 || '') + ' &rarr; ' + esc(r.c1 || '') + '</div>';
              html += '</div>';
            }
            container.innerHTML = html;
            container.style.display = 'block';
          }

          // Click search result → expand to pathway
          $(document).on('click', '.pb-search-hit[data-call]', function() {
            var p1Name = $(this).data('p1');
            var c1Name = $(this).data('c1');
            var callName = $(this).data('call');
            var gene = $(this).data('gene') || null;
            var type = $(this).data('type');

            if (!callName) return;
            document.getElementById('pb_search_results').style.display = 'none';
            pbSearchGene = (type === 'gene') ? gene : null;
            expandToPathway(p1Name, c1Name, callName, pbSearchGene);
          });

          function expandToPathway(p1Name, c1Name, callName, searchGene) {
            var container = document.getElementById('pb_tree_container');
            if (!container) return;

            // Find and expand P1
            var p1Els = container.querySelectorAll('.pb-p1');
            for (var i = 0; i < p1Els.length; i++) {
              var p1Label = p1Els[i].querySelector('.pb-p1-header span:nth-child(2)');
              if (p1Label && p1Label.textContent === p1Name) {
                p1Els[i].classList.add('expanded');

                // Find and expand C1
                var c1Els = p1Els[i].querySelectorAll('.pb-c1');
                for (var j = 0; j < c1Els.length; j++) {
                  var c1Label = c1Els[j].querySelector('.pb-c1-header span:nth-child(2)');
                  if (c1Label && c1Label.textContent === c1Name) {
                    c1Els[j].classList.add('expanded');

                    // Find and select CAll
                    var callEls = c1Els[j].querySelectorAll('.pb-call');
                    for (var k = 0; k < callEls.length; k++) {
                      if (callEls[k].getAttribute('data-name') === callName) {
                        // Remove prev selection
                        $('#pb_tree_container .pb-call.selected').removeClass('selected');
                        callEls[k].classList.add('selected');

                        // Scroll into view
                        setTimeout(function() {
                          callEls[k].scrollIntoView({behavior: 'smooth', block: 'center'});
                        }, 100);

                        // Trigger click to load genes
                        var selGroup2 = document.getElementById('pb_enrichment_group');
                        Shiny.setInputValue('pb_pathway_click', {
                          name: callName,
                          id: callEls[k].getAttribute('data-id'),
                          c1: c1Name,
                          p1: p1Name,
                          searchGene: searchGene || null,
                          enrichGroup: selGroup2 ? selGroup2.value : null
                        }, {priority: 'event'});

                        return;
                      }
                    }
                  }
                }
              }
            }
          }

          // ------ Collapse All / Expand All toggle ------
          $(document).on('click', '#pb_tree_toggle_all', function() {
            var container = document.getElementById('pb_tree_container');
            if (!container) return;
            var expandedNodes = container.querySelectorAll('.pb-p1.expanded, .pb-c1.expanded');
            var shouldExpand = expandedNodes.length === 0;
            if (shouldExpand) {
              container.querySelectorAll('.pb-p1').forEach(function(el) { el.classList.add('expanded'); });
              container.querySelectorAll('.pb-c1').forEach(function(el) { el.classList.add('expanded'); });
              document.getElementById('pb_tree_toggle_label').textContent = 'Collapse All';
              $('#pb_tree_toggle_all .fa').removeClass('fa-expand-alt').addClass('fa-compress-alt');
            } else {
              container.querySelectorAll('.pb-p1.expanded').forEach(function(el) { el.classList.remove('expanded'); });
              container.querySelectorAll('.pb-c1.expanded').forEach(function(el) { el.classList.remove('expanded'); });
              document.getElementById('pb_tree_toggle_label').textContent = 'Expand All';
              $('#pb_tree_toggle_all .fa').removeClass('fa-compress-alt').addClass('fa-expand-alt');
            }
          });

          // ------ Save detail panel as PNG ------
          $(document).on('click', '#pb_detail_save_png', function() {
            var content = document.getElementById('pb_detail_content');
            if (!content || content.style.display === 'none') return;
            var btn = this;
            btn.disabled = true;
            btn.style.opacity = '0.5';
            var titleEl = document.getElementById('pb_detail_title');
            var pathwayName = titleEl ? titleEl.textContent.trim() : 'pathway';
            var safeName = pathwayName.replace(/[^a-zA-Z0-9_-]/g, '_').substring(0, 60);

            // Temporarily expand all scrollable sections so html2canvas captures full content
            var panel = content.closest('.pb-detail');
            var geneList = content.querySelector('.pb-gene-list');
            var fcChart = content.querySelector('.pb-fc-chart');
            var geneTable = content.querySelector('.pb-gene-table-wrap');
            var origPanel = '', origGl = '', origFc = '', origGt = '';
            if (panel) { origPanel = panel.style.cssText; panel.style.maxHeight = 'none'; panel.style.overflow = 'visible'; }
            if (geneList) { origGl = geneList.style.cssText; geneList.style.maxHeight = 'none'; geneList.style.overflow = 'visible'; }
            if (fcChart) { origFc = fcChart.style.cssText; fcChart.style.maxHeight = 'none'; fcChart.style.overflow = 'visible'; }
            if (geneTable) { origGt = geneTable.style.cssText; geneTable.style.maxHeight = 'none'; geneTable.style.overflow = 'visible'; }

            html2canvas(content, {
              backgroundColor: '#ffffff',
              scale: 2,
              useCORS: true,
              logging: false,
              scrollY: -window.scrollY
            }).then(function(canvas) {
              var link = document.createElement('a');
              link.download = safeName + '_detail.png';
              link.href = canvas.toDataURL('image/png');
              link.click();
              // Restore original styles
              if (panel) panel.style.cssText = origPanel;
              if (geneList) geneList.style.cssText = origGl;
              if (fcChart) fcChart.style.cssText = origFc;
              if (geneTable) geneTable.style.cssText = origGt;
              btn.disabled = false;
              btn.style.opacity = '1';
            }).catch(function(err) {
              console.error('html2canvas error:', err);
              if (panel) panel.style.cssText = origPanel;
              if (geneList) geneList.style.cssText = origGl;
              if (fcChart) fcChart.style.cssText = origFc;
              if (geneTable) geneTable.style.cssText = origGt;
              btn.disabled = false;
              btn.style.opacity = '1';
            });
          });

          // ------ Scatter click → navigate to pathway detail ------
          Shiny.addCustomMessageHandler('scatterClickNavigate', function(data) {
            setTimeout(function() {
              expandToPathway(data.p1, data.c1, data.pathway, null);
            }, 200);
          });

          // ------ Color helpers ------

          function hexToRgba(hex, alpha) {
            hex = hex.replace('#', '');
            if (hex.length === 3) hex = hex[0]+hex[0]+hex[1]+hex[1]+hex[2]+hex[2];
            var r = parseInt(hex.substring(0,2), 16);
            var g = parseInt(hex.substring(2,4), 16);
            var b = parseInt(hex.substring(4,6), 16);
            return 'rgba(' + r + ',' + g + ',' + b + ',' + alpha + ')';
          }

          // ------ Color panel message handlers ------

          Shiny.addCustomMessageHandler('initPaletteSwatches', function(data) {
            // data = {prefix: 'afc', palettes: [{name:'Set2', colors:[...]}, ...], active: 'Set2'}
            var prefix = data.prefix || 'afc';
            var palettes = data.palettes || [];
            for (var i = 0; i < palettes.length; i++) {
              var pal = palettes[i];
              var el = document.getElementById(prefix + '_swatch_' + pal.name);
              if (!el) continue;
              var dotsEl = el.querySelector('.afc-swatch-dots');
              if (!dotsEl) continue;
              var dotsHtml = '';
              var nDots = Math.min(pal.colors.length, 8);
              for (var d = 0; d < nDots; d++) {
                dotsHtml += '<span class=\"afc-swatch-dot\" style=\"background:' + pal.colors[d] + ';\"></span>';
              }
              dotsEl.innerHTML = dotsHtml;
            }
            colorPanelActiveSwatch(prefix, data.active);
          });

          Shiny.addCustomMessageHandler('afcActivePalette', function(data) {
            colorPanelActiveSwatch(data.prefix || 'afc', data.name);
          });

          // Generic color panel functions for any prefix (afc, l1, l2)
          window.colorPanelSwitch = function(prefix, mode) {
            ['palette','highlight','custom'].forEach(function(m) {
              var btn = document.getElementById(prefix + '_mode_' + m);
              var sec = document.getElementById(prefix + '_' + m + '_section');
              if (btn) btn.classList.toggle('afc-mode-active', m === mode);
              if (sec) sec.style.display = m === mode ? 'block' : 'none';
            });
            Shiny.setInputValue(prefix + '_color_mode_js', mode, {priority: 'event'});
          };

          window.colorPanelActiveSwatch = function(prefix, name) {
            var panel = document.getElementById(prefix + '_color_panel');
            if (!panel) panel = document;
            var swatches = panel.querySelectorAll('.afc-palette-swatch');
            for (var s = 0; s < swatches.length; s++) {
              swatches[s].classList.toggle('active', swatches[s].id === prefix + '_swatch_' + name);
            }
          };

          window.colorPanelToggle = function(prefix) {
            var panel = document.getElementById(prefix + '_color_panel');
            if (panel) panel.style.display = panel.style.display === 'none' ? 'block' : 'none';
          };

          Shiny.addCustomMessageHandler('afcColorModeSwitch', function(data) {
            colorPanelSwitch(data.prefix || 'afc', data.mode);
          });

          Shiny.addCustomMessageHandler('afcUpdatePreview', function(data) {
            // data = {colors: {name: hex, ...}}
            var grid = document.getElementById('afc_preview_grid');
            if (!grid) return;
            var html = '';
            var colors = data.colors || {};
            var names = Object.keys(colors);
            for (var i = 0; i < names.length; i++) {
              html += '<span class=\"afc-preview-item\">';
              html += '<span class=\"afc-preview-dot\" style=\"background:' + colors[names[i]] + ';\"></span>';
              html += esc(names[i]);
              html += '</span>';
            }
            grid.innerHTML = html;
          });

          Shiny.addCustomMessageHandler('updateBrowserColors', function(data) {
            // data = {colors: {name: hex, ...}}
            pbSpColors = data.colors || {};
            renderTree();
            // Update summary panel dots if visible
            if (pbGroupingData) {
              var dots = document.querySelectorAll('.pb-sel-group-dot');
              var headers = document.querySelectorAll('.pb-sel-group-header');
              for (var i = 0; i < headers.length; i++) {
                var nameEl = headers[i].querySelector('.pb-sel-group-name');
                if (nameEl && pbSpColors[nameEl.textContent]) {
                  var dot = headers[i].querySelector('.pb-sel-group-dot');
                  if (dot) dot.style.background = pbSpColors[nameEl.textContent];
                }
              }
            }
          });


          // ------ Scatter selection → Explorer ------

          Shiny.addCustomMessageHandler('updateExplorerSelectedPathways', function(data) {
            pbSelectedPathways = {};
            var pathways = Array.isArray(data.pathways) ? data.pathways : [];
            for (var i = 0; i < pathways.length; i++) {
              pbSelectedPathways[pathways[i]] = true;
            }
            var count = pathways.length;

            // Store grouping data for live color updates
            pbGroupingData = (data.grouping && data.grouping.length > 0) ? data.grouping : null;

            // Update filter bar
            var bar = document.getElementById('pb_selected_filter_bar');
            var badge = document.getElementById('pb_selected_filter_badge');
            if (bar) bar.style.display = count > 0 ? 'flex' : 'none';
            if (badge) badge.textContent = count;

            // Build summary panel grouped by super-pathway
            var sumPanel = document.getElementById('pb_sel_summary');
            if (sumPanel) {
              if (count > 0 && data.grouping && data.grouping.length > 0) {
                var h = '<div class=\"pb-sel-summary-header\">';
                h += '<span class=\"pb-sel-summary-title\">&#9733; ' + count + ' Selected Pathways</span>';
                h += '<button class=\"pb-sel-summary-toggle\" onclick=\"var b=this.parentElement.nextElementSibling;b.style.display=b.style.display===\\x27none\\x27?\\x27block\\x27:\\x27none\\x27;this.textContent=b.style.display===\\x27none\\x27?\\x27Show\\x27:\\x27Hide\\x27;\">Hide</button>';
                h += '</div>';
                h += '<div class=\"pb-sel-summary-body\">';
                var groups = Array.isArray(data.grouping) ? data.grouping : [data.grouping];
                for (var g = 0; g < groups.length; g++) {
                  var grp = groups[g];
                  h += '<div class=\"pb-sel-group\">';
                  h += '<div class=\"pb-sel-group-header\">';
                  h += '<span class=\"pb-sel-group-dot\" style=\"background:' + (grp.color || '#94a3b8') + ';\"></span>';
                  h += '<span class=\"pb-sel-group-name\">' + esc(grp.name) + '</span>';
                  h += '<span class=\"pb-sel-group-count\">(' + grp.pathways.length + ')</span>';
                  h += '</div>';
                  h += '<div class=\"pb-sel-group-items\">';
                  var pw = Array.isArray(grp.pathways) ? grp.pathways : [grp.pathways];
                  for (var p = 0; p < pw.length; p++) {
                    h += '<span class=\"pb-sel-chip\" data-pw=\"' + esc(pw[p]) + '\" title=\"' + esc(pw[p]) + '\">' + esc(pw[p]) + '</span>';
                  }
                  h += '</div></div>';
                }
                h += '</div>';
                sumPanel.innerHTML = h;
                // Keep hidden by default — user can toggle via Show/Hide button
                sumPanel.style.display = 'none';
              } else {
                sumPanel.style.display = 'none';
                sumPanel.innerHTML = '';
              }
            }

            // Reset filter toggle
            var toggle = document.getElementById('pb_selected_filter_toggle');
            if (toggle) toggle.checked = false;
            pbFilterToSelected = false;

            // Re-render tree with selection markers
            renderTree();

            // Auto-expand P1/C1 nodes containing selected pathways (if <= 50)
            if (count > 0 && count <= 50) {
              autoExpandSelected();
            }
          });

          // Clicking a chip in summary panel navigates to that pathway in tree
          $(document).on('click', '.pb-sel-chip', function() {
            var pwName = $(this).attr('data-pw');
            if (!pwName) return;
            // Find the pathway in tree and click it
            var container = document.getElementById('pb_tree_container');
            if (!container) return;
            var callEls = container.querySelectorAll('.pb-call');
            for (var i = 0; i < callEls.length; i++) {
              if (callEls[i].getAttribute('data-name') === pwName) {
                // Expand parent P1 and C1
                var c1 = callEls[i].closest('.pb-c1');
                var p1 = callEls[i].closest('.pb-p1');
                if (p1) p1.classList.add('expanded');
                if (c1) c1.classList.add('expanded');
                // Select and scroll
                $('#pb_tree_container .pb-call.selected').removeClass('selected');
                callEls[i].classList.add('selected');
                setTimeout(function() {
                  callEls[i].scrollIntoView({behavior: 'smooth', block: 'center'});
                }, 100);
                // Trigger detail panel load
                var c1Name = c1 ? c1.querySelector('.pb-c1-header span:nth-child(2)').textContent : '';
                var p1Name = p1 ? p1.querySelector('.pb-p1-header span:nth-child(2)').textContent : '';
                var selGroup3 = document.getElementById('pb_enrichment_group');
                Shiny.setInputValue('pb_pathway_click', {
                  name: pwName,
                  id: callEls[i].getAttribute('data-id'),
                  c1: c1Name,
                  p1: p1Name,
                  searchGene: null,
                  enrichGroup: selGroup3 ? selGroup3.value : null
                }, {priority: 'event'});
                return;
              }
            }
          });

          // Show/hide action bar below scatter plot
          Shiny.addCustomMessageHandler('afcToggleActionBar', function(data) {
            var bar = document.getElementById('afc_plot_actions');
            var countEl = document.getElementById('afc_action_count');
            if (bar) {
              bar.style.display = data.show ? 'block' : 'none';
            }
            if (countEl && data.count !== undefined) {
              countEl.textContent = data.count;
            }
          });

          Shiny.addCustomMessageHandler('switchToExplorerTab', function(data) {
            if (typeof switchToTab === 'function') switchToTab('afc_scatter');
          });

          function autoExpandSelected() {
            var container = document.getElementById('pb_tree_container');
            if (!container) return;
            var p1Els = container.querySelectorAll('.pb-p1');
            for (var i = 0; i < p1Els.length; i++) {
              var hasSelected = p1Els[i].querySelector('.pb-call.scatter-selected');
              if (hasSelected) {
                p1Els[i].classList.add('expanded');
                var c1Els = p1Els[i].querySelectorAll('.pb-c1');
                for (var j = 0; j < c1Els.length; j++) {
                  if (c1Els[j].querySelector('.pb-call.scatter-selected')) {
                    c1Els[j].classList.add('expanded');
                  }
                }
              }
            }
          }

          // Filter bar toggle
          $(document).on('change', '#pb_selected_filter_toggle', function() {
            pbFilterToSelected = this.checked;
            renderTree();
            if (pbFilterToSelected) autoExpandSelected();
          });

          // Filter bar clear
          $(document).on('click', '#pb_selected_filter_clear', function() {
            pbSelectedPathways = {};
            pbFilterToSelected = false;
            var bar = document.getElementById('pb_selected_filter_bar');
            if (bar) bar.style.display = 'none';
            var toggle = document.getElementById('pb_selected_filter_toggle');
            if (toggle) toggle.checked = false;
            var sumPanel = document.getElementById('pb_sel_summary');
            if (sumPanel) { sumPanel.style.display = 'none'; sumPanel.innerHTML = ''; }
            var showBtn = document.getElementById('pb_selected_filter_show');
            if (showBtn) showBtn.textContent = 'Show';
            renderTree();
          });

          // ------ Enrichment toggle ------

          $(document).on('change', '#pb_enrichment_group', function() {
            Shiny.setInputValue('pb_enrichment_request', {group: this.value}, {priority: 'event'});
            // Re-trigger detail panel for currently selected pathway with new group
            var selected = document.querySelector('#pb_tree_container .pb-call.selected');
            if (selected) {
              var name = selected.getAttribute('data-name');
              var id = selected.getAttribute('data-id');
              var c1 = selected.closest('.pb-c1');
              var p1 = selected.closest('.pb-p1');
              var c1Name = c1 ? c1.querySelector('.pb-c1-header span:nth-child(2)').textContent : '';
              var p1Name = p1 ? p1.querySelector('.pb-p1-header span:nth-child(2)').textContent : '';
              Shiny.setInputValue('pb_pathway_click', {
                name: name, id: id, c1: c1Name, p1: p1Name,
                enrichGroup: this.value
              }, {priority: 'event'});
            }
          });

        })();
      ")),
      # Cross-Comparison tab visibility toggle
      tags$script(HTML("
        Shiny.addCustomMessageHandler('toggleCompareTab', function(data) {
          var tab = document.querySelector('.top-nav-item[data-tab=\"cross_compare\"]');
          if (tab) tab.style.display = data.show ? '' : 'none';
        });
      "))
    ),

    # Horizontal top navigation bar
    div(
      class = "top-nav",
      div(
        class = "top-nav-inner",
        tags$a(href = "#", onclick = "switchToTab('about'); return false;",
               class = "top-nav-item active", `data-tab` = "about", "Home"),
        tags$a(href = "#", onclick = "switchToTab('upload'); return false;",
               class = "top-nav-item", `data-tab` = "upload",
               span(class = "top-nav-step", "Step 1"), "Upload & Analyze"),
        tags$a(href = "#", onclick = "switchToTab('afc_scatter'); return false;",
               class = "top-nav-item", `data-tab` = "afc_scatter",
               span(class = "top-nav-step", "Step 2"), "Pathway Change"),
        tags$a(href = "#", onclick = "switchToTab('cross_compare'); return false;",
               class = "top-nav-item", `data-tab` = "cross_compare",
               style = "display: none;",
               span(class = "top-nav-step", "2b"), "Compare"),
        div(class = "top-nav-dropdown-wrap",
          tags$a(href = "#", onclick = "switchToTab('heatmap_level1'); return false;",
                 class = "top-nav-item", `data-tab` = "heatmap_level1",
                 span(class = "top-nav-step", "Step 3"), "Super-Pathways"),
          div(class = "top-nav-dropdown",
            tags$a(href = "#", onclick = "switchToTab('heatmap_level1'); switchVizTab('l1_viz_tabs','strip'); return false;",
                   icon("braille"), "Faceted Strip"),
            tags$a(href = "#", onclick = "switchToTab('heatmap_level1'); switchVizTab('l1_viz_tabs','heatmap'); return false;",
                   icon("th"), "Heatmap")
          )
        ),
        div(class = "top-nav-dropdown-wrap",
          tags$a(href = "#", onclick = "switchToTab('heatmap_level2'); return false;",
                 class = "top-nav-item", `data-tab` = "heatmap_level2",
                 span(class = "top-nav-step", "Step 4"), "Sub-pathways"),
          div(class = "top-nav-dropdown",
            tags$a(href = "#", onclick = "switchToTab('heatmap_level2'); switchVizTab('l2_viz_tabs','strip'); return false;",
                   icon("braille"), "Faceted Strip"),
            tags$a(href = "#", onclick = "switchToTab('heatmap_level2'); switchVizTab('l2_viz_tabs','heatmap'); return false;",
                   icon("th"), "Heatmap"),
            tags$a(href = "#", onclick = "switchToTab('heatmap_level2'); switchVizTab('l2_viz_tabs','lollipop'); return false;",
                   icon("chart-bar"), "Grouped Lollipop")
          )
        ),
        tags$a(href = "#", onclick = "switchToTab('lollipop'); return false;",
               class = "top-nav-item", `data-tab` = "lollipop",
               span(class = "top-nav-step", "Step 5"), "Lollipop Plots"),
        tags$a(href = "#", onclick = "switchToTab('download'); return false;",
               class = "top-nav-item", `data-tab` = "download",
               span(class = "top-nav-step", "Step 6"), "Download")
      )
    ),

    tabItems(
      # ============================================================
      # Tab 0: About
      # ============================================================
      tabItem(
        tabName = "about",

        # ── SECTION 1: Hero ──
        div(
          class = "scroll-hero reveal",
          style = "background: #0f172a; border-radius: 20px; padding: 80px 40px 72px; text-align: center; position: relative; overflow: hidden; margin-bottom: 0;",
          # Animated gradient background
          div(style = "position: absolute; top: 0; left: 0; right: 0; bottom: 0; background: radial-gradient(ellipse at 30% 20%, rgba(37,99,235,0.15) 0%, transparent 50%), radial-gradient(ellipse at 70% 80%, rgba(99,102,241,0.1) 0%, transparent 50%); pointer-events: none;"),
          # Content
          div(style = "position: relative; z-index: 1;",
            p(style = "color: #60a5fa; font-size: 12px; font-weight: 600; letter-spacing: 0.15em; text-transform: uppercase; margin-bottom: 16px;",
              "Reactome Pathway Enrichment"),
            h1(style = "color: #f1f5f9; font-size: clamp(2.5rem, 5vw, 4rem); font-weight: 800; letter-spacing: -0.04em; margin: 0 auto 16px; max-width: 700px; line-height: 1.05;",
               "Super-Pathway Analysis"),
            p(style = "color: #94a3b8; font-size: 17px; font-weight: 400; max-width: 540px; margin: 0 auto 32px; line-height: 1.6;",
              "Group thousands of differentially expressed genes into interpretable biological super-pathways."),
            div(style = "display: flex; justify-content: center; gap: 12px; flex-wrap: wrap;",
              tags$a(href = "#", onclick = "switchToTab('upload'); return false;",
                class = "btn",
                style = "background: #2563eb; color: #fff; padding: 12px 28px; border-radius: 9999px; font-size: 14px; font-weight: 600; text-decoration: none; transition: all 0.2s ease; box-shadow: 0 0 20px rgba(37,99,235,0.3);",
                icon("play"), " Get Started"),
              tags$a(href = "https://github.com/anitasalamon/Super-Pathway_Analysis", target = "_blank",
                class = "btn",
                style = "background: rgba(255,255,255,0.06); color: #94a3b8; padding: 12px 28px; border-radius: 9999px; font-size: 14px; font-weight: 500; text-decoration: none; border: 1px solid rgba(255,255,255,0.1); transition: all 0.2s ease;",
                icon("github"), " GitHub")
            ),

            # ── Funnel: Genes → DEGs → Pathways → Super-Pathways ──
            div(class = "funnel-viz",
              # Stage 1: All genes (scattered gray dots)
              div(class = "funnel-stage",
                div(class = "gene-cloud",
                  div(class="gene-dot", style="top:8%;left:12%;background:#94a3b8;animation-delay:0s;"),
                  div(class="gene-dot", style="top:60%;left:5%;background:#94a3b8;animation-delay:0.3s;"),
                  div(class="gene-dot", style="top:25%;left:42%;background:#94a3b8;animation-delay:0.6s;"),
                  div(class="gene-dot", style="top:72%;left:35%;background:#94a3b8;animation-delay:0.15s;"),
                  div(class="gene-dot", style="top:5%;left:70%;background:#94a3b8;animation-delay:0.9s;"),
                  div(class="gene-dot", style="top:45%;left:65%;background:#94a3b8;animation-delay:0.45s;"),
                  div(class="gene-dot", style="top:85%;left:55%;background:#94a3b8;animation-delay:1.2s;"),
                  div(class="gene-dot", style="top:15%;left:85%;background:#94a3b8;animation-delay:0.75s;"),
                  div(class="gene-dot", style="top:50%;left:20%;background:#94a3b8;animation-delay:1.05s;"),
                  div(class="gene-dot", style="top:35%;left:90%;background:#94a3b8;animation-delay:0.2s;"),
                  div(class="gene-dot", style="top:80%;left:78%;background:#94a3b8;animation-delay:1.4s;"),
                  div(class="gene-dot", style="top:18%;left:55%;background:#94a3b8;animation-delay:0.5s;")
                ),
                div(class = "funnel-stage-number", "20,000+"),
                div(class = "funnel-stage-label", "Genes")
              ),
              # Arrow 1
              div(class = "funnel-arrow"),
              # Stage 2: DEGs (colored UP/DOWN dots)
              div(class = "funnel-stage",
                div(class = "deg-cloud",
                  div(class="deg-dot", style="top:5%;left:10%;background:#e11d48;animation-delay:0.1s;"),
                  div(class="deg-dot", style="top:25%;left:50%;background:#6366f1;animation-delay:0.4s;"),
                  div(class="deg-dot", style="top:55%;left:8%;background:#e11d48;animation-delay:0.7s;"),
                  div(class="deg-dot", style="top:10%;left:75%;background:#6366f1;animation-delay:0.2s;"),
                  div(class="deg-dot", style="top:45%;left:35%;background:#e11d48;animation-delay:0.9s;"),
                  div(class="deg-dot", style="top:75%;left:60%;background:#6366f1;animation-delay:0.35s;"),
                  div(class="deg-dot", style="top:35%;left:82%;background:#e11d48;animation-delay:0.6s;"),
                  div(class="deg-dot", style="top:85%;left:30%;background:#6366f1;animation-delay:1.0s;")
                ),
                div(class = "funnel-stage-number", "~3,500"),
                div(class = "funnel-stage-label", "DE Genes")
              ),
              # Arrow 2
              div(class = "funnel-arrow"),
              # Stage 3: Pathways (colored pips)
              div(class = "funnel-stage",
                div(class = "pathway-cluster",
                  div(class="pathway-pip", style="background:#e11d48;animation-delay:0.1s;"),
                  div(class="pathway-pip", style="background:#6366f1;animation-delay:0.3s;"),
                  div(class="pathway-pip", style="background:#60a5fa;animation-delay:0.5s;"),
                  div(class="pathway-pip", style="background:#e11d48;animation-delay:0.2s;"),
                  div(class="pathway-pip", style="background:#6366f1;animation-delay:0.7s;")
                ),
                div(class = "funnel-stage-number", "~2,000"),
                div(class = "funnel-stage-label", "Pathways"),
                div(class = "funnel-stage-sublabel", "AGR + AFC")
              ),
              # Arrow 3
              div(class = "funnel-arrow"),
              # Stage 4: Super-Pathways (bold blocks)
              div(class = "funnel-stage",
                div(class = "sp-block-row",
                  div(class="sp-block", style="background:#2563eb;animation-delay:0s;"),
                  div(class="sp-block", style="background:#3b82f6;animation-delay:0.15s;"),
                  div(class="sp-block", style="background:#1d4ed8;animation-delay:0.3s;")
                ),
                div(class = "funnel-stage-number", "29"),
                div(class = "funnel-stage-label", "Super-Pathways")
              )
            )
          )
        ),

        div(style = "height: 80px;"),

        # ── SECTION 2: Pipeline Steps ──
        div(style = "text-align: center; margin-bottom: 48px;",
          class = "reveal",
          p(style = "color: #2563eb; font-size: 12px; font-weight: 600; letter-spacing: 0.15em; text-transform: uppercase; margin-bottom: 8px;", "HOW IT WORKS"),
          h2(style = "color: #0f172a; font-size: clamp(1.5rem, 3vw, 2.2rem); font-weight: 800; letter-spacing: -0.03em; margin: 0;",
             "From Transcriptome to Super-Pathways")
        ),

        # Step 1
        div(class = "reveal-left", style = "display: flex; align-items: center; gap: 48px; margin-bottom: 64px; flex-wrap: wrap;",
          div(style = "flex: 1; min-width: 280px;",
            div(style = "display: inline-flex; align-items: center; justify-content: center; width: 48px; height: 48px; background: #eff6ff; border-radius: 12px; margin-bottom: 16px;",
              span(style = "color: #2563eb; font-size: 20px; font-weight: 800;", "1")),
            h3(style = "color: #0f172a; font-size: 22px; font-weight: 700; letter-spacing: -0.02em; margin: 0 0 8px;", "Upload Your Data"),
            p(style = "color: #64748b; font-size: 15px; line-height: 1.7; margin: 0;",
              "DESeq2, limma, edgeR, or Seurat. Any DE results file. Columns are auto-detected. CSV, Excel, or TSV.")
          ),
          div(style = "flex: 1; min-width: 280px; background: #0f172a; border-radius: 16px; padding: 24px; font-family: 'JetBrains Mono', monospace; font-size: 12px; color: #94a3b8; line-height: 2;",
            HTML("<span style='color:#64748b;'># Your DE results file</span><br><span style='color:#60a5fa;'>gene</span> &nbsp; <span style='color:#60a5fa;'>log2FC</span> &nbsp; <span style='color:#60a5fa;'>padj</span><br><span style='color:#f1f5f9;'>Acta2</span> &nbsp; <span style='color:#e11d48;'>+2.45</span> &nbsp;&nbsp; <span style='color:#94a3b8;'>0.0003</span><br><span style='color:#f1f5f9;'>Myh11</span> &nbsp; <span style='color:#6366f1;'>-1.82</span> &nbsp;&nbsp; <span style='color:#94a3b8;'>0.012</span><br><span style='color:#f1f5f9;'>Fn1</span> &nbsp;&nbsp;&nbsp; <span style='color:#e11d48;'>+3.10</span> &nbsp;&nbsp; <span style='color:#94a3b8;'>0.0001</span><br><span style='color:#64748b;'>... ~3,500 significant genes</span>")
          )
        ),

        # Step 2
        div(class = "reveal-right", style = "display: flex; align-items: center; gap: 48px; margin-bottom: 64px; flex-wrap: wrap-reverse;",
          div(style = "flex: 1; min-width: 280px; text-align: center;",
            HTML(paste0(
              "<div style='display: inline-grid; grid-template-columns: auto auto; column-gap: 12px; row-gap: 0;'>",
              "<div style='align-self: end; text-align: center;'>",
              "<div style='font-size: 18px; font-weight: 800; color: #e11d48; line-height: 1.2;'>1,894</div>",
              "<div style='font-size: 11px; color: #64748b; margin: 3px 0 5px;'>UP</div>",
              "<div style='width: 56px; height: 90px; background: linear-gradient(to top, #fda4af, #e11d48); border-radius: 8px 8px 0 0;'></div>",
              "</div>",
              "<div></div>",
              "<div></div>",
              "<div style='align-self: start; text-align: center;'>",
              "<div style='width: 56px; height: 100px; background: linear-gradient(to bottom, #a5b4fc, #6366f1); border-radius: 0 0 8px 8px;'></div>",
              "<div style='font-size: 11px; color: #64748b; margin: 5px 0 3px;'>DOWN</div>",
              "<div style='font-size: 18px; font-weight: 800; color: #6366f1; line-height: 1.2;'>2,086</div>",
              "</div>",
              "</div>"))
          ),
          div(style = "flex: 1; min-width: 280px;",
            div(style = "display: inline-flex; align-items: center; justify-content: center; width: 48px; height: 48px; background: #eff6ff; border-radius: 12px; margin-bottom: 16px;",
              span(style = "color: #2563eb; font-size: 20px; font-weight: 800;", "2")),
            h3(style = "color: #0f172a; font-size: 22px; font-weight: 700; letter-spacing: -0.02em; margin: 0 0 8px;", "Separate UP & DOWN"),
            p(style = "color: #64748b; font-size: 15px; line-height: 1.7; margin: 0;",
              "Genes are split by direction of change. Upregulated and downregulated genes are tracked independently throughout the entire analysis, giving you directional insight at every level.")
          )
        ),

        # Step 3
        div(class = "reveal-left", style = "display: flex; align-items: center; gap: 48px; margin-bottom: 64px; flex-wrap: wrap;",
          div(style = "flex: 1; min-width: 280px;",
            div(style = "display: inline-flex; align-items: center; justify-content: center; width: 48px; height: 48px; background: #eff6ff; border-radius: 12px; margin-bottom: 16px;",
              span(style = "color: #2563eb; font-size: 20px; font-weight: 800;", "3")),
            h3(style = "color: #0f172a; font-size: 22px; font-weight: 700; letter-spacing: -0.02em; margin: 0 0 8px;", "Measure Pathway Change"),
            p(style = "color: #64748b; font-size: 15px; line-height: 1.7; margin: 0;",
              HTML("Every gene maps onto Reactome's ~2,000 pathways. Two metrics per pathway: <b>Range of Change</b> (AGR), total fraction of DE genes, and <b>Magnitude of Change</b> (AFC), mean absolute log2 fold-change."))
          ),
          div(style = "flex: 1; min-width: 280px; background: #ffffff; border: 1px solid #e2e8f0; border-radius: 16px; padding: 28px; text-align: center;",
            div(style = "font-family: 'JetBrains Mono', monospace; font-size: 13px; color: #0f172a; background: #f8fafc; padding: 14px; border-radius: 10px; margin-bottom: 10px;",
              HTML("AGR = GR-UP + |GR-DOWN|")),
            p(style = "color: #64748b; font-size: 11px; margin: 0 0 12px;", "Range of Change: total fraction of DE genes"),
            div(style = "font-family: 'JetBrains Mono', monospace; font-size: 13px; color: #0f172a; background: #f8fafc; padding: 14px; border-radius: 10px; margin-bottom: 10px;",
              HTML("AFC = (1/n<sub>DE</sub>) &Sigma;|log<sub>2</sub>FC<sub>i</sub>|")),
            p(style = "color: #64748b; font-size: 11px; margin: 0;", "Magnitude of Change: mean absolute log2 fold-change")
          )
        ),

        # Step 4
        div(class = "reveal-right", style = "display: flex; align-items: center; gap: 48px; margin-bottom: 64px; flex-wrap: wrap-reverse;",
          div(style = "flex: 1; min-width: 280px; text-align: center;",
            HTML(paste0(
              "<div style='padding: 24px 12px;'>",
              # Tier 1: Root node
              "<div style='display: inline-block; background: linear-gradient(135deg, #2563eb, #1d4ed8); color: #fff; padding: 12px 32px; border-radius: 14px; font-size: 16px; font-weight: 700; box-shadow: 0 4px 14px rgba(37,99,235,0.25);'>Metabolism</div>",
              "<div style='font-size: 10px; color: #94a3b8; letter-spacing: 0.08em; margin-top: 4px;'><span style='text-transform: uppercase; letter-spacing: 0.12em;'>Tier 1</span> &middot; Super-Pathway</div>",
              # Vertical connector from Tier 1
              "<div style='width: 2px; height: 20px; background: linear-gradient(to bottom, #3b82f6, #93c5fd); margin: 0 auto;'></div>",
              # Horizontal branch bar
              "<div style='position: relative; max-width: 320px; margin: 0 auto;'>",
              "<div style='height: 2px; background: #93c5fd; margin: 0 16%;'></div>",
              # Tier 2 row
              "<div style='display: flex; justify-content: space-between;'>",
              # Branch A
              "<div style='text-align: center; flex: 1;'>",
              "<div style='width: 2px; height: 16px; background: #93c5fd; margin: 0 auto;'></div>",
              "<div style='background: #dbeafe; color: #1e40af; padding: 8px 14px; border-radius: 10px; font-size: 12px; font-weight: 600; display: inline-block;'>Lipid Metabolism</div>",
              "<div style='font-size: 10px; color: #94a3b8; letter-spacing: 0.08em; margin-top: 3px;'><span style='text-transform: uppercase; letter-spacing: 0.12em;'>Tier 2</span> &middot; Sub-Pathway</div>",
              "<div style='width: 2px; height: 14px; background: #cbd5e1; margin: 4px auto 0;'></div>",
              "<div style='display: flex; gap: 5px; justify-content: center;'>",
              "<div style='background: #f1f5f9; color: #475569; padding: 5px 9px; border-radius: 6px; font-size: 10px; font-weight: 500;'>FA Synthesis</div>",
              "<div style='background: #f1f5f9; color: #475569; padding: 5px 9px; border-radius: 6px; font-size: 10px; font-weight: 500;'>Cholesterol</div>",
              "</div>",
              "<div style='font-size: 10px; color: #94a3b8; letter-spacing: 0.08em; margin-top: 3px;'><span style='text-transform: uppercase; letter-spacing: 0.12em;'>Tier 3</span> &middot; Pathway</div>",
              "</div>",
              # Branch B
              "<div style='text-align: center; flex: 1;'>",
              "<div style='width: 2px; height: 16px; background: #93c5fd; margin: 0 auto;'></div>",
              "<div style='background: #dbeafe; color: #1e40af; padding: 8px 14px; border-radius: 10px; font-size: 12px; font-weight: 600; display: inline-block;'>Amino Acid</div>",
              "<div style='font-size: 10px; color: #94a3b8; letter-spacing: 0.08em; margin-top: 3px;'><span style='text-transform: uppercase; letter-spacing: 0.12em;'>Tier 2</span> &middot; Sub-Pathway</div>",
              "<div style='width: 2px; height: 14px; background: #cbd5e1; margin: 4px auto 0;'></div>",
              "<div style='display: flex; gap: 5px; justify-content: center;'>",
              "<div style='background: #f1f5f9; color: #475569; padding: 5px 9px; border-radius: 6px; font-size: 10px; font-weight: 500;'>Branched</div>",
              "<div style='background: #f1f5f9; color: #475569; padding: 5px 9px; border-radius: 6px; font-size: 10px; font-weight: 500;'>Urea Cycle</div>",
              "</div>",
              "<div style='font-size: 10px; color: #94a3b8; letter-spacing: 0.08em; margin-top: 3px;'><span style='text-transform: uppercase; letter-spacing: 0.12em;'>Tier 3</span> &middot; Pathway</div>",
              "</div>",
              "</div></div>",
              "</div>"))
          ),
          div(style = "flex: 1; min-width: 280px;",
            div(style = "display: inline-flex; align-items: center; justify-content: center; width: 48px; height: 48px; background: #eff6ff; border-radius: 12px; margin-bottom: 16px;",
              span(style = "color: #2563eb; font-size: 20px; font-weight: 800;", "4")),
            h3(style = "color: #0f172a; font-size: 22px; font-weight: 700; letter-spacing: -0.02em; margin: 0 0 8px;", "3-Tier Hierarchy"),
            p(style = "color: #64748b; font-size: 15px; line-height: 1.7; margin: 0;",
              "~2,600 pathways (Tier 3) roll up into 186 sub-pathways (Tier 2), which aggregate into 29 super-pathways (Tier 1). Gene ratios propagate upward, so every level carries quantitative directional information.")
          )
        ),

        # Step 5
        div(class = "reveal-left", style = "display: flex; align-items: center; gap: 48px; margin-bottom: 64px; flex-wrap: wrap;",
          div(style = "flex: 1; min-width: 280px;",
            div(style = "display: inline-flex; align-items: center; justify-content: center; width: 48px; height: 48px; background: #eff6ff; border-radius: 12px; margin-bottom: 16px;",
              span(style = "color: #2563eb; font-size: 20px; font-weight: 800;", "5")),
            h3(style = "color: #0f172a; font-size: 22px; font-weight: 700; letter-spacing: -0.02em; margin: 0 0 8px;", "Visualize & Explore"),
            p(style = "color: #64748b; font-size: 15px; line-height: 1.7; margin: 0;",
              "Scatter plots, heatmaps, lollipop charts, and a hierarchical pathway browser. Every visualization is interactive and publication-ready.")
          ),
          div(style = "flex: 1; min-width: 280px; display: flex; gap: 8px; justify-content: center;",
            div(style = "background: #ffffff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 16px 20px; text-align: center; flex: 1;",
              icon("th", style = "color: #2563eb; font-size: 20px; margin-bottom: 8px;"),
              div(style = "font-size: 12px; font-weight: 600; color: #0f172a;", "Heatmaps")),
            div(style = "background: #ffffff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 16px 20px; text-align: center; flex: 1;",
              icon("chart-bar", style = "color: #2563eb; font-size: 20px; margin-bottom: 8px;"),
              div(style = "font-size: 12px; font-weight: 600; color: #0f172a;", "Lollipop")),
            div(style = "background: #ffffff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 16px 20px; text-align: center; flex: 1;",
              icon("microscope", style = "color: #2563eb; font-size: 20px; margin-bottom: 8px;"),
              div(style = "font-size: 12px; font-weight: 600; color: #0f172a;", "Explorer"))
          )
        ),

        div(style = "height: 32px;"),

        # ── SECTION 3: Interactive Super-Pathways ──
        div(class = "reveal", style = "background: #0f172a; border-radius: 20px; padding: 48px 32px; position: relative; overflow: hidden;",
          div(style = "position: absolute; top: 0; left: 0; right: 0; bottom: 0; background: radial-gradient(ellipse at 50% 0%, rgba(37,99,235,0.12) 0%, transparent 60%); pointer-events: none;"),
          div(style = "position: relative; z-index: 1;",
            div(style = "text-align: center; margin-bottom: 24px;",
              p(style = "color: #60a5fa; font-size: 12px; font-weight: 600; letter-spacing: 0.15em; text-transform: uppercase; margin-bottom: 8px;", "EXPLORE"),
              h3(style = "color: #f1f5f9; font-weight: 700; font-size: 22px; letter-spacing: -0.02em; margin: 0 0 6px;",
                 "The Super-Pathways"),
              p(style = "color: #64748b; font-size: 13px; margin: 0;",
                "Click any super-pathway to explore its sub-pathways")
            ),

              # CSS for the interactive constellation
                tags$style(HTML("
                  .sp-grid { display: flex; flex-wrap: wrap; justify-content: center; gap: 8px; max-width: 900px; margin: 0 auto; }
                  .sp-node {
                    position: relative;
                    background: rgba(9,9,11,0.65);
                    color: #d4d4d8;
                    border: 1px solid rgba(39,39,42,0.5);
                    border-radius: 20px;
                    padding: 6px 16px;
                    font-size: 11px;
                    font-weight: 500;
                    cursor: pointer;
                    transition: all 0.35s cubic-bezier(0.4, 0, 0.2, 1);
                    backdrop-filter: blur(4px);
                    user-select: none;
                  }
                  .sp-node:hover {
                    background: rgba(37,99,235,0.15);
                    border-color: rgba(37,99,235,0.4);
                    color: #f1f5f9;
                    transform: translateY(-2px);
                    box-shadow: 0 4px 20px rgba(37,99,235,0.15);
                  }
                  .sp-node.active {
                    background: #2563eb;
                    color: #ffffff;
                    border-color: #3b82f6;
                    box-shadow: 0 0 24px rgba(37,99,235,0.3);
                    transform: translateY(-2px);
                  }
                  .sp-node .sp-count {
                    display: inline-block;
                    background: rgba(255,255,255,0.12);
                    color: rgba(255,255,255,0.6);
                    font-size: 9px;
                    font-weight: 600;
                    padding: 1px 6px;
                    border-radius: 8px;
                    margin-left: 6px;
                    transition: all 0.3s ease;
                  }
                  .sp-node.active .sp-count {
                    background: rgba(255,255,255,0.25);
                    color: #fff;
                  }
                  /* Sub-pathway expansion panel */
                  .sp-expand {
                    max-height: 0;
                    overflow: hidden;
                    transition: max-height 0.5s cubic-bezier(0.4, 0, 0.2, 1), opacity 0.4s ease, margin 0.4s ease;
                    opacity: 0;
                    margin: 0 auto;
                    max-width: 900px;
                  }
                  .sp-expand.open {
                    max-height: 600px;
                    opacity: 1;
                    margin: 16px auto;
                  }
                  .sp-expand-inner {
                    background: rgba(1,1,1,0.85);
                    backdrop-filter: blur(8px);
                    border: 1px solid #1e293b;
                    border-radius: 16px;
                    padding: 20px 24px;
                    animation: spSlideIn 0.4s cubic-bezier(0.4, 0, 0.2, 1);
                  }
                  @keyframes spSlideIn {
                    from { transform: translateY(-8px); opacity: 0; }
                    to { transform: translateY(0); opacity: 1; }
                  }
                  .sp-expand-header {
                    display: flex;
                    align-items: center;
                    justify-content: space-between;
                    margin-bottom: 14px;
                    padding-bottom: 10px;
                    border-bottom: 1px solid #1e293b;
                  }
                  .sp-expand-title {
                    color: #f1f5f9;
                    font-size: 14px;
                    font-weight: 600;
                    letter-spacing: -0.01em;
                  }
                  .sp-expand-badge {
                    background: #2563eb;
                    color: #ffffff;
                    font-size: 10px;
                    font-weight: 600;
                    padding: 3px 10px;
                    border-radius: 12px;
                    letter-spacing: 0.04em;
                  }
                  .sp-expand-close {
                    color: #64748b;
                    background: none;
                    border: none;
                    font-size: 18px;
                    cursor: pointer;
                    padding: 0 4px;
                    transition: color 0.2s;
                  }
                  .sp-expand-close:hover { color: #f1f5f9; }
                  .sp-children {
                    display: flex;
                    flex-wrap: wrap;
                    gap: 6px;
                  }
                  .sp-child {
                    background: rgba(37,99,235,0.1);
                    border: 1px solid rgba(37,99,235,0.2);
                    color: #60a5fa;
                    font-size: 10px;
                    font-weight: 500;
                    padding: 5px 12px;
                    border-radius: 14px;
                    animation: spChildPop 0.3s cubic-bezier(0.4, 0, 0.2, 1) backwards;
                    transition: all 0.2s ease;
                  }
                  .sp-child:hover {
                    background: rgba(37,99,235,0.2);
                    border-color: rgba(37,99,235,0.4);
                    color: #f1f5f9;
                  }
                  @keyframes spChildPop {
                    from { transform: scale(0.85); opacity: 0; }
                    to { transform: scale(1); opacity: 1; }
                  }
                  /* Staggered animation delays for children */
                  .sp-child:nth-child(1) { animation-delay: 0.02s; }
                  .sp-child:nth-child(2) { animation-delay: 0.05s; }
                  .sp-child:nth-child(3) { animation-delay: 0.08s; }
                  .sp-child:nth-child(4) { animation-delay: 0.11s; }
                  .sp-child:nth-child(5) { animation-delay: 0.14s; }
                  .sp-child:nth-child(6) { animation-delay: 0.17s; }
                  .sp-child:nth-child(7) { animation-delay: 0.20s; }
                  .sp-child:nth-child(8) { animation-delay: 0.23s; }
                  .sp-child:nth-child(9) { animation-delay: 0.26s; }
                  .sp-child:nth-child(10) { animation-delay: 0.29s; }
                  .sp-child:nth-child(11) { animation-delay: 0.32s; }
                  .sp-child:nth-child(12) { animation-delay: 0.35s; }
                  .sp-child:nth-child(13) { animation-delay: 0.38s; }
                  .sp-child:nth-child(14) { animation-delay: 0.41s; }
                  .sp-child:nth-child(15) { animation-delay: 0.44s; }
                  .sp-child:nth-child(16) { animation-delay: 0.47s; }
                  .sp-child:nth-child(17) { animation-delay: 0.50s; }
                  .sp-child:nth-child(18) { animation-delay: 0.53s; }

                  /* Dark mode adjustments */
                ")),

                # The grid of 29 super-pathway nodes
                div(class = "sp-grid", id = "sp-grid",
                  HTML('
                    <div class="sp-node" data-sp="autophagy">Autophagy<span class="sp-count">3</span></div>
                    <div class="sp-node" data-sp="cell_cycle">Cell Cycle<span class="sp-count">3</span></div>
                    <div class="sp-node" data-sp="cell_comm">Cell Communication<span class="sp-count">3</span></div>
                    <div class="sp-node" data-sp="cellular_resp">Cellular Responses<span class="sp-count">3</span></div>
                    <div class="sp-node" data-sp="chromatin">Chromatin<span class="sp-count">2</span></div>
                    <div class="sp-node" data-sp="circadian">Circadian Clock<span class="sp-count">9</span></div>
                    <div class="sp-node" data-sp="development">Development<span class="sp-count">18</span></div>
                    <div class="sp-node" data-sp="digestion">Digestion<span class="sp-count">2</span></div>
                    <div class="sp-node" data-sp="disease">Disease<span class="sp-count">12</span></div>
                    <div class="sp-node" data-sp="dna_repair">DNA Repair<span class="sp-count">6</span></div>
                    <div class="sp-node" data-sp="dna_replication">DNA Replication<span class="sp-count">2</span></div>
                    <div class="sp-node" data-sp="drug_adme">Drug ADME<span class="sp-count">8</span></div>
                    <div class="sp-node" data-sp="ecm">ECM Organization<span class="sp-count">9</span></div>
                    <div class="sp-node" data-sp="gene_expr">Gene Expression<span class="sp-count">6</span></div>
                    <div class="sp-node" data-sp="hemostasis">Hemostasis<span class="sp-count">7</span></div>
                    <div class="sp-node" data-sp="immune">Immune System<span class="sp-count">3</span></div>
                    <div class="sp-node" data-sp="metabolism">Metabolism<span class="sp-count">15</span></div>
                    <div class="sp-node" data-sp="protein_met">Protein Metabolism<span class="sp-count">9</span></div>
                    <div class="sp-node" data-sp="rna_met">RNA Metabolism<span class="sp-count">14</span></div>
                    <div class="sp-node" data-sp="muscle">Muscle Contraction<span class="sp-count">3</span></div>
                    <div class="sp-node" data-sp="neuronal">Neuronal System<span class="sp-count">4</span></div>
                    <div class="sp-node" data-sp="organelle">Organelle Biogenesis<span class="sp-count">2</span></div>
                    <div class="sp-node" data-sp="cell_death">Cell Death<span class="sp-count">2</span></div>
                    <div class="sp-node" data-sp="protein_loc">Protein Localization<span class="sp-count">4</span></div>
                    <div class="sp-node" data-sp="reproduction">Reproduction<span class="sp-count">3</span></div>
                    <div class="sp-node" data-sp="sensory">Sensory Perception<span class="sp-count">4</span></div>
                    <div class="sp-node" data-sp="signal">Signal Transduction<span class="sp-count">17</span></div>
                    <div class="sp-node" data-sp="transport">Sm. Molecule Transport<span class="sp-count">11</span></div>
                    <div class="sp-node" data-sp="vesicle">Vesicle Transport<span class="sp-count">2</span></div>
                  ')
                ),

                # Expansion panel (filled by JS)
                div(class = "sp-expand", id = "sp-expand"),

                # JS for click-to-expand with animations
                tags$script(HTML('
                  (function() {
                    var data = {
                      "autophagy": { name: "Autophagy", children: ["Chaperone Mediated Autophagy", "Late Endosomal Microautophagy", "Macroautophagy"] },
                      "cell_cycle": { name: "Cell Cycle", children: ["Cell Cycle Checkpoints", "Cell Cycle, Mitotic", "Chromosome Maintenance"] },
                      "cell_comm": { name: "Cell-Cell Communication", children: ["Cell Junction Organization", "Nephrin Family Interactions", "Signal Regulatory Protein Family Interactions"] },
                      "cellular_resp": { name: "Cellular Responses to Stimuli", children: ["Cellular Responses to Mechanical Stimuli", "Cellular Responses to Stress", "Response to Metal Ions"] },
                      "chromatin": { name: "Chromatin Organization", children: ["ATP-Dependent Chromatin Remodelers", "Chromatin Modifying Enzymes"] },
                      "circadian": { name: "Circadian Clock", children: ["BMAL1:CLOCK Activates Circadian Expression", "Degradation of CRY and PER Proteins", "Expression of BMAL, CLOCK, and NPAS2", "Phosphorylated BMAL1:CLOCK Activates Core Clock Genes", "Phosphorylation of BMAL1 and CLOCK", "Phosphorylation of CRY:PER:Kinase Complex", "Phosphorylation of CLOCK, Acetylation of BMAL1", "RORA/B/C and NR1D1 Regulate Gene Expression", "CRY:PER:Kinase Complex Represses BMAL:CLOCK"] },
                      "development": { name: "Developmental Biology", children: ["Activation of HOX Genes", "Adipogenesis", "Cardiogenesis", "Developmental Cell Lineages", "Differentiation of T Cells", "Gastrulation", "Keratinization", "Kidney Development", "LGI-ADAM Interactions", "Maternal to Zygotic Transition", "MITF-M-Regulated Melanocyte Development", "Myogenesis", "Nervous System Development", "Regulation of Beta-Cell Development", "Signaling by Nodal", "Granulopoiesis Regulation", "Pluripotent Stem Cell Regulation", "Testis Differentiation Regulation"] },
                      "digestion": { name: "Digestion & Absorption", children: ["Digestion", "Intestinal Absorption"] },
                      "disease": { name: "Disease", children: ["Diseases of Cellular Stress Response", "Diseases of DNA Repair", "Diseases of Hemostasis", "Diseases of Immune System", "Diseases of Metabolism", "Diseases of Mitotic Cell Cycle", "Diseases of Programmed Cell Death", "Diseases of Signal Transduction", "Diseases of the Neuronal System", "Disorders of Development", "Disorders of Transmembrane Transporters", "Infectious Disease"] },
                      "dna_repair": { name: "DNA Repair", children: ["Base Excision Repair", "DNA Damage Bypass", "DNA Damage Reversal", "DNA Double-Strand Break Repair", "Mismatch Repair", "Nucleotide Excision Repair"] },
                      "dna_replication": { name: "DNA Replication", children: ["DNA Replication Pre-Initiation", "Strand-Asynchronous Mitochondrial DNA Replication"] },
                      "drug_adme": { name: "Drug ADME", children: ["Abacavir ADME", "Aspirin ADME", "Atorvastatin ADME", "Azathioprine ADME", "Ciprofloxacin ADME", "Paracetamol ADME", "Prednisone ADME", "Ribavirin ADME"] },
                      "ecm": { name: "ECM Organization", children: ["Collagen Formation", "Degradation of the ECM", "ECM Proteoglycans", "Elastic Fibre Formation", "Fibronectin Matrix Formation", "Integrin Cell Surface Interactions", "Invadopodia Formation", "Laminin Interactions", "Non-Integrin Membrane-ECM Interactions"] },
                      "gene_expr": { name: "Gene Expression (Transcription)", children: ["Epigenetic Regulation of Gene Expression", "Gene Silencing by RNA", "RNA Polymerase I Transcription", "RNA Polymerase II Transcription", "RNA Polymerase III Transcription", "Transcription from Mitochondrial Promoters"] },
                      "hemostasis": { name: "Hemostasis", children: ["Cell Surface Interactions at Vascular Wall", "Dissolution of Fibrin Clot", "Megakaryocyte Development & Platelet Production", "Formation of Fibrin Clot", "Platelet Activation & Aggregation", "Platelet Adhesion to Exposed Collagen", "Platelet Homeostasis"] },
                      "immune": { name: "Immune System", children: ["Adaptive Immune System", "Cytokine Signaling in Immune System", "Innate Immune System"] },
                      "metabolism": { name: "Metabolism", children: ["Aerobic Respiration & Electron Transport", "Biological Oxidations", "Cytosolic Iron-Sulfur Cluster Assembly", "Inositol Phosphate Metabolism", "Integration of Energy Metabolism", "Amino Acid Metabolism", "Carbohydrate Metabolism", "Lipid Metabolism", "Nitric Oxide Metabolism", "Nucleotide Metabolism", "Porphyrin Metabolism", "Vitamin & Cofactor Metabolism", "Mitochondrial Iron-Sulfur Cluster Biogenesis", "Pyrophosphate Hydrolysis", "Reversible Hydration of CO\\u2082"] },
                      "protein_met": { name: "Metabolism of Proteins", children: ["Amyloid Fiber Formation", "Mitochondrial Protein Degradation", "Peptide Hormone Metabolism", "Post-Translational Modification", "Protein Folding", "Protein Repair", "IGF Transport & Uptake Regulation", "Surfactant Metabolism", "Translation"] },
                      "rna_met": { name: "Metabolism of RNA", children: ["Deadenylation-Dependent mRNA Decay", "IGF2BP RNA Binding", "Non-Coding RNA Metabolism", "Mitochondrial mRNA Modification", "Mitochondrial RNA Degradation", "mRNA Capping", "mRNA Editing", "Nonsense-Mediated Decay", "Nuclear RNA Decay", "Intron-Containing Pre-mRNA Processing", "Intronless Pre-mRNA Processing", "AU-Rich Element mRNA Stability", "rRNA Processing", "tRNA Processing"] },
                      "muscle": { name: "Muscle Contraction", children: ["Cardiac Conduction", "Smooth Muscle Contraction", "Striated Muscle Contraction"] },
                      "neuronal": { name: "Neuronal System", children: ["Potassium Channels", "Protein-Protein Interactions at Synapses", "Chemical Synapse Transmission", "Electrical Synapse Transmission"] },
                      "organelle": { name: "Organelle Biogenesis", children: ["Cilium Assembly", "Mitochondrial Biogenesis"] },
                      "cell_death": { name: "Programmed Cell Death", children: ["Apoptosis", "Regulated Necrosis"] },
                      "protein_loc": { name: "Protein Localization", children: ["Peroxisomal Membrane Protein Import", "Tail-Anchored Protein ER Insertion", "Mitochondrial Protein Import", "Peroxisomal Protein Import"] },
                      "reproduction": { name: "Reproduction", children: ["Fertilization", "Meiosis", "Primordial Germ Cell Specification"] },
                      "sensory": { name: "Sensory Perception", children: ["Olfactory Signaling", "Taste Perception", "Sound Processing", "Visual Phototransduction"] },
                      "signal": { name: "Signal Transduction", children: ["Death Receptor Signaling", "Integrin Signaling", "Second Messenger Signaling", "MAPK Family Cascades", "mTOR Signalling", "Erythropoietin Signaling", "GPCR Signaling", "Hedgehog Signaling", "Hippo Signaling", "Leptin Signaling", "Non-Receptor Tyrosine Kinases", "Notch Signaling", "Nuclear Receptor Signaling", "Receptor Tyrosine Kinases", "Rho GTPases & RhoBTB3", "TGF-beta Family Signaling", "Wnt Signaling"] },
                      "transport": { name: "Small Molecule Transport", children: ["ABC-Family Transport", "Aquaporin Transport", "Glycosphingolipid Transport", "Intracellular O\\u2082 Transport", "Ion Channel Transport", "Iron Uptake & Transport", "Misc. Transport Events", "Mitochondrial Ca\\u00b2\\u207a Transport", "O\\u2082/CO\\u2082 Exchange in Erythrocytes", "Lipoprotein Assembly & Clearance", "SLC-Mediated Transport"] },
                      "vesicle": { name: "Vesicle-Mediated Transport", children: ["Scavenger Receptor Ligand Binding", "Membrane Trafficking"] }
                    };

                    var expandEl = document.getElementById("sp-expand");
                    var activeNode = null;

                    document.getElementById("sp-grid").addEventListener("click", function(e) {
                      var node = e.target.closest(".sp-node");
                      if (!node) return;
                      var sp = node.getAttribute("data-sp");
                      var info = data[sp];
                      if (!info) return;

                      // Toggle off if clicking same node
                      if (activeNode === node) {
                        node.classList.remove("active");
                        expandEl.classList.remove("open");
                        activeNode = null;
                        return;
                      }

                      // Deactivate previous
                      if (activeNode) activeNode.classList.remove("active");
                      node.classList.add("active");
                      activeNode = node;

                      // Build expansion panel
                      var childrenHtml = info.children.map(function(c) {
                        return "<span class=\\"sp-child\\">" + c + "</span>";
                      }).join("");

                      expandEl.innerHTML =
                        "<div class=\\"sp-expand-inner\\">" +
                          "<div class=\\"sp-expand-header\\">" +
                            "<div><span class=\\"sp-expand-title\\">" + info.name + "</span> " +
                            "<span class=\\"sp-expand-badge\\">Tier 1 \\u2192 " + info.children.length + " Tier 2 sub-pathways</span></div>" +
                            "<button class=\\"sp-expand-close\\" onclick=\\"document.getElementById(\'sp-expand\').classList.remove(\'open\'); document.querySelector(\'.sp-node.active\').classList.remove(\'active\');\\">&times;</button>" +
                          "</div>" +
                          "<div class=\\"sp-children\\">" + childrenHtml + "</div>" +
                        "</div>";

                      // Trigger open animation
                      expandEl.classList.remove("open");
                      void expandEl.offsetWidth; // force reflow
                      expandEl.classList.add("open");

                      // Scroll expansion into view
                      setTimeout(function() { expandEl.scrollIntoView({ behavior: "smooth", block: "nearest" }); }, 100);
                    });
                  })();
                '))
          )  # close z-index div
        ),  # close constellation dark section

        div(style = "height: 64px;"),

        # ── SECTION 4: CTA ──
        div(class = "reveal", style = "text-align: center; padding: 48px 20px; background: #ffffff; border-radius: 20px; border: 1px solid #e2e8f0;",
          h3(style = "color: #0f172a; font-size: 24px; font-weight: 800; letter-spacing: -0.03em; margin: 0 0 12px;", "Your data has a story. Let's find it."),
          p(style = "color: #64748b; font-size: 15px; margin: 0 0 24px; max-width: 480px; margin-left: auto; margin-right: auto;",
            "Upload your differential expression results and discover the biological themes driving your transcriptomic changes."),
          tags$a(href = "#", onclick = "switchToTab('upload'); return false;",
            class = "btn",
            style = "background: #2563eb; color: #fff; padding: 14px 32px; border-radius: 9999px; font-size: 15px; font-weight: 600; text-decoration: none; transition: all 0.2s ease; box-shadow: 0 0 20px rgba(37,99,235,0.2);",
            icon("play"), " Get Started")
        ),

        div(style = "height: 48px;"),

        # ── SECTION 5: Methodology & Credits ──
        div(
          class = "reveal",
          style = "display: flex; gap: 24px; flex-wrap: wrap;",

          # ── Left column: Methodology ──
          div(style = "flex: 2; min-width: 420px;",
            div(class = "methodology-card",
              div(style = "display: flex; align-items: center; gap: 10px; margin-bottom: 24px; padding-bottom: 16px; border-bottom: 1px solid #e2e8f0;",
                icon("calculator", style = "color: #2563eb; font-size: 18px;"),
                h3(style = "color: #0f172a; font-size: 20px; font-weight: 700; letter-spacing: -0.02em; margin: 0;", "Methodology")
              ),

              div(class = "section-header", icon("chart-line"), "Gene Ratio Calculations"),
              p(style = "color: #64748b; font-size: 14px;", "For each pathway, the following metrics are calculated:"),

              h5(icon("arrow-up", style = "color: #e11d48;"), " 1. Upregulated Gene Ratio (GR-UP)"),
              div(class = "equation-box",
                  span(class = "equation-label", "Eq. 1"),
                  HTML("GR-UP<sub>X</sub> = n<sub>&uarr;</sub> / n<sub>X</sub>")
              ),

              h5(icon("arrow-down", style = "color: #6366f1;"), " 2. Downregulated Gene Ratio (GR-DOWN)"),
              div(class = "equation-box",
                  span(class = "equation-label", "Eq. 2"),
                  HTML("GR-DOWN<sub>X</sub> = &minus;n<sub>&darr;</sub> / n<sub>X</sub>")
              ),
              p(style = "font-size: 12px; color: #64748b; margin-top: -4px;",
                HTML("n<sub>&uarr;</sub>, n<sub>&darr;</sub> = upregulated and downregulated DE genes in X; n<sub>X</sub> = pathway size")),

              h5(icon("equals", style = "color: #0f172a;"), " 3. Net Gene Ratio (GR)"),
              div(class = "equation-box",
                  span(class = "equation-label", "Eq. 3"),
                  HTML("GR<sub>X</sub> = GR-UP<sub>X</sub> + GR-DOWN<sub>X</sub>")
              ),

              h5(icon("divide", style = "color: #0f172a;"), " 4. Mean Gene Ratio (MGR)"),
              p(style = "color: #64748b; font-size: 14px;", "For super-pathways or sub-pathways (aggregated):"),
              div(class = "equation-box",
                  span(class = "equation-label", "Eq. 4"),
                  HTML("MGR<sub>X</sub> = (1/n) &Sigma;<sub>j=1</sub><sup>n</sup> GR<sub>Y<sub>j</sub></sub> &nbsp;&nbsp; {Y<sub>1</sub>, ..., Y<sub>n</sub>} &sub; X")
              ),

              h5(icon("plus", style = "color: #0f172a;"), " 5. Sum of Gene Ratios (SGR)"),
              div(class = "equation-box",
                  span(class = "equation-label", "Eq. 5"),
                  HTML("SGR<sub>X</sub> = &Sigma;<sub>j=1</sub><sup>n</sup> GR<sub>Y<sub>j</sub></sub> &nbsp;&nbsp; {Y<sub>1</sub>, ..., Y<sub>n</sub>} &sub; X")
              ),

              div(class = "section-header", icon("arrows-alt-h"), "Pathway Change Metrics"),
              p(style = "color: #64748b; font-size: 14px;", "Plotted on the Pathway Change scatter:"),

              h5(icon("ruler-horizontal", style = "color: #0f172a;"), " 6. Range of Change (AGR)"),
              div(class = "equation-box",
                  span(class = "equation-label", "Eq. 6"),
                  HTML("AGR<sub>X</sub> = GR-UP<sub>X</sub> + |GR-DOWN<sub>X</sub>|")
              ),
              p(style = "font-size: 12px; color: #64748b; margin-top: -4px;",
                "Total fraction of pathway genes that are DE, regardless of direction (X-axis)."),

              h5(icon("weight-hanging", style = "color: #0f172a;"), " 7. Magnitude of Change (AFC)"),
              div(class = "equation-box",
                  span(class = "equation-label", "Eq. 7"),
                  HTML("AFC<sub>X</sub> = (1/n<sub>DE</sub>) &Sigma;<sub>i=1</sub><sup>n<sub>DE</sub></sup> |log<sub>2</sub>FC<sub>i</sub>|")
              ),
              p(style = "font-size: 12px; color: #64748b; margin-top: -4px;",
                HTML("Mean absolute log<sub>2</sub> fold-change of the n<sub>DE</sub> differentially expressed genes in pathway X (Y-axis).")),

              h5(icon("star", style = "color: #0f172a;"), " 8. Pathway Impact Score (PIS)"),
              div(class = "equation-box",
                  span(class = "equation-label", "Eq. 8"),
                  HTML("PIS<sub>X</sub> = AGR<sub>X</sub> &times; AFC<sub>X</sub>")
              ),
              p(style = "font-size: 12px; color: #64748b; margin-top: -4px;",
                "Composite score ranking pathways by both breadth and intensity of change."),

              div(class = "section-header", icon("filter"), "3-Stage Enrichment Pipeline"),
              p(style = "color: #64748b; font-size: 14px;", "Pathways pass through three progressive filters:"),

              # Stage 1
              div(style = "background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 14px 16px; margin-bottom: 10px;",
                div(style = "display: flex; align-items: center; gap: 8px; margin-bottom: 6px;",
                  span(style = "background: #2563eb; color: #fff; font-size: 10px; font-weight: 700; padding: 2px 8px; border-radius: 6px;", "STAGE 1"),
                  span(style = "font-size: 13px; font-weight: 600; color: #0f172a;", "QC Cutoff")
                ),
                p(style = "font-size: 12px; color: #64748b; margin: 0;",
                  "Pathway size \u2265 10 genes AND \u2265 2 DE genes. Fixed, non-adjustable gate.")
              ),

              # Stage 2
              div(style = "background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 14px 16px; margin-bottom: 10px;",
                div(style = "display: flex; align-items: center; gap: 8px; margin-bottom: 6px;",
                  span(style = "background: #2563eb; color: #fff; font-size: 10px; font-weight: 700; padding: 2px 8px; border-radius: 6px;", "STAGE 2"),
                  span(style = "font-size: 13px; font-weight: 600; color: #0f172a;", "Enrichment Cutoff")
                ),
                p(style = "font-size: 12px; color: #64748b; margin: 0;",
                  "AGR \u2265 0.2 AND AFC \u2265 0.5 (defaults, adjustable in Expert Settings).")
              ),

              # Stage 3
              div(style = "background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 14px 16px; margin-bottom: 16px;",
                div(style = "display: flex; align-items: center; gap: 8px; margin-bottom: 6px;",
                  span(style = "background: #2563eb; color: #fff; font-size: 10px; font-weight: 700; padding: 2px 8px; border-radius: 6px;", "STAGE 3"),
                  span(style = "font-size: 13px; font-weight: 600; color: #0f172a;", "Pathway Prioritization")
                ),
                p(style = "font-size: 12px; color: #64748b; margin: 0;",
                  "AGR AND AFC above the Nth percentile (default: 75th). Adjustable via slider.")
              ),

              div(class = "section-header", icon("database"), "Data Source"),
              p(style = "color: #64748b; font-size: 14px;",
                "Pathway annotations from the ",
                tags$a(href = "https://reactome.org", "Reactome Pathway Database", target = "_blank",
                       style = "color: #2563eb; font-weight: 600;"),
                " (current version: 95). ",
                tags$a(href = "https://reactome.org/PathwayBrowser/#/", "Explore Reactome",
                       target = "_blank", style = "color: #2563eb;"))
            )
          ),

          # ── Right column: Developer info + Citation ──
          div(style = "flex: 1; min-width: 280px;",
            div(class = "methodology-card",
              div(style = "display: flex; align-items: center; gap: 10px; margin-bottom: 20px; padding-bottom: 16px; border-bottom: 1px solid #e2e8f0;",
                icon("university", style = "color: #2563eb; font-size: 18px;"),
                h3(style = "color: #0f172a; font-size: 20px; font-weight: 700; letter-spacing: -0.02em; margin: 0;", "Developed at")
              ),
              p(style = "margin: 0 0 4px;",
                tags$a(href = "https://www.cvrc.virginia.edu/Owens/",
                       "Gary K. Owens Laboratory", target = "_blank",
                       style = "font-size: 15px; font-weight: 600; color: #0f172a; text-decoration: none;")
              ),
              p(style = "color: #64748b; font-size: 13px; margin: 0 0 2px;", "Robert M. Berne Cardiovascular Research Center"),
              p(style = "color: #64748b; font-size: 13px; margin: 0 0 20px;", "University of Virginia"),

              div(style = "border-top: 1px solid #e2e8f0; padding-top: 16px; margin-bottom: 16px;",
                h4(style = "color: #0f172a; font-size: 14px; font-weight: 600; margin: 0 0 12px;", icon("users", style = "color: #2563eb;"), " Lead Developers"),
                div(style = "margin-bottom: 14px;",
                    p(style = "margin: 0 0 4px; font-weight: 600; color: #0f172a; font-size: 14px;", "Anita Salamon, PhD"),
                    p(style = "font-size: 13px; margin: 0; line-height: 1.8;",
                      tags$a(href = "mailto:as3gd@virginia.edu", style = "color: #64748b; text-decoration: none;", icon("envelope", style = "color: #94a3b8; width: 14px;"), " as3gd@virginia.edu"),
                      tags$br(),
                      tags$a(href = "https://scholar.google.com/citations?user=5SLvIw0AAAAJ&hl=en&inst=13751854044476728232",
                             target = "_blank", style = "color: #64748b; text-decoration: none;", icon("graduation-cap", style = "color: #94a3b8; width: 14px;"), " Google Scholar"))
                ),
                div(style = "margin-bottom: 0;",
                    p(style = "margin: 0 0 4px; font-weight: 600; color: #0f172a; font-size: 14px;", "Vlad Serbulea, PhD"),
                    p(style = "font-size: 13px; margin: 0; line-height: 1.8;",
                      tags$a(href = "mailto:vs9ck@virginia.edu", style = "color: #64748b; text-decoration: none;", icon("envelope", style = "color: #94a3b8; width: 14px;"), " vs9ck@virginia.edu"),
                      tags$br(),
                      tags$a(href = "https://scholar.google.com/citations?user=Jb7HzpMAAAAJ&hl=en&inst=13751854044476728232",
                             target = "_blank", style = "color: #64748b; text-decoration: none;", icon("graduation-cap", style = "color: #94a3b8; width: 14px;"), " Google Scholar"))
                )
              )
            ),

            # Citation card
            div(class = "methodology-card", style = "margin-top: 16px;",
              div(style = "display: flex; align-items: center; gap: 10px; margin-bottom: 12px;",
                icon("quote-left", style = "color: #2563eb; font-size: 16px;"),
                h4(style = "color: #0f172a; font-size: 16px; font-weight: 600; margin: 0;", "Citation")
              ),
              p(style = "color: #64748b; font-size: 13px; margin: 0 0 8px;", "If you use this tool in your research, please cite:"),
              p(style = "color: #94a3b8; font-size: 13px; font-style: italic; margin: 0;", "[Citation information will be added upon publication]")
            )
          )
        )
      ),

      # ============================================================
      # Tab 1: Upload & Analyze
      # ============================================================
      tabItem(
        tabName = "upload",

        # Success banner (hidden until analysis completes, shown via JS)
        div(
          id = "upload-success-banner",
          style = "display: none;",
          div(
            style = "background: linear-gradient(135deg, #0f172a 0%, #1e3a5f 100%); border-radius: 16px; padding: 32px 36px; margin-bottom: 24px; color: #fff; position: relative;",
            # Species / Version / Date badges (top-right)
            uiOutput("success_meta_badges"),
            div(style = "display: flex; align-items: center; gap: 12px; margin-bottom: 16px;",
              icon("check-circle", style = "font-size: 28px; color: #34d399;"),
              h3(style = "margin: 0; font-weight: 700; font-size: 22px; color: #fff;", "Analysis Complete")
            ),
            uiOutput("success_group_summary"),
            tags$a(
              href = "#", onclick = "switchToTab('afc_scatter'); return false;",
              style = "display: flex; align-items: center; justify-content: center; gap: 10px; background: #2563eb; color: #fff; padding: 10px 0; border-radius: 10px; font-size: 14px; font-weight: 600; text-decoration: none; transition: background 0.15s; width: 100%; margin-top: 20px;",
              icon("chart-area"), "Explore Changed Pathways", icon("arrow-right", style = "margin-left: 4px;")
            )
          )
        ),

        # Page header
        fluidRow(
          column(
            width = 12,
            div(
              style = "margin-bottom: 24px;",
              h3(style = "font-weight: 700; color: #0f172a; letter-spacing: -0.02em; margin-bottom: 4px;",
                 icon("cloud-upload-alt", style = "color: #0f172a; margin-right: 8px;"),
                 "Upload & Analyze"),
              p(style = "color: #64748b; font-size: 14px; margin: 0;",
                "Upload results from differential expression analysis (DESeq2, limma, edgeR, Seurat, etc.) to map genes onto Reactome pathway hierarchies.")
            )
          )
        ),

        fluidRow(
          # Left: Upload + Run
          box(
            title = span(icon("file-csv"), " Upload DE Results"),
            width = 5,

            fileInput(
              "de_files",
              "Add file(s):",
              multiple = TRUE,
              accept = c(".csv", ".xlsx", ".xls", ".txt", ".tsv"),
              placeholder = "CSV, Excel, or TSV"
            ),

            hr(),

            # Default settings for new uploads
            p(style = "color: #94a3b8; font-size: 11px; font-weight: 500; text-transform: uppercase; letter-spacing: 0.05em; margin-bottom: 6px;",
              "Defaults for new uploads"),
            fluidRow(
              column(width = 6,
                selectInput(
                  "species",
                  label = span(icon("paw"), " Species:"),
                  choices = c("Mouse" = "mouse", "Human" = "human"),
                  selected = "mouse"
                )
              ),
              column(width = 6,
                selectInput(
                  "reactome_version",
                  label = span(icon("database"), " Reactome Version:"),
                  choices = c("V95 (Current)" = "V95", "V94" = "V94", "V93" = "V93", "V92" = "V92", "V91" = "V91"),
                  selected = "V95"
                )
              )
            ),

            tags$details(
              style = "margin-bottom: 14px;",
              tags$summary(
                style = "color: #64748b; font-size: 12px; font-weight: 500; cursor: pointer; margin-bottom: 10px;",
                icon("sliders-h"), " Advanced Settings"
              ),
              fluidRow(
                column(width = 12,
                  numericInput("padj_threshold", label = "Adj. P-value threshold:",
                               value = 0.05, min = 0.001, max = 0.1, step = 0.01),
                  tags$p(style = "color: #94a3b8; font-size: 11px; margin: 8px 0 4px;",
                    icon("shield-alt"), " Quality gate (fixed): pathway size ", HTML("&ge;"), " 10 genes, DE genes ", HTML("&ge;"), " 2"),
                  tags$p(style = "color: #94a3b8; font-size: 11px; margin: 0;",
                    icon("filter"), " Enrichment cutoff (default): AGR ", HTML("&ge;"), " 0.2, AFC ", HTML("&ge;"), " 0.5")
                )
              ),
              tags$details(
                style = "margin-top: 8px;",
                tags$summary(
                  style = "color: #94a3b8; font-size: 11px; cursor: pointer;",
                  icon("flask"), " Expert Settings"
                ),
                fluidRow(
                  column(width = 6,
                    numericInput("expert_agr_floor", label = "AGR Floor:",
                                 value = 0.2, min = 0, max = 1, step = 0.05)
                  ),
                  column(width = 6,
                    numericInput("expert_afc_floor", label = "AFC Floor:",
                                 value = 0.5, min = 0, max = 5, step = 0.1)
                  )
                )
              )
            ),

            actionButton(
              "run_all_pending",
              "Run All Pending",
              icon = icon("play"),
              class = "btn-success btn-lg",
              style = "width: 100%;"
            ),

            hr(),

            # File queue
            uiOutput("file_queue_ui")
          ),

          # Right: File format reference (collapsible)
          column(
            width = 7,
            div(
              style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 10px; padding: 0; margin-bottom: 20px;",
              tags$details(
                id = "file-format-details",
                open = NA,
                style = "padding: 0;",
                tags$summary(
                  style = "padding: 16px 20px; font-weight: 600; color: #0f172a; font-size: 14px; cursor: pointer; list-style: none; display: flex; align-items: center; gap: 8px;",
                  icon("table", style = "color: #64748b;"),
                  "Expected File Format",
                  span(style = "margin-left: auto; color: #94a3b8; font-size: 11px; font-weight: 400;", "click to expand")
                ),
                div(
                  style = "padding: 0 20px 20px;",
                  p(style = "color: #64748b; font-size: 13px; margin-bottom: 14px;",
                    "Your file should be the output of a differential expression tool. Each row is a gene, with columns for gene name, fold change, and significance."),

                  # Example table
                  div(
                    style = "overflow-x: auto; margin-bottom: 16px;",
                    HTML('
                      <table style="width: 100%; border-collapse: collapse; font-size: 12.5px; font-family: JetBrains Mono, monospace;">
                        <thead>
                          <tr style="border-bottom: 2px solid #e2e8f0;">
                            <th style="padding: 8px 12px; text-align: left; color: #0f172a; font-weight: 600;">gene</th>
                            <th style="padding: 8px 12px; text-align: right; color: #0f172a; font-weight: 600;">log2FC</th>
                            <th style="padding: 8px 12px; text-align: right; color: #0f172a; font-weight: 600;">padj</th>
                          </tr>
                        </thead>
                        <tbody>
                          <tr style="border-bottom: 1px solid #f1f5f9;">
                            <td style="padding: 7px 12px; color: #0f172a;">Acta2</td>
                            <td style="padding: 7px 12px; text-align: right; color: #e11d48;">2.45</td>
                            <td style="padding: 7px 12px; text-align: right; color: #64748b;">0.0003</td>
                          </tr>
                          <tr style="border-bottom: 1px solid #f1f5f9;">
                            <td style="padding: 7px 12px; color: #0f172a;">Myh11</td>
                            <td style="padding: 7px 12px; text-align: right; color: #6366f1;">-1.82</td>
                            <td style="padding: 7px 12px; text-align: right; color: #64748b;">0.0120</td>
                          </tr>
                          <tr style="border-bottom: 1px solid #f1f5f9;">
                            <td style="padding: 7px 12px; color: #0f172a;">Fn1</td>
                            <td style="padding: 7px 12px; text-align: right; color: #e11d48;">3.10</td>
                            <td style="padding: 7px 12px; text-align: right; color: #64748b;">0.0001</td>
                          </tr>
                          <tr>
                            <td style="padding: 7px 12px; color: #0f172a;">Lgals3</td>
                            <td style="padding: 7px 12px; text-align: right; color: #e11d48;">1.67</td>
                            <td style="padding: 7px 12px; text-align: right; color: #64748b;">0.0410</td>
                          </tr>
                        </tbody>
                      </table>
                    ')
                  ),

                  # Accepted column names
                  div(
                    style = "background: #f8fafc; border-radius: 8px; padding: 14px 16px;",
                    p(style = "font-weight: 600; color: #0f172a; font-size: 12px; margin-bottom: 8px;",
                      icon("check-circle", style = "color: #059669; margin-right: 4px;"),
                      "Accepted column names (auto-detected)"),
                    fluidRow(
                      column(width = 4,
                        p(style = "font-size: 10px; color: #64748b; text-transform: uppercase; letter-spacing: 0.05em; margin-bottom: 2px; font-weight: 600;", "Gene"),
                        p(style = "font-size: 11px; color: #475569; font-family: 'JetBrains Mono', monospace; line-height: 1.7; margin: 0;",
                          "gene, symbol, gene_symbol, Gene, SYMBOL, mgi_symbol, gene_name")
                      ),
                      column(width = 4,
                        p(style = "font-size: 10px; color: #64748b; text-transform: uppercase; letter-spacing: 0.05em; margin-bottom: 2px; font-weight: 600;", "Log2 Fold Change"),
                        p(style = "font-size: 11px; color: #475569; font-family: 'JetBrains Mono', monospace; line-height: 1.7; margin: 0;",
                          "log2FC, log2FoldChange, avg_log2FC, logFC, FC*")
                      ),
                      column(width = 4,
                        p(style = "font-size: 10px; color: #64748b; text-transform: uppercase; letter-spacing: 0.05em; margin-bottom: 2px; font-weight: 600;", "Adjusted P-value"),
                        p(style = "font-size: 11px; color: #475569; font-family: 'JetBrains Mono', monospace; line-height: 1.7; margin: 0;",
                          "padj, p_val_adj, FDR, adj.P.Val, qvalue, p.adjust")
                      )
                    )
                  ),

                  div(
                    style = "margin-top: 12px; background: #f8fafc; border-left: 3px solid #0f172a; padding: 10px 14px; border-radius: 0 8px 8px 0;",
                    p(style = "color: #475569; font-size: 12px; margin: 0;",
                      icon("info-circle", style = "color: #0f172a; margin-right: 4px;"),
                      "Positive log2FC = upregulated, negative = downregulated. ",
                      "Adjusted p-value column is required \u2014 genes are filtered by padj < 0.05."),
                    p(style = "color: #64748b; font-size: 11px; margin: 4px 0 0 0; font-style: italic;",
                      "*FC and foldchange columns are automatically converted to log2 scale.")
                  )
                )
              )
            ),

            # Analysis log (inline, no box wrapper)
            div(
              id = "analysis-log-section",
              style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 10px; padding: 20px; margin-bottom: 20px;",
              div(
                style = "display: flex; align-items: center; gap: 8px; margin-bottom: 12px;",
                icon("terminal", style = "color: #64748b;"),
                span(style = "font-weight: 600; color: #0f172a; font-size: 14px;", "Analysis Log")
              ),
              uiOutput("analysis_log")
            )
          )
        ),

        # Preview
        fluidRow(
          box(
            title = span(icon("eye"), " File Preview"),
            width = 12,
            collapsible = TRUE,
            collapsed = TRUE,

            DT::dataTableOutput("uploaded_preview")
          )
        )
      ),

      # ============================================================
      # Tab 2: Pathway Change (AFC Scatter)
      # ============================================================
      tabItem(
        tabName = "afc_scatter",

        # Message shown before analysis
        conditionalPanel(
          condition = "!output.analysis_done",
          div(style = "text-align: center; padding: 60px 20px;",
            icon("crosshairs", style = "font-size: 48px; color: #cbd5e1; margin-bottom: 16px;"),
            h3(style = "color: #0f172a; font-weight: 700; margin-bottom: 8px;", "No Results Yet"),
            p(style = "color: #64748b; font-size: 14px; max-width: 400px; margin: 0 auto 24px;",
              "Run an analysis first to view the Pathway Change overview."),
            tags$a(href = "#", onclick = "switchToTab('upload'); return false;",
              class = "btn btn-success", icon("arrow-left"), " Go to Upload & Analyze")
          )
        ),

        conditionalPanel(
          condition = "output.analysis_done",

          tabsetPanel(
            id = "afc_subtabs",
            type = "pills",

            tabPanel(
              title = "Pathway Change",
              icon = icon("crosshairs"),

          # --- Toolbar row: group + prioritization ---
          div(class = "afc-toolbar",
            div(style = "min-width: 180px;",
              tags$label("Group", class = "afc-toolbar-label"),
              selectInput("afc_group", NULL, choices = NULL, width = "100%")
            ),
            div(class = "afc-toolbar-sep"),
            div(style = "min-width: 220px;",
              tags$label("Prioritization", class = "afc-toolbar-label"),
              sliderInput("afc_percentile", NULL,
                          min = 0, max = 95, value = 75, step = 5,
                          post = "th %ile")
            ),
            div(class = "afc-toolbar-sep"),
            # Live counts badge
            div(class = "afc-counts-badge",
              uiOutput("afc_stage_counts_ui")
            ),
            div(class = "afc-toolbar-actions",
              checkboxInput("afc_show_centroids", "Centroids", value = FALSE),
              div(class = "afc-toolbar-sep"),
              tags$button(
                id = "afc_toggle_colors",
                class = "btn btn-default btn-sm",
                onclick = "colorPanelToggle('afc')",
                icon("palette"), " Colors"
              ),
              downloadButton("download_afc_scatter", "",
                            class = "btn-default btn-sm", icon = icon("image")),
              downloadButton("download_afc_selected_csv", "",
                            class = "btn-default btn-sm", icon = icon("file-csv"))
            )
          ),




          # --- Color customization panel (hidden by default) ---
          div(id = "afc_color_panel", class = "afc-color-panel-wrap",
              style = "display:none;",

              # Mode toggle: Palette / Highlight / Custom
              div(class = "afc-color-mode-toggle",
                tags$button(id = "afc_mode_palette", class = "afc-mode-btn afc-mode-active action-button",
                  onclick = "colorPanelSwitch('afc','palette')", "Palette"),
                tags$button(id = "afc_mode_highlight", class = "afc-mode-btn action-button",
                  onclick = "colorPanelSwitch('afc','highlight')", "Highlight"),
                tags$button(id = "afc_mode_custom", class = "afc-mode-btn action-button",
                  onclick = "colorPanelSwitch('afc','custom')", "Custom")
              ),

              # Palette mode section
              div(id = "afc_palette_section", class = "afc-palette-section",
                div(class = "afc-palette-row",
                  tags$button(id = "afc_swatch_Set2", class = "afc-palette-swatch active action-button",
                    div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set2")),
                  tags$button(id = "afc_swatch_Paired", class = "afc-palette-swatch action-button",
                    div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Paired")),
                  tags$button(id = "afc_swatch_Dark2", class = "afc-palette-swatch action-button",
                    div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Dark2")),
                  tags$button(id = "afc_swatch_Set1", class = "afc-palette-swatch action-button",
                    div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set1")),
                  tags$button(id = "afc_swatch_Set3", class = "afc-palette-swatch action-button",
                    div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set3")),
                  tags$button(id = "afc_swatch_Pastel1", class = "afc-palette-swatch action-button",
                    div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Pastel1"))
                )
              ),

              # Highlight mode section (hidden by default)
              div(id = "afc_highlight_section", class = "afc-highlight-section",
                div(class = "afc-highlight-row",
                  tags$label("Base color:"),
                  colourpicker::colourInput("afc_base_color", NULL, value = "#cbd5e1",
                    showColour = "background", palette = "limited"),
                  tags$label("Highlight:"),
                  selectInput("afc_highlight_sp", NULL, choices = NULL, width = "180px"),
                  tags$label("Color:"),
                  colourpicker::colourInput("afc_highlight_color", NULL, value = "#2563eb",
                    showColour = "background", palette = "limited"),
                  tags$label("Opacity:"),
                  sliderInput("afc_highlight_opacity", NULL, min = 10, max = 100, value = 30, step = 5, post = "%", width = "120px")
                )
              ),

              # Custom mode section (hidden by default)
              div(id = "afc_custom_section", class = "afc-custom-section",
                uiOutput("afc_custom_colors_ui"),
                div(class = "afc-custom-actions",
                  actionButton("afc_apply_custom", "Apply", class = "btn-primary btn-sm"),
                  actionButton("afc_reset_custom", "Reset", class = "btn-warning btn-sm")
                )
              )
          ),

          # --- Scatter plot ---
          plotlyOutput("afc_scatter_plot", height = "700px"),

          div(class = "afc-plot-footnote",
            icon("info-circle", style = "opacity: 0.5;"),
            " Each point is a pathway. X = total fraction of DE genes (AGR). Y = mean absolute log2FC (AFC). See Methodology (Eq. 6\u20138). Size = DE gene count. ",
            span(style = "color: #94a3b8;", "Solid lines = enrichment cutoff. Dashed lines = percentile cutoffs."),
            tags$br(),
            icon("mouse-pointer", style = "opacity: 0.5; margin-top: 4px;"),
            span(style = "color: #64748b;", " Click any pathway dot to view its detailed gene-level breakdown in the Pathway & Gene Browser.")
          ),

          # --- Explore Selected (below plot, visible when selection active) ---
          div(id = "afc_plot_actions", class = "afc-explore-bar", style = "display:none;",
            tags$button(
              id = "afc_explore_selected",
              class = "afc-explore-btn action-button",
              icon("microscope"),
              "Explore",
              span(id = "afc_action_count", class = "afc-explore-count"),
              "Selected Pathways",
              icon("arrow-right", style = "margin-left: 4px; opacity: 0.7;")
            )
          ),

          # Prioritized Pathways Table
          div(style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 20px; margin-top: 16px;",
            div(style = "display: flex; align-items: center; justify-content: space-between; margin-bottom: 12px;",
              div(style = "display: flex; align-items: center; gap: 8px;",
                icon("table", style = "color: #2563eb; font-size: 14px;"),
                span(style = "font-size: 15px; font-weight: 600; color: #0f172a;", "Prioritized Pathways")
              ),
              span(style = "font-size: 11px; color: #94a3b8;", "Pathways passing all three filter stages")
            ),
            DT::dataTableOutput("afc_selected_table")
          )

            ), # end tabPanel("Pathway Change")

            tabPanel(
              title = "Pathway & Gene Browser",
              icon = icon("microscope"),

              # --- Pathway Browser ---
              div(style = "padding: 0 4px;",

                # Search — Spotlight-style hero element
                div(class = "pb-search-bar",
                  div(class = "pb-search-input-wrap",
                    icon("search", style = "position: absolute; left: 16px; top: 50%; transform: translateY(-50%); color: #94a3b8; font-size: 15px; pointer-events: none;"),
                    tags$input(
                      id = "pb_gene_search",
                      type = "text",
                      class = "pb-search-input",
                      placeholder = "Search genes or pathways..."
                    ),
                    tags$button(
                      id = "pb_search_clear",
                      class = "pb-search-clear-btn",
                      style = "display:none;",
                      icon("times")
                    )
                  ),
                  div(id = "pb_search_results", class = "pb-search-results", style = "display:none;"),
                  # Inline stats
                  div(class = "pb-stats-bar",
                    span(id = "pb_stat_p1", class = "pb-stat"),
                    span(id = "pb_stat_c1", class = "pb-stat"),
                    span(id = "pb_stat_call", class = "pb-stat"),
                    span(id = "pb_stat_genes", class = "pb-stat")
                  )
                ),

                # Controls row — enrichment + filter, compact inline
                div(style = "display: flex; align-items: center; gap: 12px; flex-wrap: wrap; margin-bottom: 12px;",
                  # Enrichment overlay controls (hidden until analysis runs)
                  div(
                    id = "pb_enrichment_controls",
                    class = "pb-enrichment-controls",
                    style = "display:none;",
                    tags$label(class = "pb-enrichment-label", "Enrichment:"),
                    tags$select(
                      id = "pb_enrichment_group",
                      class = "pb-enrichment-select"
                    )
                  ),

                  # Selected pathways filter (hidden until scatter selection)
                  div(
                    id = "pb_selected_filter_bar",
                    class = "pb-selected-filter-wrap",
                    style = "display:none;",
                    span(id = "pb_selected_filter_badge", class = "pb-selected-filter-badge", "0"),
                    span(class = "pb-selected-filter-label", "from scatter"),
                    tags$label(
                      tags$input(id = "pb_selected_filter_toggle", type = "checkbox"),
                      "Filter"
                    ),
                    tags$button(id = "pb_selected_filter_show", class = "pb-selected-filter-show",
                      onclick = "var s=document.getElementById('pb_sel_summary');if(s){var v=s.style.display!=='none';s.style.display=v?'none':'block';this.textContent=v?'Show':'Hide';}",
                      "Show"),
                    tags$button(id = "pb_selected_filter_clear", class = "pb-selected-filter-clear", icon("times"))
                  ),

                  # Collapse All / Expand All toggle
                  tags$button(
                    id = "pb_tree_toggle_all",
                    class = "btn btn-default btn-sm pb-tree-toggle-btn",
                    style = "margin-left: auto; display: flex; align-items: center; gap: 4px; font-size: 12px; padding: 4px 10px; border-radius: 6px; border: 1px solid #e2e8f0; background: #ffffff; color: #64748b; cursor: pointer;",
                    icon("compress-alt"),
                    span(id = "pb_tree_toggle_label", "Collapse All")
                  )
                ),

                # Selected pathways summary (grouped by super-pathway)
                div(id = "pb_sel_summary", class = "pb-sel-summary",
                    style = "display:none;"),

                # Side-by-side: tree + detail panel
                div(class = "pb-split-container",
                  # Left: Tree
                  div(class = "pb-split-left",
                    div(id = "pb_tree_container", class = "pb-tree-container")
                  ),
                  # Right: Detail panel
                  div(class = "pb-split-right",
                    div(
                      id = "pb_detail_panel",
                      class = "pb-detail",
                      style = "display: flex;",
                      # Empty state
                      div(id = "pb_detail_empty", class = "pb-detail-empty",
                        div(style = "margin-bottom: 20px;",
                          icon("sitemap", style = "font-size: 36px; color: #cbd5e1; margin-bottom: 12px;")
                        ),
                        div(class = "pb-empty-hierarchy",
                          div(class = "pb-empty-level pb-empty-level-1",
                            span(class = "pb-empty-block"), span("Super-Pathway")
                          ),
                          div(class = "pb-empty-level pb-empty-level-2",
                            span(style = "width: 16px;"),
                            span(class = "pb-empty-block"), span("Sub-Pathway")
                          ),
                          div(class = "pb-empty-level pb-empty-level-3",
                            span(style = "width: 32px;"),
                            span(class = "pb-empty-block"), span("Pathway")
                          )
                        ),
                        p(style = "font-weight: 600; font-size: 15px; color: #475569; margin: 16px 0 6px;",
                          "Select a pathway"),
                        p(style = "font-size: 13px; color: #94a3b8; max-width: 280px; line-height: 1.5;",
                          "Click any pathway in the tree to explore its genes, fold changes, and enrichment.")
                      ),
                      # Content (hidden by default)
                      div(id = "pb_detail_content", style = "display:none; flex-direction: column; flex: 1;",
                        div(class = "pb-detail-header",
                          span(id = "pb_detail_title", class = "pb-detail-title"),
                          span(id = "pb_detail_id", class = "pb-detail-id"),
                          tags$button(id = "pb_detail_save_png", class = "pb-detail-save-btn", style = "margin-left: auto; display: none;", title = "Save as PNG", icon("camera")),
                          tags$button(id = "pb_detail_close", class = "pb-detail-close", icon("times"))
                        ),
                        div(id = "pb_detail_path", class = "pb-detail-path"),
                        div(class = "pb-detail-gene-header",
                          span(id = "pb_detail_gene_count"),
                          span(id = "pb_detail_search_note", class = "pb-detail-search-note", style = "display:none;")
                        ),
                        div(id = "pb_detail_enrichment_info", class = "pb-detail-enrichment-info", style = "display:none;"),
                        div(id = "pb_detail_stage_indicator", class = "pb-stage-indicator", style = "display:none;"),
                        div(id = "pb_detail_genes", class = "pb-gene-list"),
                        div(id = "pb_detail_fc_chart", class = "pb-fc-chart", style = "display:none;"),
                        div(id = "pb_detail_gene_table", class = "pb-gene-table-wrap", style = "display:none;")
                      )
                    )
                  )
                )
              )

            ) # end tabPanel("Pathway & Gene Browser")

          ) # end tabsetPanel
        )
      ),

      # ============================================================
      # Tab 2b: Cross-Comparison
      # ============================================================
      tabItem(
        tabName = "cross_compare",

        # ── Header bar ──
        div(
          style = "margin-bottom: 18px;",
          div(
            style = "display: flex; align-items: center; gap: 12px;",
            tags$h2(style = "margin: 0; font-size: 22px; font-weight: 700; color: #0f172a;",
                    "Cross-Comparison"),
            tags$span(style = "background: #e2e8f0; color: #475569; font-size: 11px; font-weight: 600; padding: 2px 10px; border-radius: 9999px;",
                      "Step 2b")
          ),
          tags$p(style = "color: #64748b; font-size: 14px; margin-top: 4px;",
                 "Compare pathway metrics between two experimental groups")
        ),

        # ── Controls row ──
        fluidRow(
          column(3,
            selectInput("cc_group_x", "Group (X-axis)",
              choices = NULL, selected = NULL)
          ),
          column(1, style = "padding-top: 32px; text-align: center;",
            actionButton("cc_swap_groups", "",
              icon = icon("arrows-left-right"),
              class = "btn-sm",
              title = "Swap groups")
          ),
          column(3,
            selectInput("cc_group_y", "Group (Y-axis)",
              choices = NULL, selected = NULL)
          ),
          column(2,
            selectInput("cc_metric", "Metric",
              choices = c("AFC" = "afc", "AFC-UP" = "afc_up", "AFC-DOWN" = "afc_down",
                          "AGR" = "agr", "PIS" = "pis"),
              selected = "afc")
          ),
          column(2,
            selectInput("cc_color_by", "Color by",
              choices = c("Super-Pathway" = "super_pathway", "Quadrant" = "quadrant"),
              selected = "super_pathway")
          ),
          column(1, style = "padding-top: 26px;",
            downloadButton("cc_download_plot", "", class = "btn-sm",
              title = "Download plot")
          )
        ),

        # ── Main content: scatter + side panel ──
        fluidRow(
          column(9,
            div(
              style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 20px;",
              # Empty state (shown when <2 groups)
              conditionalPanel(
                condition = "output.cc_has_groups == false",
                div(class = "cc-empty-state",
                  icon("layer-group"),
                  tags$h3("Upload multiple groups"),
                  tags$p("Upload 2+ DE files to enable cross-comparison")
                )
              ),
              # Scatter plot (shown when >=2 groups)
              conditionalPanel(
                condition = "output.cc_has_groups == true",
                plotly::plotlyOutput("cc_scatter_plot", height = "580px")
              )
            )
          ),
          column(3,
            # ── SP filter dropdown ──
            div(
              style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 16px; margin-bottom: 12px;",
              selectInput("cc_sp_filter", NULL,
                choices = c("All Pathways" = ""), selected = "",
                width = "100%"),
              tags$p(style = "color: #94a3b8; font-size: 11px; margin: 4px 0 0;",
                     "Click a legend entry to filter")
            ),
            # ── Summary panel ──
            div(
              style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 16px;",
              tags$h4(style = "margin: 0 0 12px; font-size: 15px; font-weight: 600; color: #0f172a;",
                      "Summary"),
              uiOutput("cc_summary_stats")
            ),
            # ── Diverging bar chart ──
            div(
              style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 16px; margin-top: 12px;",
              tags$h4(style = "margin: 0 0 12px; font-size: 15px; font-weight: 600; color: #0f172a;",
                      "Top Differences"),
              plotly::plotlyOutput("cc_diff_bar", height = "300px")
            ),
            # ── CSV download ──
            div(
              style = "margin-top: 12px;",
              downloadButton("cc_download_csv", "Download CSV",
                class = "btn-sm", style = "width: 100%;")
            )
          )
        ),

        # ============================================================
        # Gene Concordance Section (below pathway-level scatter)
        # ============================================================
        conditionalPanel(
          condition = "output.cc_has_groups == true",
          div(class = "gc-section-divider",

            # Section header
            div(
              style = "display: flex; align-items: center; gap: 12px; margin-bottom: 16px;",
              tags$h3(style = "margin: 0; font-size: 18px; font-weight: 700; color: #0f172a;",
                      "Gene Concordance Analysis"),
              tags$span(style = "background: #e2e8f0; color: #475569; font-size: 11px; font-weight: 600; padding: 2px 10px; border-radius: 9999px;",
                        "Gene-Level"),
              tags$p(style = "color: #64748b; font-size: 13px; margin: 0; margin-left: auto;",
                     "GCS = (FC", tags$sub("G1"), " \u00d7 FC", tags$sub("G2"),
                     ") / (1 + |FC", tags$sub("G1"), " \u2212 FC", tags$sub("G2"), "|)")
            ),

            # Row 1: Top 10 lollipop + Concordance Summary
            fluidRow(
              column(9,
                div(class = "gc-card", style = "padding: 20px;",
                  tags$h4(style = "margin: 0 0 8px; font-size: 14px; font-weight: 600; color: #0f172a;",
                          "Top 10 Concordant & Discordant Pathways"),
                  plotly::plotlyOutput("cc_pgcs_lollipop", height = "420px")
                )
              ),
              column(3,
                div(class = "gc-card", style = "margin-bottom: 12px;",
                  tags$h4(style = "margin: 0 0 12px; font-size: 15px; font-weight: 600; color: #0f172a;",
                          "Concordance Summary"),
                  uiOutput("cc_gc_summary")
                ),
                div(class = "gc-card", style = "margin-bottom: 12px;",
                  selectInput("cc_gc_aggregation", "Aggregation",
                    choices = c("Mean" = "mean", "Median" = "median"),
                    selected = "mean", width = "100%")
                ),
                div(style = "margin-top: 12px; display: flex; flex-direction: column; gap: 6px;",
                  downloadButton("cc_gc_download_csv", "Download by Pathway",
                    class = "btn-sm", style = "width: 100%;"),
                  downloadButton("cc_gc_download_union", "Download All DE Genes (Union)",
                    class = "btn-sm", style = "width: 100%;")
                )
              )
            ),

            # Row 2: Super-Pathway Summary (full width)
            div(style = "margin-top: 20px;",
              div(class = "gc-card", style = "padding: 20px;",
                tags$h4(style = "margin: 0 0 12px; font-size: 14px; font-weight: 600; color: #0f172a;",
                        "Super-Pathway Summary"),
                uiOutput("cc_sp_concordance_summary")
              )
            ),

            # Row 3: SP lollipop drill-down
            div(style = "margin-top: 20px;",
              div(class = "gc-card", style = "padding: 20px;",
                div(style = "display: flex; align-items: center; gap: 12px; margin-bottom: 12px;",
                  tags$h4(style = "margin: 0; font-size: 14px; font-weight: 600; color: #0f172a;",
                          "Concordance by Super-Pathway"),
                  div(style = "margin-left: auto; min-width: 240px;",
                    selectInput("cc_gc_sp_filter", NULL,
                      choices = c("Select a super-pathway..." = ""),
                      selected = "", width = "100%")
                  )
                ),
                plotly::plotlyOutput("cc_sp_lollipop", height = "450px")
              )
            ),

            # Row 4: Pathway detail (appears after clicking a pathway dot)
            conditionalPanel(
              condition = "output.cc_gc_has_detail == true",
              div(style = "margin-top: 20px;",
                div(class = "gc-card", style = "padding: 20px;",
                  uiOutput("cc_gc_detail_header"),
                  fluidRow(
                    column(6,
                      plotly::plotlyOutput("cc_gc_fc_chart_g1", height = "400px")
                    ),
                    column(6,
                      plotly::plotlyOutput("cc_gc_fc_chart_g2", height = "400px")
                    )
                  )
                )
              )
            )
          )
        )
      ),

      # ============================================================
      # Tab 3: Heatmap
      # ============================================================
      # Level 1 Analysis Tab (Super-pathways)
      # ============================================================
      tabItem(
        tabName = "heatmap_level1",

        # Message shown before analysis
        conditionalPanel(
          condition = "!output.analysis_done",
          div(style = "text-align: center; padding: 60px 20px;",
            icon("layer-group", style = "font-size: 48px; color: #cbd5e1; margin-bottom: 16px;"),
            h3(style = "color: #0f172a; font-weight: 700; margin-bottom: 8px;", "No Results Yet"),
            p(style = "color: #64748b; font-size: 14px; max-width: 400px; margin: 0 auto 24px;",
              "Run an analysis first to explore super-pathway visualizations."),
            tags$a(href = "#", onclick = "switchToTab('upload'); return false;",
              class = "btn btn-success", icon("arrow-left"), " Go to Upload & Analyze")
          )
        ),

        conditionalPanel(
          condition = "output.analysis_done",

        # --- Toolbar: group + direction + settings/colors ---
        div(class = "afc-toolbar",
          div(style = "min-width: 180px;",
            tags$label("Group", class = "afc-toolbar-label"),
            selectInput("l1_group", NULL, choices = NULL, width = "100%")
          ),
          div(class = "afc-toolbar-sep"),
          div(style = "min-width: 160px;",
            tags$label("Direction", class = "afc-toolbar-label"),
            selectInput("l1_direction_filter", NULL,
                        choices = c("All" = "all", "UP only" = "up", "DOWN only" = "down"),
                        width = "100%")
          ),
          div(class = "afc-toolbar-actions",
            tags$button(
              class = "btn btn-default btn-sm",
              onclick = "var p = document.getElementById('l1_display_settings'); p.style.display = p.style.display === 'none' ? 'block' : 'none';",
              icon("cog")
            ),
            tags$button(
              class = "btn btn-default btn-sm",
              onclick = "colorPanelToggle('l1')",
              icon("palette"), " Colors"
            )
          )
        ),

        # --- L1 Color panel (hidden by default) ---
        div(id = "l1_color_panel", class = "afc-color-panel-wrap",
            style = "display:none;",
            div(class = "afc-color-mode-toggle",
              tags$button(id = "l1_mode_palette", class = "afc-mode-btn afc-mode-active action-button",
                onclick = "colorPanelSwitch('l1','palette')", "Palette"),
              tags$button(id = "l1_mode_highlight", class = "afc-mode-btn action-button",
                onclick = "colorPanelSwitch('l1','highlight')", "Highlight"),
              tags$button(id = "l1_mode_custom", class = "afc-mode-btn action-button",
                onclick = "colorPanelSwitch('l1','custom')", "Custom")
            ),
            div(id = "l1_palette_section", class = "afc-palette-section",
              div(class = "afc-palette-row",
                tags$button(id = "l1_swatch_Set2", class = "afc-palette-swatch active action-button",
                  onclick = "colorPanelActiveSwatch('l1','Set2')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set2")),
                tags$button(id = "l1_swatch_Paired", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l1','Paired')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Paired")),
                tags$button(id = "l1_swatch_Dark2", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l1','Dark2')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Dark2")),
                tags$button(id = "l1_swatch_Set1", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l1','Set1')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set1")),
                tags$button(id = "l1_swatch_Set3", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l1','Set3')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set3")),
                tags$button(id = "l1_swatch_Pastel1", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l1','Pastel1')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Pastel1"))
              )
            ),
            div(id = "l1_highlight_section", class = "afc-highlight-section",
              div(class = "afc-highlight-row",
                tags$label("Base color:"),
                colourpicker::colourInput("l1_base_color", NULL, value = "#cbd5e1",
                  showColour = "background", palette = "limited"),
                tags$label("Highlight:"),
                selectInput("l1_highlight_sp", NULL, choices = NULL, width = "180px"),
                tags$label("Color:"),
                colourpicker::colourInput("l1_highlight_color", NULL, value = "#2563eb",
                  showColour = "background", palette = "limited"),
                tags$label("Opacity:"),
                sliderInput("l1_highlight_opacity", NULL, min = 10, max = 100, value = 30, step = 5, post = "%", width = "120px")
              )
            ),
            div(id = "l1_custom_section", class = "afc-custom-section",
              uiOutput("l1_custom_colors_ui"),
              div(class = "afc-custom-actions",
                actionButton("l1_apply_custom", "Apply", class = "btn-primary btn-sm"),
                actionButton("l1_reset_custom", "Reset", class = "btn-warning btn-sm")
              )
            )
        ),

        # --- Hidden display settings panel ---
        div(id = "l1_display_settings", class = "afc-settings-panel",
          fluidRow(
            column(width = 2, checkboxInput("l1_show_values", "Show Values", value = TRUE)),
            column(width = 2, sliderInput("l1_strip_height", "Strip Height:", min = 400, max = 1200, value = 600, step = 50)),
            column(width = 2, sliderInput("l1_strip_width", "Strip Width:", min = 600, max = 1600, value = 1000, step = 50)),
            column(width = 2, sliderInput("l1_heatmap_height", "Heatmap Height:", min = 300, max = 800, value = 400, step = 50)),
            column(width = 2, sliderInput("l1_heatmap_width", "Heatmap Width:", min = 400, max = 1200, value = 800, step = 50))
          )
        ),

        # --- Tabbed visualizations ---
        tabsetPanel(
          id = "l1_viz_tabs",
          type = "pills",

          # Tab 1: Strip Plot
          tabPanel(
            title = span(icon("braille"), " Strip"),
            value = "strip",

            div(style = "display: flex; justify-content: flex-end; margin-bottom: 8px;",
              downloadButton("download_l1_strip_pdf", "", class = "btn-default btn-sm", icon = icon("image"))
            ),
            uiOutput("l1_strip_plot_ui"),
            div(class = "afc-plot-footnote",
              icon("info-circle", style = "opacity: 0.5;"),
              " Each dot is a pathway. Y position = gene ratio (UP positive, DOWN negative). Dot size = |AFC|."
            )
          ),

          # Tab 2: Heatmap
          tabPanel(
            title = span(icon("th"), " Heatmap"),
            value = "heatmap",

            div(style = "display: flex; align-items: center; gap: 12px; margin-bottom: 8px;",
              div(style = "min-width: 180px;",
                tags$label("Display Value", class = "afc-toolbar-label"),
                selectInput("l1_net_value", NULL,
                  choices = c("Mean Gene Ratio" = "mean_gr", "Sum of Gene Ratios" = "sum_gr", "Pathway Count" = "n_pathways"),
                  selected = "mean_gr", width = "100%")
              ),
              div(style = "margin-left: auto;",
                downloadButton("download_l1_heatmap", "", class = "btn-default btn-sm", icon = icon("image"))
              )
            ),
            h4("Net Gene Ratios"),
            uiOutput("l1_net_heatmap_ui"),
            hr(),
            fluidRow(
              column(
                width = 6,
                h4(icon("arrow-up"), " Upregulated"),
                selectInput("l1_up_value", "Display Value:",
                  choices = c("Mean UP Gene Ratio" = "mean_gr_up", "Sum of UP Gene Ratios" = "sum_gr_up", "UP Pathway Count" = "n_pathways_up"),
                  selected = "mean_gr_up"),
                uiOutput("l1_up_heatmap_ui")
              ),
              column(
                width = 6,
                h4(icon("arrow-down"), " Downregulated"),
                selectInput("l1_down_value", "Display Value:",
                  choices = c("Mean DOWN Gene Ratio" = "mean_gr_down", "Sum of DOWN Gene Ratios" = "sum_gr_down", "DOWN Pathway Count" = "n_pathways_down"),
                  selected = "mean_gr_down"),
                uiOutput("l1_down_heatmap_ui")
              )
            ),
            div(class = "afc-plot-footnote",
              icon("info-circle", style = "opacity: 0.5;"),
              " Cells show aggregated gene ratios across groups."
            )
          )
        )
        ) # end conditionalPanel(analysis_done) for L1
      ),

      # ============================================================
      # Level 2 Analysis Tab (Sub-pathways)
      # ============================================================
      tabItem(
        tabName = "heatmap_level2",

        # Message shown before analysis
        conditionalPanel(
          condition = "!output.analysis_done",
          div(style = "text-align: center; padding: 60px 20px;",
            icon("project-diagram", style = "font-size: 48px; color: #cbd5e1; margin-bottom: 16px;"),
            h3(style = "color: #0f172a; font-weight: 700; margin-bottom: 8px;", "No Results Yet"),
            p(style = "color: #64748b; font-size: 14px; max-width: 400px; margin: 0 auto 24px;",
              "Run an analysis first to explore sub-pathway visualizations."),
            tags$a(href = "#", onclick = "switchToTab('upload'); return false;",
              class = "btn btn-success", icon("arrow-left"), " Go to Upload & Analyze")
          )
        ),

        conditionalPanel(
          condition = "output.analysis_done",

        # --- Toolbar: group + super-pathway + direction + settings/colors ---
        div(class = "afc-toolbar",
          div(style = "min-width: 180px;",
            tags$label("Group", class = "afc-toolbar-label"),
            selectInput("l2_group", NULL, choices = NULL, width = "100%")
          ),
          div(class = "afc-toolbar-sep"),
          div(style = "min-width: 180px;",
            tags$label("Super-pathway", class = "afc-toolbar-label"),
            selectInput("l2_superpathway", NULL, choices = c("All" = "all"), width = "100%")
          ),
          div(class = "afc-toolbar-sep"),
          div(style = "min-width: 160px;",
            tags$label("Direction", class = "afc-toolbar-label"),
            selectInput("l2_direction_filter", NULL,
                        choices = c("All" = "all", "UP only" = "up", "DOWN only" = "down"),
                        width = "100%")
          ),
          div(class = "afc-toolbar-actions",
            tags$button(
              class = "btn btn-default btn-sm",
              onclick = "var p = document.getElementById('l2_display_settings'); p.style.display = p.style.display === 'none' ? 'block' : 'none';",
              icon("cog")
            ),
            tags$button(
              class = "btn btn-default btn-sm",
              onclick = "colorPanelToggle('l2')",
              icon("palette"), " Colors"
            )
          )
        ),

        # --- L2 Color panel (hidden by default) ---
        div(id = "l2_color_panel", class = "afc-color-panel-wrap",
            style = "display:none;",
            div(class = "afc-color-mode-toggle",
              tags$button(id = "l2_mode_palette", class = "afc-mode-btn afc-mode-active action-button",
                onclick = "colorPanelSwitch('l2','palette')", "Palette"),
              tags$button(id = "l2_mode_highlight", class = "afc-mode-btn action-button",
                onclick = "colorPanelSwitch('l2','highlight')", "Highlight"),
              tags$button(id = "l2_mode_custom", class = "afc-mode-btn action-button",
                onclick = "colorPanelSwitch('l2','custom')", "Custom")
            ),
            div(id = "l2_palette_section", class = "afc-palette-section",
              div(class = "afc-palette-row",
                tags$button(id = "l2_swatch_Set2", class = "afc-palette-swatch active action-button",
                  onclick = "colorPanelActiveSwatch('l2','Set2')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set2")),
                tags$button(id = "l2_swatch_Paired", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l2','Paired')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Paired")),
                tags$button(id = "l2_swatch_Dark2", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l2','Dark2')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Dark2")),
                tags$button(id = "l2_swatch_Set1", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l2','Set1')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set1")),
                tags$button(id = "l2_swatch_Set3", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l2','Set3')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Set3")),
                tags$button(id = "l2_swatch_Pastel1", class = "afc-palette-swatch action-button",
                  onclick = "colorPanelActiveSwatch('l2','Pastel1')",
                  div(class = "afc-swatch-dots"), span(class = "afc-swatch-label", "Pastel1"))
              )
            ),
            div(id = "l2_highlight_section", class = "afc-highlight-section",
              div(class = "afc-highlight-row",
                tags$label("Base color:"),
                colourpicker::colourInput("l2_base_color", NULL, value = "#cbd5e1",
                  showColour = "background", palette = "limited"),
                tags$label("Highlight:"),
                selectInput("l2_highlight_sp", NULL, choices = NULL, width = "180px"),
                tags$label("Color:"),
                colourpicker::colourInput("l2_highlight_color", NULL, value = "#2563eb",
                  showColour = "background", palette = "limited"),
                tags$label("Opacity:"),
                sliderInput("l2_highlight_opacity", NULL, min = 10, max = 100, value = 30, step = 5, post = "%", width = "120px")
              )
            ),
            div(id = "l2_custom_section", class = "afc-custom-section",
              uiOutput("l2_custom_colors_ui"),
              div(class = "afc-custom-actions",
                actionButton("l2_apply_custom", "Apply", class = "btn-primary btn-sm"),
                actionButton("l2_reset_custom", "Reset", class = "btn-warning btn-sm")
              )
            )
        ),

        # --- Hidden display settings panel ---
        div(id = "l2_display_settings", class = "afc-settings-panel",
          fluidRow(
            column(width = 2, checkboxInput("l2_show_values", "Show Values", value = TRUE)),
            column(width = 2, sliderInput("l2_strip_height", "Strip Height:", min = 400, max = 1200, value = 600, step = 50)),
            column(width = 2, sliderInput("l2_strip_width", "Strip Width:", min = 600, max = 1600, value = 1000, step = 50)),
            column(width = 2, sliderInput("l2_heatmap_height", "Heatmap Height:", min = 300, max = 800, value = 400, step = 50)),
            column(width = 2, sliderInput("l2_heatmap_width", "Heatmap Width:", min = 400, max = 1200, value = 800, step = 50))
          )
        ),

        # --- Tabbed visualizations ---
        tabsetPanel(
          id = "l2_viz_tabs",
          type = "pills",

          # Tab 1: Strip Plot
          tabPanel(
            title = span(icon("braille"), " Strip"),
            value = "strip",

            div(style = "display: flex; justify-content: flex-end; margin-bottom: 8px;",
              downloadButton("download_strip_pdf", "", class = "btn-default btn-sm", icon = icon("image"))
            ),
            uiOutput("l2_strip_plot_ui"),
            div(class = "afc-plot-footnote",
              icon("info-circle", style = "opacity: 0.5;"),
              " Each dot is a pathway. Y position = gene ratio (UP positive, DOWN negative). Dot size = |AFC|."
            )
          ),

          # Tab 2: Heatmap
          tabPanel(
            title = span(icon("th"), " Heatmap"),
            value = "heatmap",

            div(style = "display: flex; align-items: center; gap: 12px; margin-bottom: 8px;",
              div(style = "min-width: 180px;",
                tags$label("Display Value", class = "afc-toolbar-label"),
                selectInput("l2_net_value", NULL,
                  choices = c("Mean Gene Ratio" = "mean_gr", "Sum of Gene Ratios" = "sum_gr", "Pathway Count" = "n_pathways"),
                  selected = "mean_gr", width = "100%")
              ),
              div(style = "margin-left: auto;",
                downloadButton("download_l2_heatmap", "", class = "btn-default btn-sm", icon = icon("image"))
              )
            ),
            h4("Net Gene Ratios"),
            uiOutput("l2_net_heatmap_ui"),
            hr(),
            fluidRow(
              column(
                width = 6,
                h4(icon("arrow-up"), " Upregulated"),
                selectInput("l2_up_value", "Display Value:",
                  choices = c("Mean UP Gene Ratio" = "mean_gr_up", "Sum of UP Gene Ratios" = "sum_gr_up", "UP Pathway Count" = "n_pathways_up"),
                  selected = "mean_gr_up"),
                uiOutput("l2_up_heatmap_ui")
              ),
              column(
                width = 6,
                h4(icon("arrow-down"), " Downregulated"),
                selectInput("l2_down_value", "Display Value:",
                  choices = c("Mean DOWN Gene Ratio" = "mean_gr_down", "Sum of DOWN Gene Ratios" = "sum_gr_down", "DOWN Pathway Count" = "n_pathways_down"),
                  selected = "mean_gr_down"),
                uiOutput("l2_down_heatmap_ui")
              )
            ),
            div(class = "afc-plot-footnote",
              icon("info-circle", style = "opacity: 0.5;"),
              " Cells show aggregated gene ratios across groups."
            )
          ),

          # Tab 3: Lollipop
          tabPanel(
            title = span(icon("chart-bar"), " Lollipop"),
            value = "lollipop",

            div(style = "display: flex; align-items: center; gap: 12px; margin-bottom: 8px;",
              tags$label("Circle size", class = "afc-toolbar-label"),
              radioButtons("l2_lollipop_size", NULL,
                choices = c("Mean Gene Ratio" = "mean_gr", "Mean AFC" = "mean_afc"),
                selected = "mean_gr", inline = TRUE)
            ),
            plotlyOutput("l2_grouped_lollipop", height = "800px"),
            div(class = "afc-plot-footnote",
              icon("info-circle", style = "opacity: 0.5;"),
              " Pathway counts per sub-pathway. Left = downregulated, right = upregulated. Circle size = selected metric."
            )
          )
        )
        ) # end conditionalPanel(analysis_done) for L2
      ),

      # ============================================================
      # Tab 3: Lollipop Plots
      # ============================================================
      tabItem(
        tabName = "lollipop",

        # Message shown before analysis
        conditionalPanel(
          condition = "!output.analysis_done",
          div(style = "text-align: center; padding: 60px 20px;",
            icon("chart-bar", style = "font-size: 48px; color: #cbd5e1; margin-bottom: 16px;"),
            h3(style = "color: #0f172a; font-weight: 700; margin-bottom: 8px;", "No Results Yet"),
            p(style = "color: #64748b; font-size: 14px; max-width: 400px; margin: 0 auto 24px;",
              "Run an analysis first to view lollipop pathway plots."),
            tags$a(href = "#", onclick = "switchToTab('upload'); return false;",
              class = "btn btn-success", icon("arrow-left"), " Go to Upload & Analyze")
          )
        ),

        conditionalPanel(
          condition = "output.analysis_done",

        # --- Toolbar ---
        div(class = "afc-toolbar",
          div(style = "min-width: 180px;",
            tags$label("Group", class = "afc-toolbar-label"),
            selectInput("lollipop_group", NULL, choices = NULL, width = "100%")
          ),
          div(class = "afc-toolbar-sep"),
          div(style = "min-width: 180px;",
            tags$label("Super-pathway", class = "afc-toolbar-label"),
            selectInput("lollipop_superpathway", NULL,
                        choices = c("All" = "all"), selected = "all", width = "100%")
          ),
          div(class = "afc-toolbar-sep"),
          div(style = "min-width: 160px;",
            tags$label("Top N", class = "afc-toolbar-label"),
            sliderInput("lollipop_top_n", NULL, min = 10, max = 100, value = 30, step = 5)
          ),
          div(class = "afc-toolbar-sep"),
          div(
            tags$label("Point size", class = "afc-toolbar-label"),
            radioButtons("lollipop_size_metric", NULL,
              choices = c("Gene Ratio" = "abs_ratio", "AFC" = "afc_dir"),
              selected = "abs_ratio", inline = TRUE)
          ),
          div(class = "afc-toolbar-actions",
            downloadButton("download_lollipop", "", class = "btn-default btn-sm", icon = icon("image"))
          )
        ),

        # --- Plot (no box wrapper) ---
        plotlyOutput("lollipop_plot", height = "700px"),
        div(class = "afc-plot-footnote",
          icon("info-circle", style = "opacity: 0.5;"),
          " Segment length = gene ratio. Point size = selected metric. Color: UP / DOWN."
        )
        ) # end conditionalPanel(analysis_done) for Lollipop
      ),

      # ============================================================
      # Tab 6: Download Results
      # ============================================================
      tabItem(
        tabName = "download",

        # Message shown before analysis
        conditionalPanel(
          condition = "!output.analysis_done",
          div(style = "text-align: center; padding: 60px 20px;",
            icon("file-download", style = "font-size: 48px; color: #cbd5e1; margin-bottom: 16px;"),
            h3(style = "color: #0f172a; font-weight: 700; margin-bottom: 8px;", "No Results Yet"),
            p(style = "color: #64748b; font-size: 14px; max-width: 400px; margin: 0 auto 24px;",
              "Run an analysis first to download your results. Go to Upload & Analyze to get started."),
            tags$a(href = "#", onclick = "switchToTab('upload'); return false;",
              class = "btn btn-success", icon("arrow-left"), " Go to Upload & Analyze")
          )
        ),

        # Download content shown after analysis
        conditionalPanel(
          condition = "output.analysis_done",
          fluidRow(
            box(
              title = span(icon("table"), " Data Files"),
              width = 6,

              p(style = "color: #64748b; font-size: 12px; margin-bottom: 16px;",
                "Download your analysis results as CSV files."),

              downloadButton(
                "download_filtered_csv",
                span(icon("filter"), " Filtered Results (CSV)"),
                class = "btn-success btn-block",
                style = "margin-bottom: 10px;"
              ),
              p(style = "color: #94a3b8; font-size: 11px; margin: -4px 0 12px 0;",
                "Pathways passing all significance thresholds"),

              downloadButton(
                "download_all_csv",
                span(icon("database"), " All Pathway Results (CSV)"),
                class = "btn-info btn-block",
                style = "margin-bottom: 10px;"
              ),
              p(style = "color: #94a3b8; font-size: 11px; margin: -4px 0 12px 0;",
                "Every pathway with DE gene overlap, no filters applied"),

              downloadButton(
                "download_summary_csv",
                span(icon("chart-pie"), " Summary Statistics (CSV)"),
                class = "btn-info btn-block"
              ),
              p(style = "color: #94a3b8; font-size: 11px; margin: -4px 0 12px 0;",
                "Per-group summary with pathway counts and mean gene ratios"),

              hr(),

              p(style = "color: #64748b; font-size: 12px; margin-bottom: 16px;",
                "Download plots generated during analysis."),

              downloadButton(
                "download_all_plots",
                span(icon("images"), " All Plots (ZIP)"),
                class = "btn-success btn-block",
                style = "margin-bottom: 10px;"
              ),
              p(style = "color: #94a3b8; font-size: 11px; margin: -4px 0 0 0;",
                "Super-pathway heatmap, sub-pathway heatmap, and lollipop plots as PDF")
            ),

            box(
              title = span(icon("clipboard-list"), " Analysis Summary"),
              width = 6,

              uiOutput("download_summary_info")
            )
          )
        )
      )
    )
  )
)

# ============================================================
# Helper: Build nested JSON tree from hierarchy + gmt_list
# ============================================================
build_browser_tree_json <- function(hierarchy, gmt_list) {
  # Get unique P1s
  p1s <- unique(hierarchy[, c("P1", "P1.Name", "P1.Pathway")])

  tree <- lapply(seq_len(nrow(p1s)), function(i) {
    p1_id <- p1s$P1[i]
    p1_rows <- hierarchy[hierarchy$P1 == p1_id, ]
    c1s <- unique(p1_rows[, c("C1", "C1.Name", "C1.Pathway")])

    c1_children <- lapply(seq_len(nrow(c1s)), function(j) {
      c1_id <- c1s$C1[j]
      c1_rows <- p1_rows[p1_rows$C1 == c1_id, ]
      calls <- unique(c1_rows[, c("CAll", "CAll.Name", "CAll.Pathway")])

      call_children <- lapply(seq_len(nrow(calls)), function(k) {
        pw_name <- calls$CAll.Pathway[k]
        n_genes <- length(gmt_list[[pw_name]])
        list(
          id = calls$CAll[k],
          name = pw_name,
          nameUpper = toupper(pw_name),
          genes = n_genes
        )
      })

      # C1 gene count = sum of unique genes across its CAll children
      c1_gene_names <- unique(unlist(
        lapply(calls$CAll.Pathway, function(pw) gmt_list[[pw]])
      ))

      list(
        id = c1s$C1[j],
        name = c1s$C1.Pathway[j],
        nameUpper = toupper(c1s$C1.Pathway[j]),
        genes = length(c1_gene_names),
        children = call_children
      )
    })

    # P1 gene count = sum of unique genes across all CAll descendants
    all_calls <- unique(p1_rows$CAll.Pathway)
    p1_gene_names <- unique(unlist(
      lapply(all_calls, function(pw) gmt_list[[pw]])
    ))

    list(
      id = p1s$P1[i],
      name = p1s$P1.Pathway[i],
      nameUpper = toupper(p1s$P1.Pathway[i]),
      genes = length(p1_gene_names),
      nC1 = nrow(c1s),
      nCAll = length(all_calls),
      children = c1_children
    )
  })

  # Sort P1 alphabetically by name
  tree <- tree[order(sapply(tree, function(x) x$name))]

  tree
}

# ============================================================
# Server
# ============================================================

server <- function(input, output, session) {

  # Reactive values to store analysis results
  rv <- reactiveValues(
    file_queue = list(),   # named list of file records (keyed by fq_1, fq_2, ...)
    fq_counter = 0L,       # incrementing ID counter
    results = NULL,
    combined_all = NULL,
    groups = NULL,
    group_colors = NULL,
    analysis_complete = FALSE,
    analysis_success = FALSE,
    log_messages = "",
    # Custom colors for individual pathways
    l1_custom_colors = NULL,
    l2_custom_colors = NULL,
    # Pathway Browser data
    browser_hierarchy = NULL,
    browser_gmt = NULL,
    browser_species = NULL,
    browser_version = NULL,
    # Standardized DE data (gene, log2FC, padj per group)
    de_data_std = NULL,
    # Explorer selected pathways (from Pathway Change scatter)
    explorer_selected_pathways = NULL,
    # Color customization mode
    afc_color_mode = "palette",
    afc_palette_name = "Set2",
    afc_custom_colors = NULL,
    # L1 color panel state
    l1_color_mode = "palette",
    l1_palette_name = "Set2",
    # L2 color panel state
    l2_color_mode = "palette",
    l2_palette_name = "Set2"
  )

  # Session-scoped temp directory for uploaded files
  session_temp <- file.path(tempdir(), paste0("spq_", session$token))
  dir.create(session_temp, showWarnings = FALSE, recursive = TRUE)
  session$onSessionEnded(function() { unlink(session_temp, recursive = TRUE) })

  # ============================================================
  # Pathway Browser: Load hierarchy on species/version change
  # ============================================================

  observeEvent(list(input$species, input$reactome_version), {
    req(input$species, input$reactome_version)

    sp <- input$species
    ver <- input$reactome_version

    # Skip if already loaded for this species+version
    if (!is.null(rv$browser_species) && !is.null(rv$browser_version) &&
        rv$browser_species == sp && rv$browser_version == ver) {
      return()
    }

    prebuilt <- load_prebuilt_reactome(ver, sp)
    if (is.null(prebuilt)) return()

    rv$browser_hierarchy <- prebuilt$hierarchy
    rv$browser_gmt <- prebuilt$gmt_list
    rv$browser_species <- sp
    rv$browser_version <- ver

    tree <- build_browser_tree_json(prebuilt$hierarchy, prebuilt$gmt_list)
    session$sendCustomMessage("updateBrowserTree", tree)
  }, ignoreNULL = TRUE)

  # ============================================================
  # File Upload Handler — adds files to the queue
  # ============================================================

  observeEvent(input$de_files, {
    req(input$de_files)

    files <- input$de_files

    for (i in seq_len(nrow(files))) {
      file_name_raw <- files$name[i]
      file_name <- tools::file_path_sans_ext(file_name_raw)

      # Read the file
      df <- tryCatch({
        if (grepl("\\.csv$", file_name_raw, ignore.case = TRUE)) {
          read.csv(files$datapath[i], stringsAsFactors = FALSE)
        } else if (grepl("\\.xlsx?$", file_name_raw, ignore.case = TRUE)) {
          if (requireNamespace("readxl", quietly = TRUE)) {
            as.data.frame(readxl::read_excel(files$datapath[i]))
          } else {
            showNotification("Package 'readxl' required for Excel files", type = "error")
            NULL
          }
        } else if (grepl("\\.(txt|tsv)$", file_name_raw, ignore.case = TRUE)) {
          read.delim(files$datapath[i], stringsAsFactors = FALSE)
        } else {
          showNotification(paste("Unknown file type:", file_name_raw), type = "warning")
          NULL
        }
      }, error = function(e) {
        showNotification(paste("Error reading", file_name_raw, ":", e$message), type = "error")
        NULL
      })

      if (is.null(df)) next

      # Copy file to session temp dir for persistence
      rv$fq_counter <- rv$fq_counter + 1L
      fq_id <- paste0("fq_", rv$fq_counter)
      dest_path <- file.path(session_temp, paste0(fq_id, "_", file_name_raw))
      file.copy(files$datapath[i], dest_path)

      # Create file record
      rv$file_queue[[fq_id]] <- list(
        id = fq_id,
        filename = file_name_raw,
        label = file_name,
        species = input$species,
        version = input$reactome_version,
        padj_threshold = input$padj_threshold,
        status = "pending",
        error_msg = NULL,
        data = df,
        results = NULL,
        std_de = NULL,
        pathway_df = NULL,
        ran_species = NULL,
        ran_version = NULL
      )
    }

    showNotification(
      paste("Added", nrow(files), "file(s) to queue"),
      type = "message"
    )
  })

  # Preview uploaded data (show first file from queue)
  output$uploaded_preview <- DT::renderDataTable({
    req(length(rv$file_queue) > 0)

    first_entry <- rv$file_queue[[1]]

    DT::datatable(
      head(first_entry$data, 100),
      options = list(
        scrollX = TRUE,
        pageLength = 10
      ),
      caption = paste("Preview of:", first_entry$filename, "(first 100 rows)")
    )
  })

  # ============================================================
  # File Queue: Card renderer
  # ============================================================

  render_file_card <- function(id, entry) {
    status_class <- paste0("fq-status-", entry$status)
    status_label <- switch(entry$status,
      "pending"  = "Pending",
      "running"  = "Running...",
      "complete" = paste0("Complete \u2014 ", if (!is.null(entry$pathway_df)) nrow(entry$pathway_df) else 0, " pathways"),
      "error"    = paste0("Error: ", entry$error_msg),
      entry$status
    )

    # Species options
    species_opts <- paste0(
      '<option value="mouse"', if (entry$species == "mouse") ' selected' else '', '>Mouse</option>',
      '<option value="human"', if (entry$species == "human") ' selected' else '', '>Human</option>'
    )

    # Version options
    version_choices <- c("V95", "V94", "V93", "V92", "V91")
    version_labels <- c("V95 (Current)", "V94", "V93", "V92", "V91")
    version_opts <- paste0(sapply(seq_along(version_choices), function(j) {
      paste0('<option value="', version_choices[j], '"',
             if (entry$version == version_choices[j]) ' selected' else '',
             '>', version_labels[j], '</option>')
    }), collapse = "")

    # Stale warning
    stale_warning <- NULL
    if (entry$status == "complete" &&
        (!is.null(entry$ran_species) && entry$ran_species != entry$species ||
         !is.null(entry$ran_version) && entry$ran_version != entry$version)) {
      stale_warning <- tags$div(class = "fq-stale-warning",
        icon("exclamation-triangle"), " Settings changed since last run \u2014 re-run to update results"
      )
    }

    is_actionable <- entry$status %in% c("pending", "error", "complete")

    tags$div(class = "fq-card", id = paste0("card-", id),
      # Header: status dot + filename + remove button
      tags$div(class = "fq-card-header",
        tags$div(
          tags$span(class = paste("fq-status-dot", status_class)),
          tags$span(class = "fq-card-filename", entry$filename)
        ),
        tags$button(class = "fq-remove-btn", title = "Remove file",
          onclick = sprintf("Shiny.setInputValue('fq_remove_trigger', {id:'%s', ts:Date.now()});", id),
          HTML("&times;")
        )
      ),
      # Label input
      tags$div(class = "fq-settings-row",
        tags$input(type = "text", value = entry$label, placeholder = "Group label",
          style = "flex:2;",
          onchange = sprintf("Shiny.setInputValue('fq_label_change', {id:'%s', value:this.value, ts:Date.now()});", id)
        )
      ),
      # Species + Version selectors
      tags$div(class = "fq-settings-row",
        HTML(sprintf(
          '<select onchange="Shiny.setInputValue(\'fq_species_change\', {id:\'%s\', value:this.value, ts:Date.now()});">%s</select>',
          id, species_opts
        )),
        HTML(sprintf(
          '<select onchange="Shiny.setInputValue(\'fq_version_change\', {id:\'%s\', value:this.value, ts:Date.now()});">%s</select>',
          id, version_opts
        ))
      ),
      # Run button
      tags$button(class = "fq-run-btn",
        disabled = if (!is_actionable) NA else NULL,
        onclick = sprintf("Shiny.setInputValue('fq_run_trigger', {id:'%s', ts:Date.now()});", id),
        if (entry$status == "complete") "Re-run" else if (entry$status == "running") "Running..." else "Run"
      ),
      # Status line
      tags$div(class = "fq-status-line", status_label),
      # Stale warning
      stale_warning
    )
  }

  # ============================================================
  # File Queue: Render UI
  # ============================================================

  output$file_queue_ui <- renderUI({
    queue <- rv$file_queue

    if (length(queue) == 0) {
      return(div(
        style = "text-align: center; padding: 24px 0; color: #94a3b8; font-size: 13px;",
        icon("inbox", style = "font-size: 24px; display: block; margin-bottom: 8px;"),
        "No files uploaded yet"
      ))
    }

    card_list <- lapply(names(queue), function(id) {
      render_file_card(id, queue[[id]])
    })

    tags$div(
      style = "max-height: 500px; overflow-y: auto; padding-right: 4px;",
      card_list
    )
  })

  # ============================================================
  # File Queue: run_single_file helper
  # ============================================================

  run_single_file <- function(file_id) {
    entry <- rv$file_queue[[file_id]]
    if (is.null(entry)) return()

    # Mark as running
    rv$file_queue[[file_id]]$status <- "running"
    rv$file_queue[[file_id]]$error_msg <- NULL

    group_name <- entry$label
    rv$log_messages <- paste0(rv$log_messages, "\nProcessing: ", group_name,
      " (", tools::toTitleCase(entry$species), ", Reactome ", entry$version, ")...")

    tryCatch({
      results <- run_reactome_analysis(
        de_data = entry$data,
        species = entry$species,
        reactome_version = entry$version,
        padj_threshold = entry$padj_threshold,
        cache_dir = cache_dir,
        output_dir = tempdir(),
        group_name = group_name
      )

      # Store standardized DE data
      std_de <- NULL
      tryCatch({
        std_result <- process_de_dataframe(entry$data,
          padj_threshold = entry$padj_threshold, group_name = group_name)
        std_de <- std_result[[group_name]]

        # Log DE gene counts
        n_up <- sum(std_de$log2FC > 0, na.rm = TRUE)
        n_down <- sum(std_de$log2FC < 0, na.rm = TRUE)
        rv$log_messages <- paste0(
          rv$log_messages, "\n  ",
          "Found \u2191", format(n_up, big.mark = ","),
          " and \u2193", format(n_down, big.mark = ","),
          " DE genes"
        )
      }, error = function(e) {
        message("Note: Could not standardize DE data for ", group_name, ": ", e$message)
      })

      # Build pathway_df with group label
      pathway_df <- results$pathway_level
      pathway_df$group <- group_name

      rv$log_messages <- paste0(
        rv$log_messages, "\n  ",
        "Found ", nrow(pathway_df), " quality-passing pathways"
      )

      # Update file record
      rv$file_queue[[file_id]]$results <- results
      rv$file_queue[[file_id]]$std_de <- std_de
      rv$file_queue[[file_id]]$pathway_df <- pathway_df
      rv$file_queue[[file_id]]$status <- "complete"
      rv$file_queue[[file_id]]$ran_species <- entry$species
      rv$file_queue[[file_id]]$ran_version <- entry$version
      rv$file_queue[[file_id]]$error_msg <- NULL

    }, error = function(e) {
      rv$file_queue[[file_id]]$status <- "error"
      rv$file_queue[[file_id]]$error_msg <- e$message
      rv$log_messages <- paste0(rv$log_messages, "\n  ERROR: ", e$message)
      showNotification(paste(group_name, ":", e$message), type = "error", duration = 15)
    })

    # Rebuild combined data
    rebuild_combined_all()
  }

  # ============================================================
  # File Queue: rebuild_combined_all helper
  # ============================================================

  rebuild_combined_all <- function() {
    queue <- rv$file_queue
    completed <- Filter(function(e) e$status == "complete", queue)

    if (length(completed) == 0) {
      rv$combined_all <- NULL
      rv$results <- NULL
      rv$de_data_std <- NULL
      rv$groups <- NULL
      rv$group_colors <- NULL
      rv$analysis_complete <- FALSE
      rv$analysis_success <- FALSE
      return()
    }

    # Combine pathway data
    all_pathway_dfs <- lapply(completed, function(e) e$pathway_df)
    rv$combined_all <- do.call(rbind, all_pathway_dfs)

    # Combine results
    all_results <- lapply(completed, function(e) e$results)
    names(all_results) <- sapply(completed, function(e) e$label)
    rv$results <- all_results

    # Combine standardized DE data
    has_std <- sapply(completed, function(e) !is.null(e$std_de))
    std_completed <- completed[has_std]
    std_de_list <- lapply(std_completed, function(e) e$std_de)
    names(std_de_list) <- sapply(std_completed, function(e) e$label)
    rv$de_data_std <- if (length(std_de_list) > 0) std_de_list else NULL

    # Derive groups and colors (unname to avoid queue IDs leaking into dropdown labels)
    rv$groups <- unname(sapply(completed, function(e) e$label))
    rv$group_colors <- setNames(default_group_colors[seq_along(rv$groups)], rv$groups)

    rv$analysis_complete <- TRUE
    rv$analysis_success <- TRUE

    rv$log_messages <- paste0(
      rv$log_messages, "\n\n",
      "=== Analysis Complete ===\n",
      "Total quality-passing pathways: ", nrow(rv$combined_all), "\n",
      "Groups analyzed: ", paste(rv$groups, collapse = ", ")
    )

    # Update UI controls
    updateSelectInput(session, "lollipop_group", choices = rv$groups)
    updateSelectInput(session, "afc_group", choices = rv$groups)
    superpathways <- unique(rv$combined_all$super_pathway)
    updateSelectInput(session, "lollipop_superpathway",
                      choices = c("All" = "all", setNames(superpathways, superpathways)))
    updateSelectInput(session, "l2_superpathway",
                      choices = c("All" = "all", setNames(superpathways, superpathways)))
  }

  # ============================================================
  # File Queue: Trigger observers
  # ============================================================

  # Per-card Run button
  observeEvent(input$fq_run_trigger, {
    req(input$fq_run_trigger)
    file_id <- input$fq_run_trigger$id
    req(file_id, file_id %in% names(rv$file_queue))

    withProgress(message = paste("Analyzing", rv$file_queue[[file_id]]$label, "..."), value = 0.5, {
      run_single_file(file_id)
    })

    showNotification(
      div(style = "font-weight: 600;", icon("check-circle"), " ",
          rv$file_queue[[file_id]]$label, " complete!"),
      type = "message", duration = 5
    )
  })

  # Per-card Remove button
  observeEvent(input$fq_remove_trigger, {
    req(input$fq_remove_trigger)
    file_id <- input$fq_remove_trigger$id
    req(file_id, file_id %in% names(rv$file_queue))

    removed_label <- rv$file_queue[[file_id]]$label
    rv$file_queue[[file_id]] <- NULL

    rebuild_combined_all()

    showNotification(
      paste("Removed", removed_label),
      type = "message", duration = 3
    )
  })

  # Per-card label change
  observeEvent(input$fq_label_change, {
    req(input$fq_label_change)
    file_id <- input$fq_label_change$id
    new_label <- input$fq_label_change$value
    req(file_id, file_id %in% names(rv$file_queue), nchar(trimws(new_label)) > 0)

    rv$file_queue[[file_id]]$label <- trimws(new_label)

    # If complete, update group column in pathway_df and rebuild
    if (rv$file_queue[[file_id]]$status == "complete" && !is.null(rv$file_queue[[file_id]]$pathway_df)) {
      rv$file_queue[[file_id]]$pathway_df$group <- trimws(new_label)
      rebuild_combined_all()
    }
  })

  # Per-card species change
  observeEvent(input$fq_species_change, {
    req(input$fq_species_change)
    file_id <- input$fq_species_change$id
    req(file_id, file_id %in% names(rv$file_queue))
    rv$file_queue[[file_id]]$species <- input$fq_species_change$value
  })

  # Per-card version change
  observeEvent(input$fq_version_change, {
    req(input$fq_version_change)
    file_id <- input$fq_version_change$id
    req(file_id, file_id %in% names(rv$file_queue))
    rv$file_queue[[file_id]]$version <- input$fq_version_change$value
  })

  # Run All Pending button
  observeEvent(input$run_all_pending, {
    pending_ids <- names(Filter(function(e) e$status %in% c("pending", "error"), rv$file_queue))
    req(length(pending_ids) > 0)

    rv$log_messages <- paste0(
      format(Sys.Date(), "%B %d, %Y"), " | Running ",
      length(pending_ids), " file(s)..."
    )

    withProgress(message = "Running all pending files...", value = 0, {
      for (i in seq_along(pending_ids)) {
        incProgress(1 / length(pending_ids),
                    detail = paste("Processing", rv$file_queue[[ pending_ids[i] ]]$label))
        run_single_file(pending_ids[i])
      }
    })

    showNotification(
      div(style = "font-weight: 600;", icon("check-circle"), " All files processed!"),
      type = "message", duration = 8
    )
  })

  # Analysis log output
  output$analysis_log <- renderUI({
    msg <- rv$log_messages
    if (is.null(msg) || msg == "") {
      return(div(
        style = "color: #94a3b8; font-size: 13px; padding: 12px 0;",
        icon("info-circle", style = "margin-right: 4px;"),
        "Upload a file and click Run Analysis to begin."
      ))
    }

    if (isTRUE(rv$analysis_success)) {
      parts <- strsplit(msg, "=== Analysis Complete ===", fixed = TRUE)[[1]]

      tagList(
        tags$pre(style = "background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 12px; font-size: 11px; white-space: pre-wrap; margin: 0; max-height: 300px; overflow-y: auto;",
                 parts[1]),
        # Show banner via JS
        tags$script(HTML("
          $('#upload-success-banner').slideDown(300);
          $('#file-format-details').removeAttr('open');
        "))
      )
    } else {
      tags$pre(style = "background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 12px; font-size: 11px; white-space: pre-wrap; margin: 0; max-height: 300px; overflow-y: auto;",
               msg)
    }
  })

  # Success banner: group summary
  output$success_group_summary <- renderUI({
    req(rv$analysis_complete)
    groups <- rv$groups

    div(
      style = "display: flex; flex-direction: column; gap: 10px;",
      lapply(groups, function(g) {
        # Get DE gene counts
        n_up_genes <- 0
        n_down_genes <- 0
        if (!is.null(rv$de_data_std) && g %in% names(rv$de_data_std)) {
          de_df <- rv$de_data_std[[g]]
          n_up_genes <- sum(de_df$log2FC > 0, na.rm = TRUE)
          n_down_genes <- sum(de_df$log2FC < 0, na.rm = TRUE)
        }
        div(
          div(style = "font-size: 13px; color: #94a3b8; margin-bottom: 4px;",
            "Group: ",
            span(style = "color: #fff; font-weight: 600;", gsub("_", " ", g))
          ),
          div(style = "font-size: 14px; color: #cbd5e1;",
            "Found ",
            span(style = "color: #fb7185; font-weight: 700;",
              icon("arrow-up", style = "font-size: 12px;"), " ", format(n_up_genes, big.mark = ",")),
            " and ",
            span(style = "color: #a5b4fc; font-weight: 700;",
              icon("arrow-down", style = "font-size: 12px;"), " ", format(n_down_genes, big.mark = ",")),
            " DE genes"
          )
        )
      })
    )
  })

  # Success banner: meta badges (species, version, date) — top-right corner
  output$success_meta_badges <- renderUI({
    req(rv$analysis_complete)
    completed <- Filter(function(e) e$status == "complete", rv$file_queue)
    species_used <- unique(sapply(completed, function(e) e$ran_species))
    versions_used <- unique(sapply(completed, function(e) e$ran_version))
    species_label <- if (length(species_used) > 0) paste(tools::toTitleCase(species_used), collapse = ", ") else "Unknown"
    version_label <- if (length(versions_used) > 0) paste(versions_used, collapse = ", ") else "Unknown"
    today_label <- format(Sys.Date(), "%b %d, %Y")

    div(style = "position: absolute; top: 20px; right: 24px; display: flex; gap: 8px; align-items: center;",
      span(style = "display: inline-flex; align-items: center; gap: 5px; background: rgba(255,255,255,0.1); border: 1px solid rgba(255,255,255,0.15); border-radius: 20px; padding: 5px 12px; font-size: 11px; color: #94a3b8;",
        icon("paw", style = "font-size: 10px; color: #34d399;"), species_label),
      span(style = "display: inline-flex; align-items: center; gap: 5px; background: rgba(255,255,255,0.1); border: 1px solid rgba(255,255,255,0.15); border-radius: 20px; padding: 5px 12px; font-size: 11px; color: #94a3b8;",
        icon("database", style = "font-size: 10px; color: #60a5fa;"), paste0("Reactome ", version_label)),
      span(style = "display: inline-flex; align-items: center; gap: 5px; background: rgba(255,255,255,0.1); border: 1px solid rgba(255,255,255,0.15); border-radius: 20px; padding: 5px 12px; font-size: 11px; color: #94a3b8;",
        icon("calendar", style = "font-size: 10px; color: #fbbf24;"), today_label)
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
        low = "#6366f1", mid = "white", high = "#e11d48",
        midpoint = 0, limits = c(-max_val, max_val),
        name = "Value"
      )
    } else if (color_scale == "up") {
      p <- p + scale_fill_gradient(
        low = "white", high = "#e11d48",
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
    req(prioritized_all_groups())
    req(nrow(prioritized_all_groups()) > 0)

    sp_summary <- prioritized_all_groups() %>%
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
    req(prioritized_all_groups())
    req(nrow(prioritized_all_groups()) > 0)

    sp_summary <- prioritized_all_groups() %>%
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
    req(prioritized_all_groups())
    req(nrow(prioritized_all_groups()) > 0)

    sp_summary <- prioritized_all_groups() %>%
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

  # Shared palette names for all color panels
  afc_palette_names <- c("Set2", "Paired", "Dark2", "Set1", "Set3", "Pastel1")

  # ============================================================
  # Level 1 Analysis - Additional Visualizations
  # ============================================================

  # Update Level 1 group choices
  observe({
    pag <- prioritized_all_groups()
    req(pag, nrow(pag) > 0)
    groups <- unique(pag$group)
    updateSelectInput(session, "l1_group", choices = groups,
                      selected = groups[1])
  })

  # Reactive data for Level 1 plots (faceted strip)
  l1_plot_data <- reactive({
    req(prioritized_all_groups())
    req(input$l1_group)

    df <- prioritized_all_groups() %>%
      dplyr::filter(group == input$l1_group)

    if (nrow(df) == 0) return(NULL)

    # Reshape to long format for UP/DOWN
    plot_long <- df %>%
      dplyr::select(super_pathway, pathway,
                    gene_ratio_up, gene_ratio_down,
                    afc_up, afc_down, n_de_genes_total) %>%
      tidyr::pivot_longer(
        cols = c(gene_ratio_up, gene_ratio_down),
        names_to = "direction",
        values_to = "gene_ratio"
      ) %>%
      dplyr::filter(
        (direction == "gene_ratio_up" & gene_ratio > 0) |
        (direction == "gene_ratio_down" & gene_ratio < 0)
      ) %>%
      dplyr::mutate(
        direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
        abs_ratio = abs(gene_ratio),
        afc_signed = ifelse(direction == "UP", afc_up, -abs(afc_down)),
        afc_signed = ifelse(is.na(afc_signed), 0, afc_signed),
        afc_dir = abs(afc_signed)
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

    plot_long
  })

  # Generate distinct colors for super-pathways (Level 1) — 3-mode panel
  get_l1_superpathway_colors <- reactive({
    req(l1_plot_data())
    superpaths <- unique(l1_plot_data()$super_pathway)
    if (length(superpaths) == 0) return(NULL)

    if (rv$l1_color_mode == "custom" && !is.null(rv$l1_custom_colors)) {
      custom <- rv$l1_custom_colors
      pal_colors <- auto_generate_colors(superpaths, palette = rv$l1_palette_name)
      colors <- sapply(superpaths, function(sp) {
        if (sp %in% names(custom) && !is.null(custom[[sp]])) custom[[sp]] else pal_colors[[sp]]
      })
      stats::setNames(colors, superpaths)
    } else if (rv$l1_color_mode == "highlight") {
      base <- if (!is.null(input$l1_base_color)) input$l1_base_color else "#cbd5e1"
      hl_sp <- if (!is.null(input$l1_highlight_sp)) input$l1_highlight_sp else superpaths[1]
      hl_color <- if (!is.null(input$l1_highlight_color)) input$l1_highlight_color else "#2563eb"
      opacity <- if (!is.null(input$l1_highlight_opacity)) input$l1_highlight_opacity / 100 else 0.3
      colors <- stats::setNames(rep(adjustcolor(base, alpha.f = opacity), length(superpaths)), superpaths)
      if (hl_sp %in% superpaths) colors[hl_sp] <- hl_color
      colors
    } else {
      auto_generate_colors(superpaths, palette = rv$l1_palette_name)
    }
  })

  # L1 palette swatch handlers
  lapply(afc_palette_names, function(pal) {
    observeEvent(input[[paste0("l1_swatch_", pal)]], {
      rv$l1_palette_name <- pal
    })
  })

  # L1 mode toggle handler
  observeEvent(input$l1_color_mode_js, {
    mode <- input$l1_color_mode_js
    rv$l1_color_mode <- mode
    if (mode == "highlight") {
      sp_names <- if (!is.null(l1_plot_data())) unique(l1_plot_data()$super_pathway) else character(0)
      current <- input$l1_highlight_sp
      selected <- if (!is.null(current) && current %in% sp_names) current else sp_names[1]
      updateSelectInput(session, "l1_highlight_sp", choices = sp_names, selected = selected)
    }
  })

  # L1 custom color pickers — native HTML5 color inputs (no JS init needed)
  output$l1_custom_colors_ui <- renderUI({
    rv$l1_color_mode
    rv$l1_palette_name
    pd <- tryCatch(l1_plot_data(), error = function(e) NULL)
    if (is.null(pd) || nrow(pd) == 0) return(tags$p("No pathways loaded.", style = "color:#94a3b8; font-size:12px;"))
    sp_names <- unique(pd$super_pathway)
    pal_colors <- auto_generate_colors(sp_names, palette = rv$l1_palette_name)
    custom <- rv$l1_custom_colors
    div(class = "afc-custom-grid",
      lapply(seq_along(sp_names), function(i) {
        sp <- sp_names[i]
        col <- if (!is.null(custom) && sp %in% names(custom)) custom[[sp]] else pal_colors[[sp]]
        div(class = "afc-custom-item",
          tags$label(sp),
          tags$input(type = "color", value = col,
            id = paste0("l1_cust_", i),
            style = "width:40px; height:28px; border:1px solid #cbd5e1; border-radius:4px; cursor:pointer; padding:1px;",
            onchange = sprintf("Shiny.setInputValue('l1_cust_%d', this.value)", i))
        )
      })
    )
  })
  outputOptions(output, "l1_custom_colors_ui", suspendWhenHidden = FALSE)

  observeEvent(input$l1_apply_custom, {
    sp_names <- if (!is.null(l1_plot_data())) unique(l1_plot_data()$super_pathway) else character(0)
    custom <- list()
    for (i in seq_along(sp_names)) {
      val <- input[[paste0("l1_cust_", i)]]
      if (!is.null(val)) custom[[sp_names[i]]] <- val
    }
    rv$l1_custom_colors <- custom
  })

  observeEvent(input$l1_reset_custom, {
    rv$l1_custom_colors <- NULL
    rv$l1_color_mode <- "palette"
    session$sendCustomMessage("afcColorModeSwitch", list(prefix = "l1", mode = "palette"))
  })

  # Initialize L1 palette swatches when data loads
  observe({
    req(l1_plot_data())
    sp_names <- unique(l1_plot_data()$super_pathway)
    palettes <- lapply(afc_palette_names, function(pal) {
      cols <- auto_generate_colors(sp_names, palette = pal)
      list(name = pal, colors = unname(cols))
    })
    session$sendCustomMessage("initPaletteSwatches",
      list(prefix = "l1", palettes = palettes, active = rv$l1_palette_name))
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
          "Gene Ratio: ", round(gene_ratio, 3), "<br>",
          "AFC: ", round(afc_signed, 2)
        )
      )

    p <- ggplot(plot_long, aes(x = super_pathway, y = gene_ratio,
                               text = hover_text)) +
      geom_hline(yintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_jitter(aes(color = super_pathway, size = afc_dir),
                  shape = 16, alpha = 0.7, width = 0.25) +
      scale_color_manual(values = sp_colors, name = "Super-pathways") +
      scale_size_continuous(range = c(2, 8), guide = "none") +
      labs(
        title = NULL,
        x = NULL,
        y = "Gene Ratio"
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
      geom_jitter(aes(color = super_pathway, size = afc_dir),
                  shape = 16, alpha = 0.7, width = 0.25) +
      scale_color_manual(values = sp_colors, name = "Super-pathways") +
      scale_size_continuous(range = c(2, 8), guide = "none") +
      labs(
        title = NULL,
        x = NULL,
        y = "Gene Ratio"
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
      dplyr::group_by(sub_pathway) %>%
      dplyr::summarise(total = sum(abs(display_value), na.rm = TRUE)) %>%
      dplyr::arrange(dplyr::desc(total)) %>%
      dplyr::pull(sub_pathway)

    data$sub_pathway <- factor(data$sub_pathway, levels = rev(subcat_order))

    max_val <- max(abs(data$display_value), na.rm = TRUE)
    if (is.na(max_val) || max_val == 0) max_val <- 1

    p <- ggplot(data, aes(x = group, y = sub_pathway, fill = display_value,
                          text = paste0(
                            "Sub-pathway: ", sub_pathway, "\n",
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
        low = "#6366f1", mid = "white", high = "#e11d48",
        midpoint = 0, limits = c(-max_val, max_val),
        name = "Value"
      )
    } else if (color_scale == "up") {
      p <- p + scale_fill_gradient(
        low = "white", high = "#e11d48",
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
    req(prioritized_all_groups())
    req(nrow(prioritized_all_groups()) > 0)

    plot_data <- prioritized_all_groups()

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

    subcat_summary <- plot_data %>%
      dplyr::group_by(sub_pathway, group) %>%
      dplyr::summarise(
        mean_gr = mean(gene_ratio, na.rm = TRUE),
        sum_gr = sum(gene_ratio, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      )

    if (nrow(subcat_summary) == 0) {
      return(plotly_empty() %>%
               layout(title = "No sub-pathways available"))
    }

    value_col <- input$l2_net_value
    subcat_summary$display_value <- subcat_summary[[value_col]]

    create_subpathway_heatmap(subcat_summary, value_col, input$l2_show_values,
                              color_scale = "diverging")
  })

  # Level 2: Upregulated Genes Heatmap
  output$l2_up_heatmap <- renderPlotly({
    req(prioritized_all_groups())
    req(nrow(prioritized_all_groups()) > 0)

    plot_data <- prioritized_all_groups()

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

    subcat_summary <- plot_data %>%
      dplyr::group_by(sub_pathway, group) %>%
      dplyr::summarise(
        mean_gr_up = mean(gene_ratio_up, na.rm = TRUE),
        sum_gr_up = sum(gene_ratio_up, na.rm = TRUE),
        n_pathways_up = sum(gene_ratio_up > 0, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      )

    if (nrow(subcat_summary) == 0) {
      return(plotly_empty() %>%
               layout(title = "No sub-pathways available"))
    }

    value_col <- input$l2_up_value
    subcat_summary$display_value <- subcat_summary[[value_col]]

    create_subpathway_heatmap(subcat_summary, value_col, input$l2_show_values,
                              color_scale = "up")
  })

  # Level 2: Downregulated Genes Heatmap
  output$l2_down_heatmap <- renderPlotly({
    req(prioritized_all_groups())
    req(nrow(prioritized_all_groups()) > 0)

    plot_data <- prioritized_all_groups()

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

    subcat_summary <- plot_data %>%
      dplyr::group_by(sub_pathway, group) %>%
      dplyr::summarise(
        mean_gr_down = mean(abs(gene_ratio_down), na.rm = TRUE),
        sum_gr_down = sum(abs(gene_ratio_down), na.rm = TRUE),
        n_pathways_down = sum(gene_ratio_down < 0, na.rm = TRUE),
        n_pathways = dplyr::n(),
        .groups = "drop"
      )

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
    req(prioritized_all_groups())
    req(input$lollipop_group)

    # Filter data
    plot_data <- prioritized_all_groups()[prioritized_all_groups()$group == input$lollipop_group, ]

    if (input$lollipop_superpathway != "all") {
      plot_data <- plot_data[plot_data$super_pathway == input$lollipop_superpathway, ]
    }

    if (nrow(plot_data) == 0) {
      return(plotly_empty() %>% layout(title = "No data for selected filters"))
    }

    # Reshape to long format for UP/DOWN
    plot_long <- plot_data %>%
      dplyr::select(super_pathway, pathway, gene_ratio_up, gene_ratio_down,
                    afc_up, afc_down) %>%
      tidyr::pivot_longer(
        cols = c(gene_ratio_up, gene_ratio_down),
        names_to = "direction",
        values_to = "gene_ratio"
      ) %>%
      dplyr::filter(
        (direction == "gene_ratio_up" & gene_ratio > 0) |
        (direction == "gene_ratio_down" & gene_ratio < 0)
      ) %>%
      dplyr::mutate(
        direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
        abs_ratio = abs(gene_ratio),
        afc_signed = ifelse(direction == "UP", afc_up, -abs(afc_down)),
        afc_signed = ifelse(is.na(afc_signed), 0, afc_signed),
        afc_dir = abs(afc_signed)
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

    # Select size metric based on toggle
    size_col <- if (!is.null(input$lollipop_size_metric) &&
                    input$lollipop_size_metric == "afc_dir") "afc_dir" else "abs_ratio"
    plot_long$point_size <- plot_long[[size_col]]
    size_label <- if (size_col == "afc_dir") "AFC (|log\u2082FC|)" else "Gene Ratio"

    # Create lollipop plot
    p <- ggplot(plot_long, aes(x = gene_ratio, y = pathway,
                               text = paste0(
                                 "Pathway: ", pathway, "\n",
                                 "Direction: ", direction, "\n",
                                 "Gene Ratio: ", round(gene_ratio, 3), "\n",
                                 "AFC: ", round(afc_signed, 2), "\n",
                                 "Super-pathway: ", super_pathway
                               ))) +
      geom_segment(aes(x = 0, xend = gene_ratio, y = pathway, yend = pathway),
                   color = "grey60", linewidth = 0.5) +
      geom_point(aes(size = point_size, color = direction), alpha = 0.8) +
      geom_vline(xintercept = 0, linetype = "dashed", color = "grey40") +
      scale_color_manual(values = c("UP" = "#e11d48", "DOWN" = "#6366f1")) +
      scale_size_continuous(range = c(3, 10), name = size_label) +
      labs(
        title = NULL,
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
  # Pathway Change (AFC Scatter) Plot
  # ============================================================

  # Reactive: base plot data for current group (QC-passed, Stage 1)
  afc_plot_data <- reactive({
    req(rv$combined_all, input$afc_group)
    req("afc" %in% colnames(rv$combined_all))
    rv$combined_all %>%
      dplyr::filter(as.character(group) == input$afc_group) %>%
      dplyr::filter(!is.na(afc), !is.na(agr), agr > 0)
  })

  # Reactive: enriched pathways (Stage 2 — AGR + AFC floor)
  enriched_data <- reactive({
    pd <- afc_plot_data()
    req(nrow(pd) > 0)
    agr_floor <- if (!is.null(input$expert_agr_floor)) input$expert_agr_floor else 0.2
    afc_floor <- if (!is.null(input$expert_afc_floor)) input$expert_afc_floor else 0.5
    pd %>% dplyr::filter(agr >= agr_floor, afc >= afc_floor)
  })

  # Reactive: prioritized pathways (Stage 3 — percentile filter on enriched)
  prioritized_data <- reactive({
    ed <- enriched_data()
    req(nrow(ed) > 0)
    pctl <- if (!is.null(input$afc_percentile)) input$afc_percentile else 75
    agr_cutoff <- stats::quantile(ed$agr, probs = pctl / 100, na.rm = TRUE)
    afc_cutoff <- stats::quantile(ed$afc, probs = pctl / 100, na.rm = TRUE)
    ed %>% dplyr::filter(agr >= agr_cutoff, afc >= afc_cutoff)
  })

  # Reactive: prioritized data across ALL groups (for heatmaps/lollipops)
  prioritized_all_groups <- reactive({
    req(rv$combined_all)
    req("afc" %in% colnames(rv$combined_all))
    agr_floor <- if (!is.null(input$expert_agr_floor)) input$expert_agr_floor else 0.2
    afc_floor <- if (!is.null(input$expert_afc_floor)) input$expert_afc_floor else 0.5
    pctl <- if (!is.null(input$afc_percentile)) input$afc_percentile else 75

    # Stage 1: already QC-gated in rv$combined_all
    base <- rv$combined_all %>%
      dplyr::filter(!is.na(afc), !is.na(agr), agr > 0)

    # Stage 2: enrichment cutoff
    enriched <- base %>%
      dplyr::filter(agr >= agr_floor, afc >= afc_floor)

    if (nrow(enriched) == 0) return(enriched)

    # Stage 3: percentile within each group
    enriched %>%
      dplyr::group_by(group) %>%
      dplyr::filter(
        agr >= stats::quantile(agr, probs = pctl / 100, na.rm = TRUE),
        afc >= stats::quantile(afc, probs = pctl / 100, na.rm = TRUE)
      ) %>%
      dplyr::ungroup()
  })

  # ============================================================
  # Cross-Comparison Module — Server
  # ============================================================

  # ── Data reactive: pivot prioritized data wide for pairwise comparison ──
  cross_compare_data <- reactive({
    req(input$cc_group_x, input$cc_group_y, input$cc_metric)
    pdata <- prioritized_all_groups()
    req(nrow(pdata) > 0)

    build_comparison_table(pdata, input$cc_group_x, input$cc_group_y, input$cc_metric)
  })

  # ── Correlations reactive (overall + per super-pathway) ──
  cc_correlations <- reactive({
    req(cross_compare_data())
    compute_correlations(cross_compare_data())
  })

  # ── Populate SP filter dropdown when comparison data changes ──
  observeEvent(cross_compare_data(), {
    wide <- cross_compare_data()
    sps <- sort(unique(wide$super_pathway[wide$presence == "both"]))
    choices <- c("All Pathways" = "")
    if (length(sps) > 0) {
      choices <- c(choices, stats::setNames(sps, sps))
    }
    updateSelectInput(session, "cc_sp_filter", choices = choices, selected = "")
  })

  # ── Filtered comparison data (by SP filter) ──
  cc_filtered_data <- reactive({
    wide <- cross_compare_data()
    sp <- input$cc_sp_filter
    if (!is.null(sp) && nchar(sp) > 0) {
      wide <- wide %>% dplyr::filter(super_pathway == sp)
    }
    wide
  })

  # ── Conditional output: do we have >=2 groups? ──
  output$cc_has_groups <- reactive({ length(rv$groups) >= 2 })
  outputOptions(output, "cc_has_groups", suspendWhenHidden = FALSE)

  # ── Populate group dropdowns when groups change ──
  observeEvent(rv$groups, {
    grps <- rv$groups
    if (length(grps) >= 2) {
      updateSelectInput(session, "cc_group_x", choices = grps, selected = grps[1])
      updateSelectInput(session, "cc_group_y", choices = grps, selected = grps[2])
      session$sendCustomMessage("toggleCompareTab", list(show = TRUE))
    } else {
      session$sendCustomMessage("toggleCompareTab", list(show = FALSE))
    }
  })

  # ── Swap button ──
  observeEvent(input$cc_swap_groups, {
    old_x <- input$cc_group_x
    old_y <- input$cc_group_y
    updateSelectInput(session, "cc_group_x", selected = old_y)
    updateSelectInput(session, "cc_group_y", selected = old_x)
  })

  # ── Scatter plot ──
  output$cc_scatter_plot <- plotly::renderPlotly({
    req(cross_compare_data())
    wide <- cc_filtered_data()

    shared <- wide %>% dplyr::filter(presence == "both")
    x_only <- wide %>% dplyr::filter(presence == "x_only")
    y_only <- wide %>% dplyr::filter(presence == "y_only")

    metric_label <- switch(input$cc_metric,
      "afc" = "AFC", "afc_up" = "AFC-UP", "afc_down" = "AFC-DOWN",
      "agr" = "AGR", "pis" = "PIS")

    if (input$cc_color_by == "super_pathway") {
      color_col <- "super_pathway"
      colors <- sp_colors_reactive()
    } else {
      shared <- shared %>% dplyr::mutate(
        quadrant = dplyr::case_when(
          x_val > y_val * 1.2 ~ paste0("Higher in ", input$cc_group_x),
          y_val > x_val * 1.2 ~ paste0("Higher in ", input$cc_group_y),
          TRUE ~ "Similar"
        )
      )
      color_col <- "quadrant"
      colors <- c(
        setNames("#e11d48", paste0("Higher in ", input$cc_group_x)),
        setNames("#6366f1", paste0("Higher in ", input$cc_group_y)),
        "Similar" = "#94a3b8"
      )
    }

    shared$tooltip <- paste0(
      "<b>", shared$pathway, "</b><br>",
      shared$super_pathway, "<br>",
      input$cc_group_x, ": ", round(shared$x_val, 3), "<br>",
      input$cc_group_y, ": ", round(shared$y_val, 3)
    )

    all_vals <- c(shared$x_val, shared$y_val, x_only$x_val, y_only$y_val)
    axis_max <- max(all_vals, na.rm = TRUE) * 1.1

    p <- ggplot2::ggplot(shared, ggplot2::aes(x = x_val, y = y_val,
        color = .data[[color_col]], text = tooltip)) +
      ggplot2::geom_abline(slope = 1, intercept = 0,
        linetype = "solid", color = "#cbd5e1", linewidth = 0.7) +
      ggplot2::geom_point(size = 2.5, alpha = 0.75) +
      ggplot2::scale_color_manual(values = colors) +
      ggplot2::labs(
        x = paste0(metric_label, " \u2014 ", input$cc_group_x),
        y = paste0(metric_label, " \u2014 ", input$cc_group_y),
        color = NULL
      ) +
      ggplot2::coord_fixed(ratio = 1) +
      ggplot2::theme_minimal(base_size = 12) +
      ggplot2::theme(
        legend.position = "bottom",
        panel.grid.minor = ggplot2::element_blank()
      )

    if (nrow(x_only) > 0) {
      p <- p + ggplot2::geom_rug(
        data = x_only, ggplot2::aes(x = x_val, y = NULL),
        sides = "b", color = "#94a3b8", alpha = 0.5, inherit.aes = FALSE
      )
    }
    if (nrow(y_only) > 0) {
      p <- p + ggplot2::geom_rug(
        data = y_only, ggplot2::aes(x = NULL, y = y_val),
        sides = "l", color = "#94a3b8", alpha = 0.5, inherit.aes = FALSE
      )
    }

    plotly::ggplotly(p, tooltip = "text") %>%
      plotly::layout(
        legend = list(orientation = "h", y = -0.15),
        annotations = list(
          list(x = 0.95, y = 0.02, xref = "paper", yref = "paper",
            text = paste0("| = ", input$cc_group_x, " only"),
            showarrow = FALSE, font = list(size = 10, color = "#94a3b8")),
          list(x = 0.02, y = 0.95, xref = "paper", yref = "paper",
            text = paste0("\u2014 = ", input$cc_group_y, " only"),
            showarrow = FALSE, font = list(size = 10, color = "#94a3b8")),
          list(x = 0.85, y = 0.78, xref = "paper", yref = "paper",
            text = "Agreement (x = y)",
            showarrow = FALSE, font = list(size = 10, color = "#cbd5e1"),
            textangle = 0)
        )
      ) %>%
      htmlwidgets::onRender("
        function(el) {
          el.on('plotly_legendclick', function(data) {
            var traceName = data.data[data.curveNumber].name;
            var selectize = document.getElementById('cc_sp_filter').selectize;
            if (selectize) selectize.setValue(traceName);
            return false;
          });
        }
      ")
  })

  # ── Summary stats panel ──
  output$cc_summary_stats <- renderUI({
    req(cross_compare_data())
    fdata <- cc_filtered_data()
    cors <- cc_correlations()

    sp <- input$cc_sp_filter
    sp_label <- if (!is.null(sp) && nchar(sp) > 0) sp else "All Pathways"

    n_shared <- sum(fdata$presence == "both", na.rm = TRUE)
    n_x_only <- sum(fdata$presence == "x_only", na.rm = TRUE)
    n_y_only <- sum(fdata$presence == "y_only", na.rm = TRUE)

    # Get correlation for selected SP
    cor_row <- cors[cors$super_pathway == sp_label, , drop = FALSE]
    cor_val <- if (nrow(cor_row) > 0 && !is.na(cor_row$r[1])) {
      round(cor_row$r[1], 3)
    } else "N/A"
    ccc_val <- if (nrow(cor_row) > 0 && !is.na(cor_row$ccc[1])) {
      round(cor_row$ccc[1], 3)
    } else "N/A"
    p_val <- if (nrow(cor_row) > 0 && !is.na(cor_row$p_value[1])) {
      signif(cor_row$p_value[1], 3)
    } else "N/A"

    filter_ui <- if (!is.null(sp) && nchar(sp) > 0) {
      tags$div(class = "cc-stat-row", style = "margin-bottom: 8px;",
        tags$span(style = "color: #2563eb; font-weight: 600; font-size: 13px;",
                  sp_label),
        tags$a(href = "#", style = "font-size: 11px; margin-left: 8px; color: #94a3b8;",
               onclick = "var s = document.getElementById('cc_sp_filter').selectize; if(s) s.setValue(''); return false;",
               "Clear filter")
      )
    } else NULL

    tagList(
      filter_ui,
      tags$div(class = "cc-stat-row",
        tags$span("Shared pathways:"), tags$strong(n_shared)),
      tags$div(class = "cc-stat-row",
        tags$span(paste0(input$cc_group_x, " only:")), tags$strong(n_x_only)),
      tags$div(class = "cc-stat-row",
        tags$span(paste0(input$cc_group_y, " only:")), tags$strong(n_y_only)),
      tags$hr(),
      tags$div(class = "cc-stat-row",
        tags$span("Agreement (CCC):"), tags$strong(ccc_val)),
      tags$div(class = "cc-stat-row",
        tags$span("Correlation (r):"), tags$strong(cor_val)),
      tags$div(class = "cc-stat-row",
        tags$span("p-value:"), tags$strong(p_val))
    )
  })

  # ── Top differences diverging bar chart ──
  output$cc_diff_bar <- plotly::renderPlotly({
    req(cross_compare_data())
    sp_filter <- if (!is.null(input$cc_sp_filter) && nchar(input$cc_sp_filter) > 0) {
      input$cc_sp_filter
    } else NULL
    shared <- compute_top_differences(cross_compare_data(), n_top = 15, super_pathway = sp_filter)

    req(nrow(shared) > 0)

    shared$diff <- shared$difference
    shared$pathway <- factor(shared$pathway, levels = shared$pathway[order(shared$diff)])

    p <- ggplot2::ggplot(shared, ggplot2::aes(x = diff, y = pathway,
        fill = ifelse(diff > 0, input$cc_group_x, input$cc_group_y))) +
      ggplot2::geom_col(alpha = 0.85) +
      ggplot2::scale_fill_manual(values = c(
        setNames("#e11d48", input$cc_group_x),
        setNames("#6366f1", input$cc_group_y)
      )) +
      ggplot2::labs(x = paste0("\u0394 ", switch(input$cc_metric,
        "afc" = "AFC", "afc_up" = "AFC-UP", "afc_down" = "AFC-DOWN",
        "agr" = "AGR", "pis" = "PIS")), y = NULL, fill = NULL) +
      ggplot2::theme_minimal(base_size = 10) +
      ggplot2::theme(legend.position = "none")

    plotly::ggplotly(p, tooltip = c("x", "y")) %>%
      plotly::layout(margin = list(l = 120))
  })

  # ── Download handler (PDF) ──
  output$cc_download_plot <- downloadHandler(
    filename = function() {
      paste0("cross_compare_", input$cc_group_x, "_vs_", input$cc_group_y,
             "_", input$cc_metric, ".pdf")
    },
    content = function(file) {
      wide <- cross_compare_data()
      shared <- wide %>% dplyr::filter(presence == "both")
      metric_label <- switch(input$cc_metric,
        "afc" = "AFC", "afc_up" = "AFC-UP", "afc_down" = "AFC-DOWN",
        "agr" = "AGR", "pis" = "PIS")
      colors <- sp_colors_reactive()

      p <- ggplot2::ggplot(shared, ggplot2::aes(x = x_val, y = y_val,
          color = super_pathway)) +
        ggplot2::geom_abline(slope = 1, intercept = 0,
          linetype = "solid", color = "#cbd5e1", linewidth = 0.7) +
        ggplot2::annotate("text", x = Inf, y = Inf, label = "Agreement (x = y)",
          hjust = 1.1, vjust = 1.5, size = 3.5, color = "#94a3b8") +
        ggplot2::geom_point(size = 2, alpha = 0.75) +
        ggplot2::scale_color_manual(values = colors) +
        ggplot2::labs(
          x = paste0(metric_label, " \u2014 ", input$cc_group_x),
          y = paste0(metric_label, " \u2014 ", input$cc_group_y)
        ) +
        ggplot2::coord_fixed(ratio = 1) +
        ggplot2::theme_minimal(base_size = 12)

      ggplot2::ggsave(file, p, width = 8, height = 8)
    }
  )

  # ── CSV download handler ──
  output$cc_download_csv <- downloadHandler(
    filename = function() {
      paste0("cross_compare_", input$cc_group_x, "_vs_", input$cc_group_y,
             "_", input$cc_metric, ".csv")
    },
    content = function(file) {
      metric_label <- switch(input$cc_metric,
        "afc" = "AFC", "afc_up" = "AFC-UP", "afc_down" = "AFC-DOWN",
        "agr" = "AGR", "pis" = "PIS")
      export_df <- format_comparison_export(
        cross_compare_data(), cc_correlations(),
        input$cc_group_x, input$cc_group_y, metric_label
      )
      utils::write.csv(export_df, file, row.names = FALSE)
    }
  )

  # ============================================================
  # Gene Concordance Module — Server
  # ============================================================

  # ── Core reactive: gene-level concordance scores ──
  cc_gene_concordance <- reactive({
    req(input$cc_group_x, input$cc_group_y)
    req(rv$de_data_std)
    pdata <- prioritized_all_groups()
    req(nrow(pdata) > 0)

    compute_gene_concordance(
      pdata, rv$de_data_std,
      input$cc_group_x, input$cc_group_y
    )
  })

  # ── Aggregated pathway-level PGCS ──
  cc_pgcs_data <- reactive({
    gc <- cc_gene_concordance()
    req(nrow(gc) > 0)
    aggregate_gene_concordance(gc)
  })

  # ── SP-level concordance reactive ──
  cc_sp_concordance <- reactive({
    gc <- cc_gene_concordance()
    req(nrow(gc) > 0)
    aggregate_sp_concordance(gc)
  })

  # ── Summary stats panel ──
  output$cc_gc_summary <- renderUI({
    gc <- tryCatch(cc_gene_concordance(), error = function(e) data.frame())
    if (nrow(gc) == 0) return(tags$p(style = "color: #94a3b8;", "No shared genes found"))

    agg <- cc_pgcs_data()
    sp_agg <- tryCatch(cc_sp_concordance(), error = function(e) data.frame())

    # Deduplicate: one gene can appear in multiple pathways with same GCS.
    gc$gene_upper <- toupper(gc$gene)
    gc <- gc[order(-abs(gc$gcs)), ]
    gc_unique <- gc[!duplicated(gc$gene_upper), ]

    n_genes <- nrow(gc_unique)
    n_conc <- sum(gc_unique$concordance_type == "concordant")
    n_disc <- sum(gc_unique$concordance_type == "discordant")
    n_uniq <- sum(gc_unique$concordance_type == "unique")
    n_shared <- n_conc + n_disc
    n_weak <- sum(gc_unique$is_weak & gc_unique$concordance_type != "unique")
    pct_conc <- if (n_shared > 0) round(n_conc / n_shared * 100, 1) else NA
    gene_overlap <- round(n_shared / n_genes * 100, 1)

    # Breakdown: group-unique genes
    n_only_x <- sum(gc_unique$fc_g1 != 0 & gc_unique$fc_g2 == 0)
    n_only_y <- sum(gc_unique$fc_g1 == 0 & gc_unique$fc_g2 != 0)

    group_x_name <- input$cc_group_x
    group_y_name <- input$cc_group_y

    # Overall GCS across pathway-level PGCS values (respects aggregation toggle)
    metric_label <- input$cc_gc_aggregation
    metric_col <- if (metric_label == "median") "pgcs_median" else "pgcs_mean"
    agg_fn <- if (metric_label == "median") stats::median else mean
    overall_gcs <- round(agg_fn(agg[[metric_col]], na.rm = TRUE), 3)

    best_pw <- agg$pathway[which.max(agg$pgcs_mean)]
    worst_pw <- agg$pathway[which.min(agg$pgcs_mean)]

    # Unique ID for the expandable breakdown
    expand_id <- "gc_gene_breakdown"

    tagList(
      # All DE genes (union) — clickable to expand breakdown
      tags$div(class = "gc-stat-row", style = "cursor: pointer;",
        onclick = paste0("var el = document.getElementById('", expand_id, "'); el.style.display = el.style.display === 'none' ? 'block' : 'none';"),
        tags$span(class = "gc-stat-label", "All DE genes (union):"),
        tags$span(class = "gc-stat-value",
          format(n_genes, big.mark = ","),
          tags$span(style = "font-size: 9px; color: #94a3b8; margin-left: 4px;", "\u25BC"))),
      # Hidden breakdown
      tags$div(id = expand_id, style = "display: none; padding-left: 12px; margin-bottom: 4px; border-left: 2px solid #e2e8f0;",
        tags$div(style = "font-size: 11px; color: #64748b; line-height: 1.6;",
          tags$div(paste0("Shared: ", format(n_shared, big.mark = ","))),
          tags$div(paste0("Only in ", group_x_name, ": ", format(n_only_x, big.mark = ","))),
          tags$div(paste0("Only in ", group_y_name, ": ", format(n_only_y, big.mark = ","))))),
      tags$div(class = "gc-stat-row",
        tags$span(class = "gc-stat-label", "Shared genes:"),
        tags$span(class = "gc-stat-value", n_shared)),
      tags$div(class = "gc-stat-row",
        tags$span(class = "gc-stat-label", "Concordant:"),
        tags$span(class = "gc-stat-value gc-concordant",
          paste0(n_conc, if (!is.na(pct_conc)) paste0(" (", pct_conc, "%)") else ""))),
      tags$div(class = "gc-stat-row",
        tags$span(class = "gc-stat-label", "Discordant:"),
        tags$span(class = "gc-stat-value gc-discordant", n_disc)),
      tags$div(class = "gc-stat-row",
        tags$span(class = "gc-stat-label", "Weak (|GCS| < 0.1):"),
        tags$span(class = "gc-stat-value", n_weak)),
      tags$div(class = "gc-stat-row",
        tags$span(class = "gc-stat-label", "Gene Overlap:"),
        tags$span(class = "gc-stat-value", paste0(gene_overlap, "%"))),
      tags$hr(style = "margin: 8px 0; border-color: #e2e8f0;"),
      tags$div(class = "gc-stat-row",
        tags$span(class = "gc-stat-label", paste0("GCS (", metric_label, "):")),
        tags$span(class = "gc-stat-value", style = paste0("font-weight: 600; color: ",
          if (overall_gcs >= 0) "#10b981" else "#f59e0b", ";"), overall_gcs)),
      tags$div(class = "gc-stat-row",
        tags$span(class = "gc-stat-label", "Most concordant:"),
        tags$span(class = "gc-stat-value", style = "font-size: 11px;",
          substr(best_pw, 1, 30))),
      tags$div(class = "gc-stat-row",
        tags$span(class = "gc-stat-label", "Most discordant:"),
        tags$span(class = "gc-stat-value", style = "font-size: 11px;",
          substr(worst_pw, 1, 30)))
    )
  })

  # ── PGCS Diverging Lollipop — Top 10 concordant + Top 10 discordant ──
  output$cc_pgcs_lollipop <- plotly::renderPlotly({
    agg <- cc_pgcs_data()
    req(nrow(agg) > 0)

    metric_col <- if (input$cc_gc_aggregation == "median") "pgcs_median" else "pgcs_mean"
    agg$pgcs <- agg[[metric_col]]

    # Select top 10 concordant + top 10 discordant
    agg_sorted <- agg[order(agg$pgcs), ]
    discordant <- utils::head(agg_sorted[agg_sorted$pgcs < 0, ], 10)
    concordant <- utils::tail(agg_sorted[agg_sorted$pgcs >= 0, ], 10)
    agg <- rbind(discordant, concordant)

    if (nrow(agg) == 0) return(plotly::plotly_empty())

    agg <- agg[order(agg$pgcs), ]
    agg$pathway <- factor(agg$pathway, levels = agg$pathway)
    agg$type_label <- ifelse(agg$pgcs >= 0, "Concordant", "Discordant")

    p <- ggplot2::ggplot(agg, ggplot2::aes(
      x = pgcs, y = pathway, color = type_label,
      text = paste0(
        "<b>", pathway, "</b><br>",
        "Super-Pathway: ", super_pathway, "<br>",
        "PGCS (", input$cc_gc_aggregation, "): ", round(pgcs, 3), "<br>",
        "Shared: ", n_shared_genes, " | Unique: ", n_unique, "<br>",
        "Concordant: ", n_concordant, " | Discordant: ", n_discordant, "<br>",
        "Gene Overlap: ", round(gene_overlap * 100, 1), "%"
      )
    )) +
      ggplot2::geom_segment(ggplot2::aes(x = 0, xend = pgcs, y = pathway, yend = pathway),
        color = "#cbd5e1", linewidth = 0.5) +
      ggplot2::geom_point(ggplot2::aes(size = n_shared_genes), alpha = 0.85) +
      ggplot2::scale_color_manual(values = c("Concordant" = "#10b981", "Discordant" = "#f59e0b")) +
      ggplot2::scale_size_continuous(range = c(3, 10), guide = "none") +
      ggplot2::geom_vline(xintercept = 0, linetype = "dashed", color = "#94a3b8", linewidth = 0.4) +
      ggplot2::labs(x = paste0("PGCS (", input$cc_gc_aggregation, ")"),
                    y = NULL, color = NULL) +
      ggplot2::theme_minimal(base_size = 12) +
      ggplot2::theme(
        panel.grid.major.y = ggplot2::element_blank(),
        panel.grid.minor = ggplot2::element_blank(),
        axis.text.y = ggplot2::element_text(size = 9),
        legend.position = "top"
      )

    plotly::ggplotly(p, tooltip = "text", source = "pgcs_lollipop") %>%
      plotly::layout(
        hoverlabel = list(bgcolor = "white", font = list(size = 12)),
        legend = list(orientation = "h", x = 0.5, xanchor = "center", y = 1.05)
      ) %>%
      plotly::config(displayModeBar = FALSE)
  })

  # ── Update SP filter dropdown when concordance data changes ──
  observeEvent(cc_sp_concordance(), {
    sp_agg <- cc_sp_concordance()
    sps <- sp_agg$super_pathway
    updateSelectInput(session, "cc_gc_sp_filter",
      choices = c("Select a super-pathway..." = "", stats::setNames(sps, sps)),
      selected = "")
  })

  # ── Click SP summary card to select super-pathway ──
  observeEvent(input$cc_gc_sp_click, {
    updateSelectInput(session, "cc_gc_sp_filter", selected = input$cc_gc_sp_click)
  })

  # ── Reactive: selected pathway for detail panel ──
  rv_gc_selected_pathway <- reactiveVal(NULL)

  # Click SP lollipop dot to select pathway for detail
  observeEvent(plotly::event_data("plotly_click", source = "sp_lollipop"), {
    click <- plotly::event_data("plotly_click", source = "sp_lollipop")
    if (!is.null(click)) {
      pw <- click$key
      if (!is.null(pw) && nchar(pw) > 0) {
        rv_gc_selected_pathway(pw)
      }
    }
  })

  # Clear selection when SP filter changes
  observeEvent(input$cc_gc_sp_filter, {
    rv_gc_selected_pathway(NULL)
  })

  # Output flag for conditionalPanel
  output$cc_gc_has_detail <- reactive({
    !is.null(rv_gc_selected_pathway())
  })
  outputOptions(output, "cc_gc_has_detail", suspendWhenHidden = FALSE)

  # ── SP Lollipop: pathways within selected super-pathway ──
  output$cc_sp_lollipop <- plotly::renderPlotly({
    agg <- cc_pgcs_data()
    sp <- input$cc_gc_sp_filter
    req(nrow(agg) > 0, !is.null(sp), nchar(sp) > 0)

    metric_col <- if (input$cc_gc_aggregation == "median") "pgcs_median" else "pgcs_mean"
    agg$pgcs <- agg[[metric_col]]

    # Filter to selected super-pathway
    agg <- agg[agg$super_pathway == sp, ]
    if (nrow(agg) == 0) return(plotly::plotly_empty())

    agg <- agg[order(agg$pgcs), ]
    agg$pathway <- factor(agg$pathway, levels = agg$pathway)
    agg$type_label <- ifelse(agg$pgcs >= 0, "Concordant", "Discordant")

    p <- ggplot2::ggplot(agg, ggplot2::aes(
      x = pgcs, y = pathway, color = type_label, key = pathway,
      text = paste0(
        "<b>", pathway, "</b><br>",
        "PGCS (", input$cc_gc_aggregation, "): ", round(pgcs, 3), "<br>",
        "Shared: ", n_shared_genes, " | Unique: ", n_unique, "<br>",
        "Concordant: ", n_concordant, " | Discordant: ", n_discordant, "<br>",
        "Gene Overlap: ", round(gene_overlap * 100, 1), "%",
        "<br><i>Click to view gene detail</i>"
      )
    )) +
      ggplot2::geom_segment(ggplot2::aes(x = 0, xend = pgcs, y = pathway, yend = pathway),
        color = "#cbd5e1", linewidth = 0.5) +
      ggplot2::geom_point(ggplot2::aes(size = n_shared_genes), alpha = 0.85) +
      ggplot2::scale_color_manual(values = c("Concordant" = "#10b981", "Discordant" = "#f59e0b")) +
      ggplot2::scale_size_continuous(range = c(3, 10), guide = "none") +
      ggplot2::geom_vline(xintercept = 0, linetype = "dashed", color = "#94a3b8", linewidth = 0.4) +
      ggplot2::labs(x = paste0("PGCS (", input$cc_gc_aggregation, ")"),
                    y = NULL, color = NULL) +
      ggplot2::theme_minimal(base_size = 12) +
      ggplot2::theme(
        panel.grid.major.y = ggplot2::element_blank(),
        panel.grid.minor = ggplot2::element_blank(),
        axis.text.y = ggplot2::element_text(size = 9),
        legend.position = "top"
      )

    plotly::ggplotly(p, tooltip = "text", source = "sp_lollipop") %>%
      plotly::layout(
        hoverlabel = list(bgcolor = "white", font = list(size = 12)),
        legend = list(orientation = "h", x = 0.5, xanchor = "center", y = 1.05)
      ) %>%
      plotly::config(displayModeBar = FALSE)
  })

  # ── Pathway detail header ──
  output$cc_gc_detail_header <- renderUI({
    pw <- rv_gc_selected_pathway()
    req(pw)
    gc <- cc_gene_concordance()
    detail <- gc[gc$pathway == pw, ]
    n <- nrow(detail)
    n_conc <- sum(detail$concordance_type == "concordant")
    n_disc <- sum(detail$concordance_type == "discordant")
    n_shared <- n_conc + n_disc
    n_total <- nrow(detail)
    overlap_pct <- if (n_total > 0) round(n_shared / n_total * 100, 1) else 0
    # PGCS from shared genes only
    shared_gcs <- detail$gcs[detail$concordance_type != "unique"]
    mean_gcs <- if (length(shared_gcs) > 0) round(mean(shared_gcs, na.rm = TRUE), 3) else NA

    tagList(
      tags$div(style = "margin-bottom: 16px;",
        tags$h4(style = "margin: 0 0 4px; font-size: 16px; font-weight: 600; color: #0f172a;", pw),
        tags$div(style = "display: flex; gap: 16px; font-size: 13px; color: #64748b;",
          tags$span(paste0(n_total, " genes (", n_shared, " shared)")),
          tags$span(class = "gc-concordant", paste0(n_conc, " concordant")),
          tags$span(class = "gc-discordant", paste0(n_disc, " discordant")),
          tags$span(paste0("Overlap: ", overlap_pct, "%")),
          tags$span(paste0("Mean GCS: ", mean_gcs))
        )
      )
    )
  })

  # Helper: build diverging FC bar chart for one group
  build_fc_bar_chart <- function(detail, group_name, fc_col, group_label) {
    if (nrow(detail) == 0) return(plotly::plotly_empty())

    df <- data.frame(
      gene = detail$gene,
      fc = detail[[fc_col]],
      gcs = detail$gcs,
      concordance_type = detail$concordance_type,
      stringsAsFactors = FALSE
    )
    df <- df[!is.na(df$fc), ]
    if (nrow(df) == 0) return(plotly::plotly_empty())

    # Sort by FC
    df <- df[order(df$fc), ]
    df$gene <- factor(df$gene, levels = df$gene)

    max_abs_gcs <- max(abs(df$gcs), na.rm = TRUE)
    if (max_abs_gcs == 0) max_abs_gcs <- 1

    p <- ggplot2::ggplot(df, ggplot2::aes(
      x = gene, y = fc, fill = gcs,
      text = paste0(
        "<b>", gene, "</b><br>",
        "log2FC: ", round(fc, 3), "<br>",
        "GCS: ", round(gcs, 3), "<br>",
        concordance_type
      )
    )) +
      ggplot2::geom_col(alpha = 0.85, width = 0.7) +
      ggplot2::geom_hline(yintercept = 0, color = "#334155", linewidth = 0.4) +
      ggplot2::scale_fill_gradient2(
        low = "#6366f1", mid = "#94a3b8", high = "#e11d48",
        midpoint = 0, limits = c(-max_abs_gcs, max_abs_gcs),
        name = "GCS"
      ) +
      ggplot2::labs(
        title = group_label,
        x = NULL, y = "log2FC"
      ) +
      ggplot2::coord_flip() +
      ggplot2::theme_minimal(base_size = 11) +
      ggplot2::theme(
        plot.title = ggplot2::element_text(size = 13, face = "bold", color = "#0f172a"),
        panel.grid.major.y = ggplot2::element_blank(),
        panel.grid.minor = ggplot2::element_blank(),
        legend.position = "bottom",
        legend.key.width = ggplot2::unit(1, "cm"),
        axis.text.y = ggplot2::element_text(size = 8)
      )

    plotly::ggplotly(p, tooltip = "text") %>%
      plotly::layout(hoverlabel = list(bgcolor = "white", font = list(size = 12))) %>%
      plotly::config(displayModeBar = FALSE)
  }

  # ── FC bar chart: Group X ──
  output$cc_gc_fc_chart_g1 <- plotly::renderPlotly({
    pw <- rv_gc_selected_pathway()
    req(pw)
    detail <- cc_gene_concordance()
    detail <- detail[detail$pathway == pw, ]
    req(nrow(detail) > 0)
    build_fc_bar_chart(detail, input$cc_group_x, "fc_g1", input$cc_group_x)
  })

  # ── FC bar chart: Group Y ──
  output$cc_gc_fc_chart_g2 <- plotly::renderPlotly({
    pw <- rv_gc_selected_pathway()
    req(pw)
    detail <- cc_gene_concordance()
    detail <- detail[detail$pathway == pw, ]
    req(nrow(detail) > 0)
    build_fc_bar_chart(detail, input$cc_group_y, "fc_g2", input$cc_group_y)
  })

  # ── Super-Pathway Concordance Summary (sidebar) ──
  output$cc_sp_concordance_summary <- renderUI({
    sp_agg <- tryCatch(cc_sp_concordance(), error = function(e) data.frame())
    if (nrow(sp_agg) == 0) return(tags$p(style = "color: #94a3b8;", "No data"))

    # Grid layout: 3 columns of SP cards
    sp_cards <- lapply(seq_len(nrow(sp_agg)), function(i) {
      row <- sp_agg[i, ]
      pct <- if (!is.na(row$pct_concordant)) round(row$pct_concordant * 100, 0) else 0
      overlap_pct <- round(row$gene_overlap * 100, 0)
      sp_gcs <- if (input$cc_gc_aggregation == "median") row$sp_pgcs_median else row$sp_pgcs_mean
      bar_color <- if (sp_gcs >= 0) "#10b981" else "#f59e0b"

      tags$div(
        style = "background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 12px; cursor: pointer; transition: border-color 0.15s, box-shadow 0.15s;",
        onmouseover = "this.style.borderColor='#2563eb'; this.style.boxShadow='0 0 0 1px #2563eb';",
        onmouseout = "this.style.borderColor='#e2e8f0'; this.style.boxShadow='none';",
        onclick = paste0("Shiny.setInputValue('cc_gc_sp_click', '", gsub("'", "\\\\'", row$super_pathway), "', {priority: 'event'});"),
        tags$div(style = "font-size: 12px; font-weight: 600; color: #0f172a; margin-bottom: 6px; line-height: 1.3;",
          row$super_pathway),
        tags$div(style = "display: flex; justify-content: space-between; font-size: 11px; color: #64748b;",
          tags$span(paste0(row$n_pathways, " pathways")),
          tags$span(paste0(row$n_union, " genes (", row$n_shared_genes, " shared)")),
          tags$span(style = paste0("font-weight: 600; color: ", bar_color, ";"),
            paste0("GCS: ", round(if (input$cc_gc_aggregation == "median") row$sp_pgcs_median else row$sp_pgcs_mean, 3)))
        ),
        # Concordance bar
        tags$div(style = "display: flex; align-items: center; gap: 6px; margin-top: 6px;",
          tags$span(style = "font-size: 9px; color: #64748b; min-width: 32px;",
            paste0(pct, "%")),
          tags$div(style = "flex: 1; background: #e2e8f0; border-radius: 3px; height: 5px; overflow: hidden;",
            tags$div(style = paste0(
              "width: ", pct, "%; height: 100%; border-radius: 3px; background: ", bar_color, ";")))
        ),
        # Overlap bar
        tags$div(style = "display: flex; align-items: center; gap: 6px; margin-top: 3px;",
          tags$span(style = "font-size: 9px; color: #64748b; min-width: 32px;",
            paste0(overlap_pct, "%")),
          tags$div(style = "flex: 1; background: #e2e8f0; border-radius: 3px; height: 5px; overflow: hidden;",
            tags$div(style = paste0(
              "width: ", overlap_pct, "%; height: 100%; border-radius: 3px; background: #6366f1;")))
        ),
        # Labels for bars
        tags$div(style = "display: flex; justify-content: space-between; font-size: 9px; color: #94a3b8; margin-top: 2px;",
          tags$span(""),
          tags$div(style = "display: flex; gap: 10px;",
            tags$span(style = paste0("color: ", bar_color, ";"), "Concordance"),
            tags$span(style = "color: #6366f1;", "Overlap"))
        ),
        tags$div(style = "display: flex; gap: 8px; font-size: 10px; margin-top: 5px;",
          tags$span(style = "color: #10b981;",
            paste0(row$n_concordant, " concordant",
              if (row$n_weak_concordant > 0) paste0(" (", row$n_weak_concordant, " weak)") else "")),
          tags$span(style = "color: #f59e0b;",
            paste0(row$n_discordant, " discordant",
              if (row$n_weak_discordant > 0) paste0(" (", row$n_weak_discordant, " weak)") else ""))
        )
      )
    })

    tags$div(
      style = "display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px;",
      sp_cards
    )
  })

  # ── CSV download for gene concordance (by pathway) ──
  output$cc_gc_download_csv <- downloadHandler(
    filename = function() {
      paste0("gene_concordance_", input$cc_group_x, "_vs_", input$cc_group_y, ".csv")
    },
    content = function(file) {
      gc <- cc_gene_concordance()
      agg <- cc_pgcs_data()
      export_df <- format_concordance_export(gc, agg, input$cc_group_x, input$cc_group_y)
      utils::write.csv(export_df, file, row.names = FALSE)
    }
  )

  # ── CSV download for unique DE genes (union) ──
  output$cc_gc_download_union <- downloadHandler(
    filename = function() {
      paste0("all_DE_genes_union_", input$cc_group_x, "_vs_", input$cc_group_y, ".csv")
    },
    content = function(file) {
      gc <- cc_gene_concordance()
      # Deduplicate by gene, keep entry with largest |gcs|
      gc$gene_upper <- toupper(gc$gene)
      gc <- gc[order(-abs(gc$gcs)), ]
      gc_unique <- gc[!duplicated(gc$gene_upper), ]

      group_x <- input$cc_group_x
      group_y <- input$cc_group_y

      # Classify presence
      gc_unique$presence <- dplyr::case_when(
        gc_unique$fc_g1 != 0 & gc_unique$fc_g2 != 0 ~ "Both groups",
        gc_unique$fc_g1 != 0 & gc_unique$fc_g2 == 0 ~ paste0("Only ", group_x),
        gc_unique$fc_g1 == 0 & gc_unique$fc_g2 != 0 ~ paste0("Only ", group_y),
        TRUE ~ "Neither"
      )

      export_df <- gc_unique[, c("gene", "fc_g1", "fc_g2", "gcs",
        "concordance_type", "is_weak", "presence")]
      names(export_df) <- c("Gene", paste0("log2FC_", group_x),
        paste0("log2FC_", group_y), "GCS", "Type", "Weak", "Presence")
      export_df <- export_df[order(-export_df$GCS), ]

      utils::write.csv(export_df, file, row.names = FALSE)
    }
  )

  # ============================================================
  # End Cross-Comparison Module
  # ============================================================

  # Stage count badges
  output$afc_stage_counts_ui <- renderUI({
    pd <- afc_plot_data()
    ed <- tryCatch(enriched_data(), error = function(e) data.frame())
    pr <- tryCatch(prioritized_data(), error = function(e) data.frame())
    div(style = "display: flex; align-items: center; gap: 10px;",
      div(span(class = "count-num", format(nrow(pd), big.mark = ",")),
          span(class = "count-label", " QC-passing")),
      div(class = "count-sep"),
      div(span(class = "count-num", style = "color: #2563eb;", format(nrow(ed), big.mark = ",")),
          span(class = "count-label", " enriched")),
      div(class = "count-sep"),
      div(span(class = "count-num", style = "color: #059669;", format(nrow(pr), big.mark = ",")),
          span(class = "count-label", " prioritized"))
    )
  })

  # Prioritized pathways table (shows prioritized pathways)
  output$afc_selected_table <- DT::renderDataTable({
    sel <- prioritized_data()
    req(nrow(sel) > 0)
    display_cols <- intersect(
      c("pathway", "super_pathway", "sub_pathway", "agr", "afc",
        "afc_up", "afc_down", "n_de_genes_total", "pis"),
      colnames(sel)
    )
    tbl <- sel[, display_cols, drop = FALSE] %>%
      dplyr::mutate(
        agr = round(agr, 3),
        afc = round(afc, 3),
        dplyr::across(dplyr::any_of(c("afc_up", "afc_down")), ~ round(.x, 3)),
        pis = round(pis, 3)
      ) %>%
      dplyr::arrange(dplyr::desc(pis))
    DT::datatable(tbl,
      colnames = c("Pathway", "Super-pathway", "Sub-pathway", "AGR", "AFC",
                    "AFC-UP", "AFC-DOWN", "#DE Genes", "PIS"),
      options = list(scrollX = TRUE, pageLength = 15,
                     order = list(list(which(display_cols == "pis") - 1, "desc"))),
      rownames = FALSE
    )
  })

  # Download selected pathways CSV
  output$download_afc_selected_csv <- downloadHandler(
    filename = function() {
      paste0("Prioritized_Pathways_", input$afc_group, "_", Sys.Date(), ".csv")
    },
    content = function(file) {
      sel <- prioritized_data()
      req(nrow(sel) > 0)
      write.csv(sel, file, row.names = FALSE)
    }
  )

  # "Explore Selected in Browser" — send selected pathways to Explorer tree
  observeEvent(input$afc_explore_selected, {
    sel <- prioritized_data()
    req(nrow(sel) > 0)
    pathway_names <- unique(as.character(sel$pathway))
    rv$explorer_selected_pathways <- pathway_names

    # Build super-pathway grouping for the summary panel
    sp_groups <- sel %>%
      dplyr::select(pathway, super_pathway) %>%
      dplyr::distinct() %>%
      dplyr::group_by(super_pathway) %>%
      dplyr::summarise(pathways = list(pathway), .groups = "drop")
    sp_colors <- sp_colors_reactive()
    grouping <- lapply(seq_len(nrow(sp_groups)), function(i) {
      sp <- as.character(sp_groups$super_pathway[i])
      list(
        name = sp,
        color = unname(sp_colors[sp]),
        pathways = as.character(sp_groups$pathways[[i]])
      )
    })

    session$sendCustomMessage("updateExplorerSelectedPathways", list(
      pathways = pathway_names,
      count = length(pathway_names),
      group = input$afc_group,
      grouping = grouping
    ))
    updateTabsetPanel(session, "afc_subtabs", selected = "Pathway & Gene Browser")
    session$sendCustomMessage("switchToExplorerTab", TRUE)
  })

  # --- Color customization: Palette + Highlight + Custom modes ---

  # Reactive: compute current super-pathway colors based on mode
  sp_colors_reactive <- reactive({
    sp_names <- if (!is.null(rv$combined_all)) {
      sort(unique(rv$combined_all$super_pathway))
    } else {
      character(0)
    }
    if (length(sp_names) == 0) return(character(0))

    if (rv$afc_color_mode == "custom" && !is.null(rv$afc_custom_colors)) {
      custom <- rv$afc_custom_colors
      pal_colors <- auto_generate_colors(sp_names, palette = rv$afc_palette_name)
      colors <- sapply(sp_names, function(sp) {
        if (sp %in% names(custom) && !is.null(custom[[sp]])) custom[[sp]] else pal_colors[[sp]]
      })
      stats::setNames(colors, sp_names)
    } else if (rv$afc_color_mode == "highlight") {
      base <- if (!is.null(input$afc_base_color)) input$afc_base_color else "#cbd5e1"
      hl_sp <- if (!is.null(input$afc_highlight_sp)) input$afc_highlight_sp else sp_names[1]
      hl_color <- if (!is.null(input$afc_highlight_color)) input$afc_highlight_color else "#2563eb"
      opacity <- if (!is.null(input$afc_highlight_opacity)) input$afc_highlight_opacity / 100 else 0.3
      colors <- stats::setNames(rep(adjustcolor(base, alpha.f = opacity), length(sp_names)), sp_names)
      if (hl_sp %in% sp_names) colors[hl_sp] <- hl_color
      colors
    } else {
      auto_generate_colors(sp_names, palette = rv$afc_palette_name)
    }
  })

  # Initialize palette swatches when data is available
  # Initialize palette swatches + highlight dropdown when data first loads
  observeEvent(rv$combined_all, {
    req(rv$combined_all)
    sp_names <- sort(unique(rv$combined_all$super_pathway))
    palettes <- lapply(afc_palette_names, function(pal) {
      cols <- auto_generate_colors(sp_names, palette = pal)
      list(name = pal, colors = unname(cols))
    })
    session$sendCustomMessage("initPaletteSwatches",
      list(prefix = "afc", palettes = palettes, active = rv$afc_palette_name))
    # Also send initial preview
    colors <- sp_colors_reactive()
    session$sendCustomMessage("afcUpdatePreview", list(colors = as.list(colors)))
    # Populate highlight dropdown (only when data changes, not on every reactive cycle)
    updateSelectInput(session, "afc_highlight_sp", choices = sp_names)
  })

  # Palette swatch button handlers
  lapply(afc_palette_names, function(pal) {
    observeEvent(input[[paste0("afc_swatch_", pal)]], {
      rv$afc_palette_name <- pal
      session$sendCustomMessage("afcActivePalette", list(prefix = "afc", name = pal))
    })
  })

  # Mode toggle handler (JS sends prefix_color_mode_js)
  observeEvent(input$afc_color_mode_js, {
    mode <- input$afc_color_mode_js
    rv$afc_color_mode <- mode
    if (mode == "highlight") {
      sp_names <- if (!is.null(rv$combined_all)) {
        sort(unique(rv$combined_all$super_pathway))
      } else { character(0) }
      current <- input$afc_highlight_sp
      selected <- if (!is.null(current) && current %in% sp_names) current else sp_names[1]
      updateSelectInput(session, "afc_highlight_sp", choices = sp_names, selected = selected)
    }
  })

  # Custom mode: render per-pathway color pickers — native HTML5 color inputs
  output$afc_custom_colors_ui <- renderUI({
    rv$afc_color_mode
    rv$afc_palette_name
    if (is.null(rv$combined_all)) return(tags$p("No pathways loaded.", style = "color:#94a3b8; font-size:12px;"))
    sp_names <- sort(unique(rv$combined_all$super_pathway))
    if (length(sp_names) == 0) return(tags$p("No pathways loaded.", style = "color:#94a3b8; font-size:12px;"))
    pal_colors <- auto_generate_colors(sp_names, palette = rv$afc_palette_name)
    custom <- rv$afc_custom_colors
    div(class = "afc-custom-grid",
      lapply(seq_along(sp_names), function(i) {
        sp <- sp_names[i]
        col <- if (!is.null(custom) && sp %in% names(custom)) custom[[sp]] else pal_colors[[sp]]
        div(class = "afc-custom-item",
          tags$label(sp),
          tags$input(type = "color", value = col,
            id = paste0("afc_cust_", i),
            style = "width:40px; height:28px; border:1px solid #cbd5e1; border-radius:4px; cursor:pointer; padding:1px;",
            onchange = sprintf("Shiny.setInputValue('afc_cust_%d', this.value)", i))
        )
      })
    )
  })
  outputOptions(output, "afc_custom_colors_ui", suspendWhenHidden = FALSE)

  observeEvent(input$afc_apply_custom, {
    sp_names <- if (!is.null(rv$combined_all)) sort(unique(rv$combined_all$super_pathway)) else character(0)
    custom <- list()
    for (i in seq_along(sp_names)) {
      val <- input[[paste0("afc_cust_", i)]]
      if (!is.null(val)) custom[[sp_names[i]]] <- val
    }
    rv$afc_custom_colors <- custom
  })

  observeEvent(input$afc_reset_custom, {
    rv$afc_custom_colors <- NULL
    rv$afc_color_mode <- "palette"
    session$sendCustomMessage("afcColorModeSwitch", list(prefix = "afc", mode = "palette"))
  })

  # Push color updates to preview grid + browser tree
  observe({
    colors <- sp_colors_reactive()
    if (length(colors) == 0) return()
    session$sendCustomMessage("afcUpdatePreview", list(colors = as.list(colors)))
    session$sendCustomMessage("updateBrowserColors", list(colors = as.list(colors)))
  })

  # Show/hide action bar based on prioritized pathways
  observe({
    sel_count <- 0
    tryCatch({
      sel <- prioritized_data()
      if (!is.null(sel)) sel_count <- nrow(sel)
    }, error = function(e) {})
    show <- sel_count > 0
    session$sendCustomMessage("afcToggleActionBar", list(show = show, count = sel_count))
  })

  output$afc_scatter_plot <- renderPlotly({
    req(rv$combined_all)
    req(input$afc_group)

    message("[Pathway Change] Group=", input$afc_group,
            " | has_afc=", "afc" %in% colnames(rv$combined_all))

    validate(
      need("afc" %in% colnames(rv$combined_all),
           "AFC column not found. Please re-run the analysis to calculate AFC values.")
    )

    tryCatch({
      plot_data <- afc_plot_data()
      validate(need(nrow(plot_data) > 0,
                    "No pathways with data for this group."))

      message("[Pathway Change] Rows: ", nrow(plot_data))

      # Get enriched and prioritized subsets
      ed <- tryCatch(enriched_data(), error = function(e) plot_data[0, ])
      pr <- tryCatch(prioritized_data(), error = function(e) plot_data[0, ])
      enriched_pathways <- ed$pathway
      prioritized_pathways <- pr$pathway

      # Classify each pathway into a layer
      plot_data <- plot_data %>%
        dplyr::mutate(
          layer = dplyr::case_when(
            pathway %in% prioritized_pathways ~ "prioritized",
            pathway %in% enriched_pathways ~ "enriched",
            TRUE ~ "qc_only"
          )
        )

      # Super-pathway colors
      sp_colors <- sp_colors_reactive()

      # Helper for hover text
      make_hover <- function(df, tag = "") {
        paste0(
          "<b>", df$pathway, "</b>", tag, "<br>",
          "Super-pathway: ", df$super_pathway, "<br>",
          "AGR: ", round(df$agr, 3), "<br>",
          "AFC: ", round(df$afc, 3), "<br>",
          "PIS: ", round(df$pis, 3), "<br>",
          "#DE genes: ", df$n_de_genes_total
        )
      }

      # Split into 3 layers
      gray_data <- plot_data %>% dplyr::filter(layer == "qc_only") %>%
        dplyr::mutate(hover_text = make_hover(.))
      colored_data <- plot_data %>% dplyr::filter(layer == "enriched") %>%
        dplyr::mutate(hover_text = make_hover(.))
      highlight_data <- plot_data %>% dplyr::filter(layer == "prioritized") %>%
        dplyr::mutate(hover_text = make_hover(., " &#9733;"))

      show_centroids <- isTRUE(input$afc_show_centroids)

      # Ensure pathway is character (not factor) so customdata passes correctly to plotly
      gray_data$pathway <- as.character(gray_data$pathway)
      colored_data$pathway <- as.character(colored_data$pathway)
      highlight_data$pathway <- as.character(highlight_data$pathway)

      p <- ggplot()

      if (!show_centroids) {
        # Layer 1: Gray dots (QC-passed but not enriched)
        if (nrow(gray_data) > 0) {
          p <- p + geom_point(data = gray_data,
                       aes(x = agr, y = afc, size = n_de_genes_total,
                           text = hover_text, customdata = pathway),
                       color = "#cbd5e1", alpha = 0.3)
        }

        # Layer 2: Colored dots (enriched but not prioritized)
        if (nrow(colored_data) > 0) {
          p <- p + geom_point(data = colored_data,
                       aes(x = agr, y = afc, color = super_pathway,
                           size = n_de_genes_total, text = hover_text,
                           customdata = pathway),
                       alpha = 0.5)
        }

        # Layer 3: Highlighted dots (prioritized)
        if (nrow(highlight_data) > 0) {
          p <- p + geom_point(data = highlight_data,
                       aes(x = agr, y = afc, color = super_pathway,
                           size = n_de_genes_total, text = hover_text,
                           customdata = pathway),
                       alpha = 0.9)
        }
      }

      # Stage 2 floor lines (solid)
      agr_floor <- if (!is.null(input$expert_agr_floor)) input$expert_agr_floor else 0.2
      afc_floor <- if (!is.null(input$expert_afc_floor)) input$expert_afc_floor else 0.5
      p <- p +
        geom_vline(xintercept = agr_floor, linetype = "solid", color = "#94a3b8", linewidth = 0.4) +
        geom_hline(yintercept = afc_floor, linetype = "solid", color = "#94a3b8", linewidth = 0.4)

      # Stage 3 percentile lines (dashed, from enriched data)
      if (nrow(ed) > 0) {
        pctl <- if (!is.null(input$afc_percentile)) input$afc_percentile else 75
        agr_pctl <- stats::quantile(ed$agr, probs = pctl / 100, na.rm = TRUE)
        afc_pctl <- stats::quantile(ed$afc, probs = pctl / 100, na.rm = TRUE)
        p <- p +
          geom_vline(xintercept = agr_pctl, linetype = "dashed", color = "#3b82f6", linewidth = 0.4) +
          geom_hline(yintercept = afc_pctl, linetype = "dashed", color = "#3b82f6", linewidth = 0.4)
      }

      # Centroid-only mode (from enriched data)
      if (show_centroids && nrow(ed) > 0) {
        centroids <- ed %>%
          dplyr::group_by(super_pathway) %>%
          dplyr::summarise(
            agr = mean(agr, na.rm = TRUE),
            afc = mean(afc, na.rm = TRUE),
            n = dplyr::n(),
            .groups = "drop"
          ) %>%
          dplyr::mutate(
            hover_text = paste0("<b>", super_pathway, "</b> (centroid)<br>",
                                "Mean AGR: ", round(agr, 3), "<br>",
                                "Mean AFC: ", round(afc, 3), "<br>",
                                "Pathways: ", n)
          )

        p <- p +
          geom_point(data = centroids,
                     aes(x = agr, y = afc, color = super_pathway, text = hover_text),
                     size = 6, shape = 18, stroke = 1.2) +
          ggrepel::geom_text_repel(
                     data = centroids,
                     aes(x = agr, y = afc, label = super_pathway),
                     size = 2.5, max.overlaps = 29, color = "#334155",
                     segment.color = "#cbd5e1", segment.size = 0.3)
      }

      plot_title <- if (show_centroids) {
        paste("Super-pathway Centroids:", input$afc_group)
      } else {
        paste("Pathway Change:", input$afc_group)
      }

      p <- p +
        scale_color_manual(values = sp_colors) +
        scale_size_continuous(range = c(3, 12), guide = "none") +
        labs(
          title = plot_title,
          x = "Range of Change (AGR)",
          y = "Magnitude of Change (AFC)",
          color = "Super-pathway"
        ) +
        theme_minimal() +
        theme(
          legend.position = "right",
          panel.grid.minor = element_blank()
        )

      message("[Pathway Change] Converting to plotly...")
      result <- ggplotly(p, tooltip = "text", source = "afc_scatter") %>%
        layout(
          showlegend = TRUE,
          legend = list(
            orientation = "v",
            x = 1.02, y = 1,
            font = list(size = 11),
            tracegroupgap = 14
          )
        )
      message("[Pathway Change] Done!")
      result
    }, error = function(e) {
      message("[Pathway Change] ERROR: ", e$message)
      plotly_empty() %>%
        layout(title = list(text = paste("Error:", e$message),
                            font = list(color = "red")))
    })
  })

  # Scatter click → navigate to Pathway & Gene Browser detail
  observeEvent(event_data("plotly_click", source = "afc_scatter"), {
    click <- event_data("plotly_click", source = "afc_scatter")
    req(click)

    pathway_name <- click$customdata
    if (is.null(pathway_name) || pathway_name == "") return()

    message("[Scatter Click] Navigating to pathway: ", pathway_name)

    # Look up hierarchy path
    hier <- rv$browser_hierarchy
    req(hier)
    row <- hier[hier$CAll.Pathway == pathway_name, , drop = FALSE]
    if (nrow(row) == 0) {
      message("[Scatter Click] Pathway not found in hierarchy: ", pathway_name)
      return()
    }
    row <- row[1, ]

    # Switch to Pathway & Gene Browser sub-tab
    updateTabsetPanel(session, "afc_subtabs", selected = "Pathway & Gene Browser")

    # Send message to JS to expand tree and show detail
    session$sendCustomMessage("scatterClickNavigate", list(
      pathway = pathway_name,
      p1 = row$P1.Pathway,
      c1 = row$C1.Pathway
    ))
  })

  # ============================================================
  # Level 2 Analysis - Additional Visualizations
  # ============================================================

  # Update Level 2 group choices
  observe({
    pag <- prioritized_all_groups()
    req(pag, nrow(pag) > 0)
    groups <- unique(pag$group)
    updateSelectInput(session, "l2_group", choices = groups,
                      selected = groups[1])
  })

  # Update Level 2 super-pathway choices based on selected group
  observeEvent(input$l2_group, {
    req(prioritized_all_groups())
    req(input$l2_group)

    df <- prioritized_all_groups()[prioritized_all_groups()$group == input$l2_group, ]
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
    req(prioritized_all_groups())
    req(input$l2_group)

    df <- prioritized_all_groups() %>%
      dplyr::filter(group == input$l2_group)

    # Filter by super-pathway if selected
    if (!is.null(input$l2_superpathway) && input$l2_superpathway != "all") {
      df <- df %>%
        dplyr::filter(super_pathway == input$l2_superpathway)
    }

    if (nrow(df) == 0) return(NULL)

    # Reshape to long format for UP/DOWN
    plot_long <- df %>%
      dplyr::select(super_pathway, sub_pathway, pathway,
                    gene_ratio_up, gene_ratio_down,
                    afc_up, afc_down, n_de_genes_total) %>%
      tidyr::pivot_longer(
        cols = c(gene_ratio_up, gene_ratio_down),
        names_to = "direction",
        values_to = "gene_ratio"
      ) %>%
      dplyr::filter(
        (direction == "gene_ratio_up" & gene_ratio > 0) |
        (direction == "gene_ratio_down" & gene_ratio < 0)
      ) %>%
      dplyr::mutate(
        direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
        abs_ratio = abs(gene_ratio),
        afc_signed = ifelse(direction == "UP", afc_up, -abs(afc_down)),
        afc_signed = ifelse(is.na(afc_signed), 0, afc_signed),
        afc_dir = abs(afc_signed)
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

    plot_long
  })

  # Generate distinct colors for sub-pathways (Level 2) — 3-mode panel
  get_l2_subpathway_colors <- reactive({
    req(l2_plot_data())
    subcats <- unique(l2_plot_data()$sub_pathway)
    if (length(subcats) == 0) return(NULL)

    if (rv$l2_color_mode == "custom" && !is.null(rv$l2_custom_colors)) {
      custom <- rv$l2_custom_colors
      pal_colors <- auto_generate_colors(subcats, palette = rv$l2_palette_name)
      colors <- sapply(subcats, function(sc) {
        if (sc %in% names(custom) && !is.null(custom[[sc]])) custom[[sc]] else pal_colors[[sc]]
      })
      stats::setNames(colors, subcats)
    } else if (rv$l2_color_mode == "highlight") {
      base <- if (!is.null(input$l2_base_color)) input$l2_base_color else "#cbd5e1"
      hl_sp <- if (!is.null(input$l2_highlight_sp)) input$l2_highlight_sp else subcats[1]
      hl_color <- if (!is.null(input$l2_highlight_color)) input$l2_highlight_color else "#2563eb"
      opacity <- if (!is.null(input$l2_highlight_opacity)) input$l2_highlight_opacity / 100 else 0.3
      colors <- stats::setNames(rep(adjustcolor(base, alpha.f = opacity), length(subcats)), subcats)
      if (hl_sp %in% subcats) colors[hl_sp] <- hl_color
      colors
    } else {
      auto_generate_colors(subcats, palette = rv$l2_palette_name)
    }
  })

  # L2 palette swatch handlers
  lapply(afc_palette_names, function(pal) {
    observeEvent(input[[paste0("l2_swatch_", pal)]], {
      rv$l2_palette_name <- pal
    })
  })

  # L2 mode toggle handler
  observeEvent(input$l2_color_mode_js, {
    mode <- input$l2_color_mode_js
    rv$l2_color_mode <- mode
    if (mode == "highlight") {
      sp_names <- if (!is.null(l2_plot_data())) unique(l2_plot_data()$sub_pathway) else character(0)
      current <- input$l2_highlight_sp
      selected <- if (!is.null(current) && current %in% sp_names) current else sp_names[1]
      updateSelectInput(session, "l2_highlight_sp", choices = sp_names, selected = selected)
    }
  })

  # L2 custom color pickers — native HTML5 color inputs
  output$l2_custom_colors_ui <- renderUI({
    rv$l2_color_mode
    rv$l2_palette_name
    pd <- tryCatch(l2_plot_data(), error = function(e) NULL)
    if (is.null(pd) || nrow(pd) == 0) return(tags$p("No pathways loaded.", style = "color:#94a3b8; font-size:12px;"))
    sp_names <- unique(pd$sub_pathway)
    pal_colors <- auto_generate_colors(sp_names, palette = rv$l2_palette_name)
    custom <- rv$l2_custom_colors
    div(class = "afc-custom-grid",
      lapply(seq_along(sp_names), function(i) {
        sp <- sp_names[i]
        col <- if (!is.null(custom) && sp %in% names(custom)) custom[[sp]] else pal_colors[[sp]]
        div(class = "afc-custom-item",
          tags$label(sp),
          tags$input(type = "color", value = col,
            id = paste0("l2_cust_", i),
            style = "width:40px; height:28px; border:1px solid #cbd5e1; border-radius:4px; cursor:pointer; padding:1px;",
            onchange = sprintf("Shiny.setInputValue('l2_cust_%d', this.value)", i))
        )
      })
    )
  })
  outputOptions(output, "l2_custom_colors_ui", suspendWhenHidden = FALSE)

  observeEvent(input$l2_apply_custom, {
    sp_names <- if (!is.null(l2_plot_data())) unique(l2_plot_data()$sub_pathway) else character(0)
    custom <- list()
    for (i in seq_along(sp_names)) {
      val <- input[[paste0("l2_cust_", i)]]
      if (!is.null(val)) custom[[sp_names[i]]] <- val
    }
    rv$l2_custom_colors <- custom
  })

  observeEvent(input$l2_reset_custom, {
    rv$l2_custom_colors <- NULL
    rv$l2_color_mode <- "palette"
    session$sendCustomMessage("afcColorModeSwitch", list(prefix = "l2", mode = "palette"))
  })

  # Initialize L2 palette swatches when data loads
  observe({
    req(l2_plot_data())
    sp_names <- unique(l2_plot_data()$sub_pathway)
    palettes <- lapply(afc_palette_names, function(pal) {
      cols <- auto_generate_colors(sp_names, palette = pal)
      list(name = pal, colors = unname(cols))
    })
    session$sendCustomMessage("initPaletteSwatches",
      list(prefix = "l2", palettes = palettes, active = rv$l2_palette_name))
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

    # Summarize by sub-pathway: count UP and DOWN pathways, mean gene ratio, mean AFC
    subcat_summary <- plot_long %>%
      dplyr::group_by(sub_pathway) %>%
      dplyr::summarise(
        n_up = sum(direction == "UP", na.rm = TRUE),
        n_down = sum(direction == "DOWN", na.rm = TRUE),
        mean_gr_up = mean(abs(gene_ratio[direction == "UP"]), na.rm = TRUE),
        mean_gr_down = mean(abs(gene_ratio[direction == "DOWN"]), na.rm = TRUE),
        mean_afc_up = mean(afc_dir[direction == "UP"], na.rm = TRUE),
        mean_afc_down = mean(afc_dir[direction == "DOWN"], na.rm = TRUE),
        total_pathways = dplyr::n(),
        .groups = "drop"
      ) %>%
      dplyr::mutate(
        mean_gr_up = ifelse(is.nan(mean_gr_up), 0, mean_gr_up),
        mean_gr_down = ifelse(is.nan(mean_gr_down), 0, mean_gr_down),
        mean_afc_up = ifelse(is.nan(mean_afc_up), 0, mean_afc_up),
        mean_afc_down = ifelse(is.nan(mean_afc_down), 0, mean_afc_down)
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
        mean_gr = ifelse(direction == "n_up", mean_gr_up, mean_gr_down),
        mean_afc = ifelse(direction == "n_up", mean_afc_up, mean_afc_down)
      ) %>%
      dplyr::filter(n_pathways > 0)  # Only show if there are pathways

    if (nrow(plot_data) == 0) {
      return(plotly_empty() %>%
               layout(title = "No data for selected filters"))
    }

    # Select display metric based on toggle
    size_metric <- if (!is.null(input$l2_lollipop_size)) input$l2_lollipop_size else "mean_gr"
    plot_data$display_size <- if (size_metric == "mean_afc") plot_data$mean_afc else plot_data$mean_gr
    size_label <- if (size_metric == "mean_afc") "Mean AFC (|log\u2082FC|)" else "Mean Gene Ratio"

    # Order sub-pathways by total pathway count
    subcat_order <- subcat_summary %>%
      dplyr::arrange(dplyr::desc(total_pathways)) %>%
      dplyr::pull(sub_pathway)

    plot_data$sub_pathway <- factor(plot_data$sub_pathway, levels = rev(subcat_order))

    # Determine title
    sp_title <- if (!is.null(input$l2_superpathway) &&
                    input$l2_superpathway != "all") {
      input$l2_superpathway
    } else {
      "All Super-pathways"
    }

    # Create the lollipop plot
    p <- ggplot(plot_data, aes(x = x_value, y = sub_pathway)) +
      geom_vline(xintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_segment(aes(x = 0, xend = x_value, y = sub_pathway, yend = sub_pathway,
                       color = sub_pathway),
                   linewidth = 1, alpha = 0.7) +
      geom_point(aes(color = sub_pathway, size = display_size,
                     text = paste0(
                       "<b>", sub_pathway, "</b><br>",
                       "Direction: ", direction_label, "<br>",
                       "# Pathways: ", n_pathways, "<br>",
                       "Mean Gene Ratio: ", round(mean_gr, 3), "<br>",
                       "Mean AFC: ", round(mean_afc, 2)
                     )),
                 shape = 16, alpha = 0.9) +
      scale_color_manual(values = subcat_colors, guide = "none") +
      scale_size_continuous(
        range = c(4, 15),
        name = size_label,
        breaks = pretty(range(plot_data$display_size, na.rm = TRUE), n = 3)
      ) +
      labs(
        title = NULL,
        subtitle = NULL,
        x = "Pathway Count",
        y = NULL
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
    n_subcats <- length(unique(plot_data$sub_pathway))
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
          "Sub-pathway: ", sub_pathway, "<br>",
          "Direction: ", direction, "<br>",
          "Gene Ratio: ", round(gene_ratio, 3), "<br>",
          "AFC: ", round(afc_signed, 2)
        )
      )

    p <- ggplot(plot_long, aes(x = sub_pathway, y = gene_ratio, text = hover_text)) +
      geom_hline(yintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_jitter(aes(color = sub_pathway, size = afc_dir),
                  shape = 16, alpha = 0.7, width = 0.25) +
      scale_color_manual(values = subcat_colors, name = "Sub-pathways") +
      scale_size_continuous(range = c(2, 8), guide = "none") +
      labs(
        title = NULL,
        x = NULL,
        y = "Gene Ratio"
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

    p <- ggplot(plot_long, aes(x = sub_pathway, y = gene_ratio)) +
      geom_hline(yintercept = 0, linetype = "solid", color = "grey30",
                 linewidth = 0.8) +
      geom_jitter(aes(color = sub_pathway, size = afc_dir),
                  shape = 16, alpha = 0.7, width = 0.25) +
      scale_color_manual(values = subcat_colors, name = "Sub-pathways") +
      scale_size_continuous(range = c(2, 8), guide = "none") +
      labs(
        title = NULL,
        x = NULL,
        y = "Gene Ratio"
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

  # ============================================================
  # Pathway Browser: Click handler → gene list
  # ============================================================

  observeEvent(input$pb_pathway_click, {
    info <- input$pb_pathway_click
    req(info$name)
    req(rv$browser_gmt)

    genes <- rv$browser_gmt[[info$name]]
    if (is.null(genes)) genes <- character(0)
    genes <- sort(genes)

    path_str <- paste0(info$p1, " > ", info$c1)
    search_gene <- if (!is.null(info$searchGene)) info$searchGene else NULL

    # Selected enrichment group (from browser dropdown)
    sel_group <- info$enrichGroup
    if (is.null(sel_group) || sel_group == "") sel_group <- if (!is.null(rv$groups)) rv$groups[1] else NULL

    # Look up DE genes if analysis is complete
    de_up <- character(0)
    de_down <- character(0)
    enrichment_info <- NULL

    if (isTRUE(rv$analysis_complete) && !is.null(rv$combined_all)) {
      # Filter by pathway AND selected group
      df <- rv$combined_all[rv$combined_all$pathway == info$name &
                            rv$combined_all$group == sel_group, , drop = FALSE]

      if (nrow(df) > 0) {
        # Collect UP genes for selected group
        up_raw <- df$up_DE_genes[!is.na(df$up_DE_genes)]
        for (u in up_raw) {
          if (nchar(u) > 0) {
            de_up <- unique(c(de_up, trimws(strsplit(u, ",")[[1]])))
          }
        }
        # Collect DOWN genes for selected group
        down_raw <- df$down_DE_genes[!is.na(df$down_DE_genes)]
        for (d in down_raw) {
          if (nchar(d) > 0) {
            de_down <- unique(c(de_down, trimws(strsplit(d, ",")[[1]])))
          }
        }

        # Build enrichment summary for this pathway
        gr_up <- df$gene_ratio_up[df$gene_ratio_up != 0]
        gr_down <- df$gene_ratio_down[df$gene_ratio_down != 0]
        enrichment_info <- list(
          n_de_up = length(de_up),
          n_de_down = length(de_down),
          gr_up = if (length(gr_up) > 0) round(max(gr_up), 3) else NULL,
          gr_down = if (length(gr_down) > 0) round(max(gr_down), 3) else NULL,
          groups = sel_group
        )
      }
    }

    # Collect per-gene fold change data from standardized DE data
    # This also supplements de_up/de_down for pathways not in prioritized set
    gene_fc_data <- list()
    fc_groups <- character(0)
    if (isTRUE(rv$analysis_complete) && !is.null(rv$de_data_std)) {
      pathway_genes_upper <- toupper(genes)
      # Use selected group for FC data; fall back to first group
      fc_group_name <- if (!is.null(sel_group) && sel_group %in% names(rv$de_data_std)) {
        sel_group
      } else {
        names(rv$de_data_std)[1]
      }
      de_df <- rv$de_data_std[[fc_group_name]]
      if (!is.null(de_df)) {
        matched <- de_df[toupper(de_df$gene) %in% pathway_genes_upper, , drop = FALSE]
        if (nrow(matched) > 0) {
          fc_groups <- fc_group_name
          for (r in seq_len(nrow(matched))) {
            gene_name <- matched$gene[r]
            fc_val <- matched$log2FC[r]
            gene_fc_data[[length(gene_fc_data) + 1]] <- list(
              gene = gene_name,
              log2FC = round(fc_val, 4),
              padj = if (!is.null(matched$padj) && !is.na(matched$padj[r])) matched$padj[r] else NULL,
              direction = if (fc_val > 0) "UP" else "DOWN",
              group = fc_group_name
            )
            # Supplement de_up/de_down from standardized DE data
            # (catches genes in pathways that didn't pass filtering thresholds)
            if (fc_val > 0) {
              de_up <- unique(c(de_up, gene_name))
            } else {
              de_down <- unique(c(de_down, gene_name))
            }
          }
        }
      }
    }

    # Compute 3-stage filtering status for this pathway
    stage_data <- NULL
    if (isTRUE(rv$analysis_complete) && !is.null(rv$combined_all)) {
      # Filter by pathway AND selected group for stage data
      df <- rv$combined_all[rv$combined_all$pathway == info$name &
                            rv$combined_all$group == sel_group, , drop = FALSE]
      n_pw_genes <- length(genes)
      agr_floor <- if (!is.null(input$expert_agr_floor)) input$expert_agr_floor else 0.2
      afc_floor <- if (!is.null(input$expert_afc_floor)) input$expert_afc_floor else 0.5
      pctl <- if (!is.null(input$afc_percentile)) input$afc_percentile else 75

      if (nrow(df) > 0) {
        # Use selected group's row for display
        row <- df[1, , drop = FALSE]
        pw_agr <- if ("agr" %in% names(row)) round(row$agr, 3) else NA
        pw_afc <- if ("afc" %in% names(row)) round(row$afc, 3) else NA
        pw_n_de <- if ("n_de_genes_total" %in% names(row)) row$n_de_genes_total else NA
        pw_n_genes <- if ("n_pathway_genes" %in% names(row)) row$n_pathway_genes else n_pw_genes

        # Stage 1: QC gate (pathway_size >= 10, DE >= 2) — always TRUE if in combined_all
        s1_pass <- TRUE

        # Stage 2: Enrichment cutoff
        s2_pass <- !is.na(pw_agr) && !is.na(pw_afc) && pw_agr >= agr_floor && pw_afc >= afc_floor

        # Stage 3: Percentile — compute cutoffs from the current group's enriched data
        s3_pass <- FALSE
        agr_cutoff <- NA
        afc_cutoff <- NA
        grp <- row$group
        grp_data <- rv$combined_all[rv$combined_all$group == grp, , drop = FALSE]
        grp_enriched <- grp_data[!is.na(grp_data$agr) & !is.na(grp_data$afc) &
                                 grp_data$agr >= agr_floor & grp_data$afc >= afc_floor, , drop = FALSE]
        if (nrow(grp_enriched) > 0 && s2_pass) {
          agr_cutoff <- round(unname(stats::quantile(grp_enriched$agr, probs = pctl / 100, na.rm = TRUE)), 3)
          afc_cutoff <- round(unname(stats::quantile(grp_enriched$afc, probs = pctl / 100, na.rm = TRUE)), 3)
          s3_pass <- pw_agr >= agr_cutoff && pw_afc >= afc_cutoff
        }

        stage_data <- list(
          s1_pass = s1_pass,
          s1_n_genes = pw_n_genes,
          s1_n_de = pw_n_de,
          s2_pass = s2_pass,
          s2_agr = pw_agr,
          s2_afc = pw_afc,
          s2_agr_floor = agr_floor,
          s2_afc_floor = afc_floor,
          s3_pass = s3_pass,
          s3_agr_cutoff = agr_cutoff,
          s3_afc_cutoff = afc_cutoff,
          s3_pctl = pctl,
          group = grp
        )
      } else {
        # Pathway is NOT in combined_all — failed Stage 1 QC gate
        stage_data <- list(
          s1_pass = FALSE,
          s1_n_genes = n_pw_genes,
          s1_n_de = length(de_up) + length(de_down),
          s2_pass = FALSE, s2_agr = NA, s2_afc = NA,
          s2_agr_floor = agr_floor, s2_afc_floor = afc_floor,
          s3_pass = FALSE, s3_agr_cutoff = NA, s3_afc_cutoff = NA,
          s3_pctl = pctl,
          group = NA
        )
      }
    }

    session$sendCustomMessage("updateBrowserGeneList", list(
      pathway = info$name,
      id = info$id,
      path = path_str,
      genes = genes,
      searchGene = search_gene,
      deUp = de_up,
      deDown = de_down,
      enrichment = enrichment_info,
      geneFcData = gene_fc_data,
      groups = fc_groups,
      stageData = stage_data
    ))
  })

  # ============================================================
  # Pathway Browser: Gene/pathway search
  # ============================================================

  observeEvent(input$pb_gene_search_query, {
    query <- input$pb_gene_search_query
    req(nchar(query) >= 2)
    req(rv$browser_gmt, rv$browser_hierarchy)

    query_upper <- toupper(query)
    gmt <- rv$browser_gmt
    hier <- rv$browser_hierarchy
    results <- list()

    # Search genes in gmt_list
    gene_matches <- list()
    for (pw_name in names(gmt)) {
      matching_genes <- gmt[[pw_name]][grepl(query_upper, toupper(gmt[[pw_name]]), fixed = TRUE)]
      if (length(matching_genes) > 0) {
        # Look up hierarchy path for this pathway
        row <- hier[hier$CAll.Pathway == pw_name, , drop = FALSE]
        if (nrow(row) > 0) {
          row <- row[1, ]
          for (g in matching_genes) {
            gene_matches[[length(gene_matches) + 1]] <- list(
              type = "gene",
              gene = g,
              pathway = pw_name,
              p1 = row$P1.Pathway,
              c1 = row$C1.Pathway
            )
          }
        }
      }
    }

    # Search pathway names
    pathway_matches <- list()
    all_calls <- unique(hier[, c("CAll.Pathway", "P1.Pathway", "C1.Pathway")])
    for (i in seq_len(nrow(all_calls))) {
      if (grepl(query_upper, toupper(all_calls$CAll.Pathway[i]), fixed = TRUE)) {
        pathway_matches[[length(pathway_matches) + 1]] <- list(
          type = "pathway",
          gene = "",
          pathway = all_calls$CAll.Pathway[i],
          p1 = all_calls$P1.Pathway[i],
          c1 = all_calls$C1.Pathway[i]
        )
      }
    }

    # Combine: pathway matches first, then gene matches
    results <- c(pathway_matches, gene_matches)

    # Deduplicate by pathway name (keep first occurrence)
    seen <- character(0)
    unique_results <- list()
    for (r in results) {
      key <- paste0(r$type, ":", r$pathway)
      if (!(key %in% seen)) {
        seen <- c(seen, key)
        unique_results[[length(unique_results) + 1]] <- r
      }
    }

    # Cap at 50
    if (length(unique_results) > 50) {
      unique_results <- unique_results[1:50]
    }

    session$sendCustomMessage("updateBrowserSearchResults", unique_results)
  })

  # ============================================================
  # Pathway Browser: Enrichment overlay after analysis
  # ============================================================

  observe({
    req(rv$analysis_complete, prioritized_all_groups(), rv$browser_hierarchy)
    req(rv$groups)

    # Populate group selector
    group_choices <- rv$groups
    session$sendCustomMessage("updateBrowserEnrichmentGroups", group_choices)

    # Build enrichment for first group by default
    send_enrichment_overlay(prioritized_all_groups(), rv$browser_hierarchy, rv$groups[1])
  })

  observeEvent(input$pb_enrichment_request, {
    req(prioritized_all_groups(), rv$browser_hierarchy)
    info <- input$pb_enrichment_request
    group <- info$group
    send_enrichment_overlay(prioritized_all_groups(), rv$browser_hierarchy, group)
  })

  send_enrichment_overlay <- function(filtered, hierarchy, group) {
    df <- filtered[filtered$group == group, ]
    if (nrow(df) == 0) {
      session$sendCustomMessage("updateBrowserEnrichment", list())
      return()
    }

    enrichment <- list()

    # Helper: determine direction from gene ratios
    get_dir <- function(gr_up, gr_down) {
      has_up <- gr_up > 0
      has_down <- gr_down < 0
      if (has_up && has_down) "mixed" else if (has_up) "up" else "down"
    }

    # CAll level
    for (i in seq_len(nrow(df))) {
      pw <- df$pathway[i]
      dir <- get_dir(df$gene_ratio_up[i], df$gene_ratio_down[i])
      gr <- round(df$gene_ratio[i], 3)
      enrichment[[length(enrichment) + 1]] <- list(
        name = pw, direction = dir, gene_ratio = gr, level = "CAll"
      )
    }

    # C1 level — aggregate from CAll children
    c1_dirs <- list()
    for (i in seq_len(nrow(df))) {
      sub <- df$sub_pathway[i]
      if (is.null(c1_dirs[[sub]])) c1_dirs[[sub]] <- character(0)
      dir <- get_dir(df$gene_ratio_up[i], df$gene_ratio_down[i])
      c1_dirs[[sub]] <- unique(c(c1_dirs[[sub]], dir))
    }
    for (sub in names(c1_dirs)) {
      dirs <- c1_dirs[[sub]]
      agg_dir <- if (length(dirs) > 1 || "mixed" %in% dirs) "mixed" else dirs[1]
      enrichment[[length(enrichment) + 1]] <- list(
        name = sub, direction = agg_dir, gene_ratio = NULL, level = "C1"
      )
    }

    # P1 level — aggregate from C1
    p1_dirs <- list()
    for (i in seq_len(nrow(df))) {
      sp <- df$super_pathway[i]
      if (is.null(p1_dirs[[sp]])) p1_dirs[[sp]] <- character(0)
      dir <- get_dir(df$gene_ratio_up[i], df$gene_ratio_down[i])
      p1_dirs[[sp]] <- unique(c(p1_dirs[[sp]], dir))
    }
    for (sp in names(p1_dirs)) {
      dirs <- p1_dirs[[sp]]
      agg_dir <- if (length(dirs) > 1 || "mixed" %in% dirs) "mixed" else dirs[1]
      enrichment[[length(enrichment) + 1]] <- list(
        name = sp, direction = agg_dir, gene_ratio = NULL, level = "P1"
      )
    }

    session$sendCustomMessage("updateBrowserEnrichment", enrichment)
  }

  # ============================================================
  # Download Tab
  # ============================================================

  # Flag for conditionalPanel: is analysis done?
  output$analysis_done <- reactive({ isTRUE(rv$analysis_complete) })
  outputOptions(output, "analysis_done", suspendWhenHidden = FALSE)

  # Download summary info panel
  # NOTE: suspendWhenHidden=FALSE needed because switchToTab() JS bypasses
  # Shiny's internal tab visibility detection
  output$download_summary_info <- renderUI({
    req(rv$analysis_complete, prioritized_all_groups())

    tryCatch({
      n_groups <- length(rv$groups)
      n_filtered <- nrow(prioritized_all_groups())
      n_all <- if (!is.null(rv$combined_all)) nrow(rv$combined_all) else 0
      n_sp <- length(unique(prioritized_all_groups()$super_pathway))

      make_row <- function(label, value) {
        div(style = "display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #f1f5f9;",
          span(style = "color: #64748b; font-size: 13px;", label),
          span(style = "color: #0f172a; font-size: 13px; font-weight: 600;", as.character(value))
        )
      }

      agr_floor <- if (!is.null(input$expert_agr_floor)) input$expert_agr_floor else 0.2
      afc_floor <- if (!is.null(input$expert_afc_floor)) input$expert_afc_floor else 0.5
      pctl <- if (!is.null(input$afc_percentile)) input$afc_percentile else 75

      completed_fq <- Filter(function(e) e$status == "complete", rv$file_queue)
      species_str <- paste(unique(sapply(completed_fq, function(e) tools::toTitleCase(e$ran_species))), collapse = ", ")
      version_str <- paste(unique(sapply(completed_fq, function(e) e$ran_version)), collapse = ", ")

      tagList(
        make_row("Species", species_str),
        make_row("Reactome Version", version_str),
        make_row("Groups Analyzed", n_groups),
        make_row("Prioritized Pathways", n_filtered),
        make_row("QC-Passing Pathways", n_all),
        make_row("Super-Pathways", n_sp),
        make_row("P-adj Threshold", input$padj_threshold),
        make_row("Stage 1 (Quality)", "size>=10, DE>=2"),
        make_row("Stage 2 (Enrichment)", paste0("AGR>=", agr_floor, ", AFC>=", afc_floor)),
        make_row("Stage 3 (Percentile)", paste0(pctl, "th")),
        div(style = "padding-top: 12px;",
          p(style = "color: #94a3b8; font-size: 11px; margin: 0;",
            icon("clock"), paste(" Analysis completed", format(Sys.time(), "%b %d, %Y at %I:%M %p")))
        )
      )
    }, error = function(e) {
      p(style = "color: #e11d48; padding: 12px;",
        icon("exclamation-triangle"), paste(" Error loading summary:", e$message))
    })
  })
  outputOptions(output, "download_summary_info", suspendWhenHidden = FALSE)

  # --- CSV Downloads ---

  # Helper: build filename prefix from group names
  download_prefix <- function() {
    grps <- rv$groups
    if (is.null(grps) || length(grps) == 0) return("SuperPathway")
    safe <- gsub("[^A-Za-z0-9_.-]", "_", grps)
    paste0(paste(safe, collapse = "_"), "_SuperPathway")
  }

  output$download_filtered_csv <- downloadHandler(
    filename = function() {
      paste0(download_prefix(), "_Filtered_Results_", Sys.Date(), ".csv")
    },
    content = function(file) {
      req(prioritized_all_groups())
      write.csv(prioritized_all_groups(), file, row.names = FALSE)
    }
  )

  output$download_all_csv <- downloadHandler(
    filename = function() {
      paste0(download_prefix(), "_All_Results_", Sys.Date(), ".csv")
    },
    content = function(file) {
      req(rv$combined_all)
      write.csv(rv$combined_all, file, row.names = FALSE)
    }
  )

  output$download_summary_csv <- downloadHandler(
    filename = function() {
      paste0(download_prefix(), "_Summary_", Sys.Date(), ".csv")
    },
    content = function(file) {
      req(prioritized_all_groups())

      # Per-group summary statistics
      pag <- prioritized_all_groups()
      summary_df <- pag %>%
        dplyr::group_by(group) %>%
        dplyr::summarise(
          n_pathways = dplyr::n(),
          n_superpathways = dplyr::n_distinct(super_pathway),
          n_up_only = sum(gene_ratio_up > 0 & gene_ratio_down >= 0),
          n_down_only = sum(gene_ratio_up <= 0 & gene_ratio_down < 0),
          n_both = sum(gene_ratio_up > 0 & gene_ratio_down < 0),
          mean_gene_ratio = round(mean(gene_ratio, na.rm = TRUE), 4)
        )

      # Analysis metadata
      agr_floor <- if (!is.null(input$expert_agr_floor)) input$expert_agr_floor else 0.2
      afc_floor <- if (!is.null(input$expert_afc_floor)) input$expert_afc_floor else 0.5
      pctl <- if (!is.null(input$afc_percentile)) input$afc_percentile else 75
      n_all <- if (!is.null(rv$combined_all)) nrow(rv$combined_all) else NA
      completed_fq_dl <- Filter(function(e) e$status == "complete", rv$file_queue)
      species_str <- paste(unique(sapply(completed_fq_dl, function(e) tools::toTitleCase(e$ran_species))), collapse = ", ")
      version_str <- paste(unique(sapply(completed_fq_dl, function(e) e$ran_version)), collapse = ", ")
      metadata <- data.frame(
        parameter = c("species", "reactome_version", "groups_analyzed",
                      "prioritized_pathways", "qc_passing_pathways", "super_pathways",
                      "padj_threshold", "stage1_quality_gate", "stage2_agr_floor",
                      "stage2_afc_floor", "stage3_percentile", "analysis_date"),
        value = c(species_str, version_str, length(rv$groups),
                  nrow(pag), n_all,
                  length(unique(pag$super_pathway)),
                  input$padj_threshold, "size>=10, DE>=2",
                  agr_floor, afc_floor, paste0(pctl, "th"),
                  format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
      )

      # Write metadata block, blank line, then summary table
      write.csv(metadata, file, row.names = FALSE)
      cat("\n", file = file, append = TRUE)
      suppressWarnings(
        write.table(summary_df, file, sep = ",", row.names = FALSE,
                    col.names = TRUE, append = TRUE)
      )
    }
  )

  # Level 1 Analysis Download
  output$download_l1_heatmap <- downloadHandler(
    filename = function() {
      paste0("Level1_SuperPathway_Heatmap_", Sys.Date(), ".pdf")
    },
    content = function(file) {
      sp_summary <- prioritized_all_groups() %>%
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
          low = "#6366f1", mid = "white", high = "#e11d48",
          midpoint = 0, limits = c(-max_val, max_val)
        ) +
        theme_minimal() +
        theme(axis.text.x = element_text(angle = 45, hjust = 1)) +
        labs(title = "Super-Pathways: Net Gene Ratios",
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
      plot_data <- prioritized_all_groups()

      if (!is.null(input$l2_superpathway) && input$l2_superpathway != "all") {
        plot_data <- plot_data[plot_data$super_pathway == input$l2_superpathway, ]
      }

      subcat_summary <- plot_data %>%
        dplyr::group_by(sub_pathway, group) %>%
        dplyr::summarise(
          mean_gr = mean(gene_ratio, na.rm = TRUE),
          .groups = "drop"
        )

      max_val <- max(abs(subcat_summary$mean_gr), na.rm = TRUE)

      p <- ggplot(subcat_summary,
                  aes(x = group, y = sub_pathway, fill = mean_gr)) +
        geom_tile(color = "white") +
        geom_text(aes(label = round(mean_gr, 2)), size = 2.5) +
        scale_fill_gradient2(
          low = "#6366f1", mid = "white", high = "#e11d48",
          midpoint = 0, limits = c(-max_val, max_val)
        ) +
        theme_minimal() +
        theme(axis.text.x = element_text(angle = 45, hjust = 1),
              axis.text.y = element_text(size = 8)) +
        labs(title = "Sub-pathways: Net Gene Ratios",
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
      plot_data <- prioritized_all_groups()[prioritized_all_groups()$group == input$lollipop_group, ]

      plot_long <- plot_data %>%
        dplyr::select(super_pathway, pathway, gene_ratio_up, gene_ratio_down,
                      afc_up, afc_down) %>%
        tidyr::pivot_longer(
          cols = c(gene_ratio_up, gene_ratio_down),
          names_to = "direction",
          values_to = "gene_ratio"
        ) %>%
        dplyr::filter(
          (direction == "gene_ratio_up" & gene_ratio > 0) |
          (direction == "gene_ratio_down" & gene_ratio < 0)
        ) %>%
        dplyr::mutate(
          direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
          afc_dir = ifelse(direction == "UP", afc_up, abs(afc_down)),
          afc_dir = ifelse(is.na(afc_dir), 0, afc_dir)
        )

      p <- ggplot(plot_long, aes(x = gene_ratio, y = reorder(pathway, gene_ratio))) +
        geom_segment(aes(x = 0, xend = gene_ratio, yend = reorder(pathway, gene_ratio)),
                     color = "grey60") +
        geom_point(aes(size = abs(gene_ratio), color = direction), alpha = 0.8) +
        geom_vline(xintercept = 0, linetype = "dashed") +
        scale_color_manual(values = c("UP" = "#e11d48", "DOWN" = "#6366f1")) +
        facet_grid(super_pathway ~ ., scales = "free_y", space = "free_y") +
        theme_minimal() +
        labs(title = NULL, x = "Gene Ratio", y = NULL)

      ggsave(file, p, width = 12, height = max(10, nrow(plot_long) * 0.15))
    }
  )

  # Pathway Change download
  output$download_afc_scatter <- downloadHandler(
    filename = function() {
      paste0("Pathway_Change_", input$afc_group, "_", Sys.Date(), ".pdf")
    },
    content = function(file) {
      req(rv$combined_all)
      req("afc" %in% colnames(rv$combined_all))

      plot_data <- rv$combined_all %>%
        dplyr::filter(group == input$afc_group) %>%
        dplyr::filter(!is.na(afc), !is.na(agr), agr > 0)

      # Get enriched/prioritized subsets
      ed <- tryCatch(enriched_data(), error = function(e) plot_data[0, ])
      pr <- tryCatch(prioritized_data(), error = function(e) plot_data[0, ])

      plot_data <- plot_data %>%
        dplyr::mutate(
          layer = dplyr::case_when(
            pathway %in% pr$pathway ~ "prioritized",
            pathway %in% ed$pathway ~ "enriched",
            TRUE ~ "qc_only"
          )
        )

      sp_colors <- sp_colors_reactive()

      gray_data <- plot_data %>% dplyr::filter(layer == "qc_only")
      colored_data <- plot_data %>% dplyr::filter(layer == "enriched")
      highlight_data <- plot_data %>% dplyr::filter(layer == "prioritized")

      p <- ggplot()
      if (nrow(gray_data) > 0) {
        p <- p + geom_point(data = gray_data,
                     aes(x = agr, y = afc, size = n_de_genes_total),
                     color = "#cbd5e1", alpha = 0.3)
      }
      if (nrow(colored_data) > 0) {
        p <- p + geom_point(data = colored_data,
                     aes(x = agr, y = afc, color = super_pathway, size = n_de_genes_total),
                     alpha = 0.5)
      }
      if (nrow(highlight_data) > 0) {
        p <- p + geom_point(data = highlight_data,
                     aes(x = agr, y = afc, color = super_pathway, size = n_de_genes_total),
                     alpha = 0.9)
      }

      # Floor + percentile lines
      agr_floor <- if (!is.null(input$expert_agr_floor)) input$expert_agr_floor else 0.2
      afc_floor <- if (!is.null(input$expert_afc_floor)) input$expert_afc_floor else 0.5
      p <- p +
        geom_vline(xintercept = agr_floor, linetype = "solid", color = "#94a3b8", linewidth = 0.4) +
        geom_hline(yintercept = afc_floor, linetype = "solid", color = "#94a3b8", linewidth = 0.4)

      if (nrow(ed) > 0) {
        pctl <- if (!is.null(input$afc_percentile)) input$afc_percentile else 75
        p <- p +
          geom_vline(xintercept = stats::quantile(ed$agr, probs = pctl / 100, na.rm = TRUE),
                     linetype = "dashed", color = "#3b82f6", linewidth = 0.4) +
          geom_hline(yintercept = stats::quantile(ed$afc, probs = pctl / 100, na.rm = TRUE),
                     linetype = "dashed", color = "#3b82f6", linewidth = 0.4)
      }

      # Centroid overlay (PDF)
      if (isTRUE(input$afc_show_centroids) && nrow(ed) > 0) {
        centroids <- ed %>%
          dplyr::group_by(super_pathway) %>%
          dplyr::summarise(
            agr = mean(agr, na.rm = TRUE),
            afc = mean(afc, na.rm = TRUE),
            n = dplyr::n(),
            .groups = "drop"
          )

        p <- p +
          geom_point(data = centroids,
                     aes(x = agr, y = afc, color = super_pathway),
                     size = 6, shape = 18, stroke = 1.2) +
          ggrepel::geom_text_repel(
                     data = centroids,
                     aes(x = agr, y = afc, label = super_pathway),
                     size = 2.5, max.overlaps = 29, color = "#334155",
                     segment.color = "#cbd5e1", segment.size = 0.3)
      }

      p <- p +
        scale_color_manual(values = sp_colors) +
        scale_size_continuous(range = c(2, 10), name = "#DE Genes") +
        labs(
          title = paste("Pathway Change:", input$afc_group),
          x = "Range of Change (AGR)",
          y = "Magnitude of Change (AFC)",
          color = "Super-pathway",
          size = "#DE Genes"
        ) +
        guides(
          color = guide_legend(order = 1),
          size = guide_legend(order = 2, override.aes = list(color = "#64748b"))
        ) +
        theme_minimal() +
        theme(legend.position = "right", legend.box = "vertical",
              legend.spacing.y = unit(12, "pt"),
              panel.grid.minor = element_blank())

      ggsave(file, p, width = 14, height = 10)
    }
  )

  output$download_all_plots <- downloadHandler(
    filename = function() {
      paste0(download_prefix(), "_Plots_", Sys.Date(), ".zip")
    },
    content = function(file) {
      req(prioritized_all_groups())
      temp_dir <- file.path(tempdir(), paste0("plots_", format(Sys.time(), "%Y%m%d%H%M%S")))
      dir.create(temp_dir, showWarnings = FALSE, recursive = TRUE)
      plot_files <- c()

      # 1. Super-pathway heatmap
      tryCatch({
        sp_summary <- prioritized_all_groups() %>%
          dplyr::group_by(super_pathway, group) %>%
          dplyr::summarise(mean_gr = mean(gene_ratio, na.rm = TRUE), .groups = "drop")
        max_val <- max(abs(sp_summary$mean_gr), na.rm = TRUE)
        if (max_val == 0) max_val <- 1

        p1 <- ggplot(sp_summary, aes(x = group, y = super_pathway, fill = mean_gr)) +
          geom_tile(color = "white") +
          geom_text(aes(label = round(mean_gr, 2)), size = 3) +
          scale_fill_gradient2(low = "#6366f1", mid = "white", high = "#e11d48",
                               midpoint = 0, limits = c(-max_val, max_val)) +
          theme_minimal() +
          theme(axis.text.x = element_text(angle = 45, hjust = 1)) +
          labs(title = "Super-Pathways: Net Gene Ratios", x = "Group", y = "Super-pathway", fill = "Gene Ratio")

        f1 <- file.path(temp_dir, "01_SuperPathway_Heatmap.pdf")
        ggsave(f1, p1, width = 10, height = 12)
        plot_files <- c(plot_files, f1)
      }, error = function(e) message("Skipping super-pathway heatmap: ", e$message))

      # 2. Pathway Change plots (one per group, QC-gated data)
      for (grp in rv$groups) {
        tryCatch({
          afc_data <- rv$combined_all %>%
            dplyr::filter(group == grp, !is.na(afc), !is.na(agr), agr > 0)

          if (nrow(afc_data) > 0) {
            top_paths <- afc_data %>%
              dplyr::slice_max(order_by = pis, n = 10) %>%
              dplyr::pull(pathway)

            afc_data <- afc_data %>%
              dplyr::mutate(label_text = ifelse(pathway %in% top_paths, pathway, ""))

            sp_colors <- sp_colors_reactive()

            p2 <- ggplot(afc_data, aes(x = agr, y = afc)) +
              geom_point(aes(color = super_pathway, size = n_de_genes_total), alpha = 0.7) +
              ggrepel::geom_text_repel(aes(label = label_text), size = 2.5,
                                        max.overlaps = 20) +
              scale_color_manual(values = sp_colors) +
              scale_size_continuous(range = c(2, 10), name = "#DE Genes") +
              guides(
                color = guide_legend(order = 1),
                size = guide_legend(order = 2, override.aes = list(color = "#64748b"))
              ) +
              theme_minimal() +
              theme(legend.box = "vertical", legend.spacing.y = unit(12, "pt")) +
              labs(title = paste("Pathway Change:", grp),
                   x = "Range of Change (AGR)",
                   y = "Magnitude of Change (AFC)",
                   color = "Super-pathway")

            safe_name <- gsub("[^A-Za-z0-9_-]", "_", grp)
            f2 <- file.path(temp_dir, paste0("02_Pathway_Change_", safe_name, ".pdf"))
            ggsave(f2, p2, width = 14, height = 10)
            plot_files <- c(plot_files, f2)
          }
        }, error = function(e) message("Skipping Pathway Change for ", grp, ": ", e$message))
      }

      # 3. Sub-pathway heatmap
      tryCatch({
        subcat_summary <- prioritized_all_groups() %>%
          dplyr::group_by(sub_pathway, group) %>%
          dplyr::summarise(mean_gr = mean(gene_ratio, na.rm = TRUE), .groups = "drop")
        max_val2 <- max(abs(subcat_summary$mean_gr), na.rm = TRUE)
        if (max_val2 == 0) max_val2 <- 1

        p3 <- ggplot(subcat_summary, aes(x = group, y = sub_pathway, fill = mean_gr)) +
          geom_tile(color = "white") +
          geom_text(aes(label = round(mean_gr, 2)), size = 2.5) +
          scale_fill_gradient2(low = "#6366f1", mid = "white", high = "#e11d48",
                               midpoint = 0, limits = c(-max_val2, max_val2)) +
          theme_minimal() +
          theme(axis.text.x = element_text(angle = 45, hjust = 1),
                axis.text.y = element_text(size = 7)) +
          labs(title = "Sub-pathways: Net Gene Ratios", x = "Group", y = "Sub-pathway", fill = "Gene Ratio")

        f3 <- file.path(temp_dir, "03_SubPathway_Heatmap.pdf")
        ggsave(f3, p3, width = 10, height = max(10, length(unique(subcat_summary$sub_pathway)) * 0.2))
        plot_files <- c(plot_files, f3)
      }, error = function(e) message("Skipping sub-pathway heatmap: ", e$message))

      # 4. Lollipop plots (one per group)
      for (grp in rv$groups) {
        tryCatch({
          plot_data <- prioritized_all_groups()[prioritized_all_groups()$group == grp, ]
          plot_long <- plot_data %>%
            dplyr::select(super_pathway, pathway, gene_ratio_up, gene_ratio_down) %>%
            tidyr::pivot_longer(cols = c(gene_ratio_up, gene_ratio_down),
                                names_to = "direction", values_to = "gene_ratio") %>%
            dplyr::filter(
              (direction == "gene_ratio_up" & gene_ratio > 0) |
              (direction == "gene_ratio_down" & gene_ratio < 0)
            ) %>%
            dplyr::mutate(direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"))

          if (nrow(plot_long) == 0) next

          p4 <- ggplot(plot_long, aes(x = gene_ratio, y = reorder(pathway, gene_ratio))) +
            geom_segment(aes(x = 0, xend = gene_ratio, yend = reorder(pathway, gene_ratio)),
                         color = "grey60") +
            geom_point(aes(size = abs(gene_ratio), color = direction), alpha = 0.8) +
            geom_vline(xintercept = 0, linetype = "dashed") +
            scale_color_manual(values = c("UP" = "#e11d48", "DOWN" = "#6366f1")) +
            facet_grid(super_pathway ~ ., scales = "free_y", space = "free_y") +
            theme_minimal() +
            labs(title = NULL, x = "Gene Ratio", y = NULL)

          safe_name <- gsub("[^A-Za-z0-9_-]", "_", grp)
          f4 <- file.path(temp_dir, paste0("04_Lollipop_", safe_name, ".pdf"))
          ggsave(f4, p4, width = 12, height = max(8, nrow(plot_long) * 0.18))
          plot_files <- c(plot_files, f4)
        }, error = function(e) message("Skipping lollipop for ", grp, ": ", e$message))
      }

      # Create zip
      if (length(plot_files) > 0) {
        zip(file, plot_files, flags = "-j")
      }
    }
  )
}

# ============================================================
# Run App
# ============================================================

shinyApp(ui = ui, server = server)
