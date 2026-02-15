#!/usr/bin/env Rscript
# Install required CRAN and Bioconductor packages for the Super-Pathway app
# Usage: run from project root with `Rscript tests/install_packages`

# Load required packages (assumes they are installed)
# Install shinydashboard if missing, then load and run the app
if (!requireNamespace("shinydashboard", quietly = TRUE)) {
  install.packages("shinydashboard", repos = "https://cloud.r-project.org")
}
# Check + install if missing, then load and run the app
if (!requireNamespace("shinyWidgets", quietly = TRUE)) {
  install.packages("shinyWidgets", repos = "https://cloud.r-project.org")
}
if (!requireNamespace("colourpicker", quietly = TRUE)) {
  install.packages("colourpicker", repos = "https://cloud.r-project.org")
}
if (!requireNamespace("DT", quietly = TRUE)) {
  install.packages("DT", repos = "https://cloud.r-project.org")
}


repos <- "https://cloud.r-project.org"

cran_pkgs <- c(
	"shiny", "shinydashboard", "shinyWidgets", "colourpicker", "DT",
	"ggplot2", "dplyr", "tidyr", "plotly", "RColorBrewer",
	"circlize", "cowplot", "scales", "viridis", "knitr", "rmarkdown",
	"testthat", "curl"
)

# Bioconductor packages
bioc_pkgs <- c(
	"AnnotationDbi",
	"org.Hs.eg.db",
	"org.Mm.eg.db",
	"ComplexHeatmap"
)

install_missing_cran <- function(pkgs) {
	ip <- installed.packages()[, "Package"]
	missing <- setdiff(unique(pkgs), ip)
	if (length(missing) == 0L) return(invisible(NULL))
	install.packages(missing, repos = repos, dependencies = TRUE)
	invisible(NULL)
}

install_missing_bioc <- function(pkgs) {
	if (!requireNamespace("BiocManager", quietly = TRUE)) {
		install.packages("BiocManager", repos = repos)
	}
	ip <- installed.packages()[, "Package"]
	missing <- setdiff(unique(pkgs), ip)
	if (length(missing) == 0L) return(invisible(NULL))
	BiocManager::install(missing, ask = FALSE, update = FALSE)
	invisible(NULL)
}

main <- function() {
	install_missing_cran(cran_pkgs)
	install_missing_bioc(bioc_pkgs)

	# A minimal check that key packages load (will stop if not available)
	pkgs_to_check <- c("shiny", "AnnotationDbi", "org.Hs.eg.db", "org.Mm.eg.db")
	for (p in pkgs_to_check) {
		if (!suppressWarnings(requireNamespace(p, quietly = TRUE))) {
			stop("Package not available after installation: ", p)
		}
	}
	invisible(NULL)
}

if (identical(Sys.getenv("R_SCRIPT_RUN"), "1") || interactive() || (sys.nframe() == 0L)) {
	main()
}

