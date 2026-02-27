# Super-Pathway Analysis

A hierarchical pathway enrichment analysis tool for single-cell and bulk RNA-seq data, built in R Shiny.

Super-Pathway Analysis organizes differentially expressed genes into a 3-tier biological hierarchy (Super-pathway → Sub-pathway → pathway) using the Reactome database, then applies a transparent 3-stage filtering pipeline to surface the most biologically meaningful pathway changes.

![App Screenshot](docs/screenshot.png)

## How does it work?

- **Hierarchical enrichment** — Collapses Reactome's pathway tree into 3 interpretable levels
- **3-stage filtering pipeline:**
  1. **Quality Filter** - Minimum pathway size (≥10 genes) and DE gene count (≥2)
  2. **Enrichment Filter** — Filters by Absolute Gene Ratio (AGR ≥ 0.2) and Average Fold Change (AFC ≥ 0.5)
  3. **Prioritization** — Keeps pathways above the Nth percentile (default 75th) for both AGR and AFC
- **Bidirectional analysis** — Tracks upregulated and downregulated genes separately
- **Multi-group comparison** — Analyze multiple conditions/experimental groups simultaneously
- **Interactive visualizations** — Heatmaps, scatter plots, lollipop plots, and a pathway tree browser
- **Publication-ready exports** — PDF plots and CSV tables
- **Pre-built databases** — Reactome V91–V95 for human and mouse, ready to use

## Quick start

### 1. Install dependencies

```r
# CRAN packages
install.packages(c(
  "shiny", "shinydashboard", "shinyWidgets", "colourpicker",
  "ggplot2", "plotly", "dplyr", "tidyr", "readr",
  "RColorBrewer", "scales", "viridis", "DT", "cowplot"
))

# Bioconductor packages
if (!require("BiocManager")) install.packages("BiocManager")
BiocManager::install(c(
  "ComplexHeatmap", "circlize", "AnnotationDbi",
  "org.Hs.eg.db", "org.Mm.eg.db"
))

# Additional CRAN package
install.packages("ggrepel")
```

### 2. Launch the app

```r
# From RStudio: open run_app.R and run it
# From terminal: Rscript run_app.R
```

The app opens automatically in your browser.

### 3. Run an analysis

1. Upload a CSV file(s) with differential expression results (gene names, log2 fold change, adjusted p-values)
2. Select species (human or mouse) and Reactome version
3. Click **Run Analysis**
4. Explore results across the tabs and download plots/tables

## Input format

The app auto-detects common column names from popular DE tools (DESeq2, Seurat/MAST, edgeR, limma):

| Column | Accepted names |
|--------|---------------|
| Gene | `gene`, `symbol`, `gene_symbol`, `Gene`, `SYMBOL`, `mgi_symbol` |
| Fold change | `log2FC`, `log2FoldChange`, `avg_log2FC`, `logFC`, `FC` |
| Adjusted p-value | `padj`, `p_val_adj`, `FDR`, `adj.P.Val`, `qvalue` |

*FC and foldchange columns are automatically converted to log2 scale.*

## Key metrics

| Metric | Definition |
|--------|-----------|
| **AGR** (Absolute Gene Ratio) | DE genes / total pathway genes — breadth of change |
| **AFC** (Average Fold Change) | Mean \|log2FC\| of DE genes — magnitude of change |
| **PIS** (Pathway Impact Score) | AGR × AFC — composite ranking metric |

## Project structure

```
├── app/app.R                  # Shiny application
├── R/                         # Core analysis modules
│   ├── reactome_analysis.R    # Main pipeline orchestrator
│   ├── enrichment.R           # Pathway enrichment calculation
│   ├── summarize.R            # Summary, quality gate, filtering
│   ├── hierarchy_builder.R    # 3-tier hierarchy construction
│   ├── gmt_builder.R          # Pathway gene set creation
│   ├── plotting_script.R      # Visualization functions
│   └── utils.R                # Gene ratio formula, column detection
├── database/reactome/         # Pre-built Reactome data (V91–V95)
├── run_app.R                  # App launcher
└── DESCRIPTION                # Package metadata
```

## Requirements

- R ≥ 4.0.0
- See [Install dependencies](#1-install-dependencies) for required packages

## Authors

**Anita Salamon, PhD** — Computational Biologist
University of Virginia, Robert M. Berne Cardiovascular Research Center

**Vlad Serbulea, PhD** — Research Assistant Professor of Pharmacology
University of Virginia, Department of Pharmacology & Robert M. Berne Cardiovascular Research Center
