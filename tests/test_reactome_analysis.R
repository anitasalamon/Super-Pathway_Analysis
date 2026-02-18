# test_reactome_analysis.R
# Test script for the integrated Reactome analysis pipeline
#
# Run this script from the R console:
#   source("tests/test_reactome_analysis.R")
#
# Or run in the terminal:
#   Rscript tests/test_reactome_analysis.R

# Set working directory
setwd("/home/anita/Documents/SMC-SuperPathway-Analysis")

# Source all R files directly (since package may not be installed)
r_files <- list.files("R", pattern = "\\.R$", full.names = TRUE)
for (f in r_files) {
  source(f)
}

# Load required libraries
suppressPackageStartupMessages({
  library(dplyr)
  library(AnnotationDbi)
  library(org.Mm.eg.db)
})

message("\n", strrep("=", 70))
message("Testing SuperPathwayAnalysis with Reactome Integration")
message(strrep("=", 70), "\n")

# ============================================================
# Test 1: Load Reactome Data (Mouse)
# ============================================================

message("TEST 1: Loading Reactome data for mouse...")
message(strrep("-", 50))

mouse_data <- load_reactome_data("mouse", cache_dir = "test_cache")

message("\nReactome version: ", mouse_data$version)
message("Species: ", mouse_data$species)
message("Total gene-pathway associations: ", nrow(mouse_data$pe_mapping))
message("Unique genes: ", length(unique(mouse_data$pe_mapping$gene_symbol)))
message("Unique pathways: ", length(unique(mouse_data$pe_mapping$pathway_id)))

message("\nSample gene symbols (first 10):")
print(head(unique(mouse_data$pe_mapping$gene_symbol), 10))

# ============================================================
# Test 2: Build Hierarchy
# ============================================================

message("\n\nTEST 2: Building pathway hierarchy...")
message(strrep("-", 50))

hierarchy <- build_pathway_hierarchy(mouse_data)
print(hierarchy)

# ============================================================
# Test 3: Create GMT List
# ============================================================

message("\n\nTEST 3: Creating GMT list...")
message(strrep("-", 50))

gmt_list <- create_gmt_list(mouse_data, min_genes = 10, max_genes = 500)

message("\nPathway size distribution:")
print(get_pathway_size_distribution(gmt_list))

# ============================================================
# Test 4: Run Analysis with Sample DE Genes
# ============================================================

message("\n\nTEST 4: Running full analysis with sample DE genes...")
message(strrep("-", 50))

# Create sample DE gene data (real mouse genes)
# These are genes involved in various pathways
sample_de_genes <- data.frame(
  gene = c(
    # Cell cycle genes (up-regulated)
    "Cdk1", "Ccnb1", "Ccna2", "Plk1", "Aurka", "Bub1", "Cdc20", "Ccnb2",
    # Apoptosis genes (down-regulated)
    "Bcl2", "Casp3", "Bax", "Bid", "Casp9", "Cycs",
    # Signal transduction (mixed)
    "Mapk1", "Mapk3", "Akt1", "Pik3ca", "Raf1", "Src",
    # Metabolism genes (up)
    "Ldha", "Pkm", "Hk2", "Gapdh", "Eno1",
    # DNA repair (down)
    "Brca1", "Rad51", "Atm", "Chek1", "Tp53"
  ),
  log2FC = c(
    # Cell cycle (up)
    2.5, 3.1, 2.8, 2.2, 1.9, 2.4, 2.7, 2.3,
    # Apoptosis (down)
    -1.8, -2.1, -1.5, -1.7, -1.9, -1.6,
    # Signal transduction (mixed)
    1.2, 0.8, -0.9, 1.1, 0.7, -0.6,
    # Metabolism (up)
    1.8, 2.0, 1.5, 1.3, 1.7,
    # DNA repair (down)
    -2.3, -2.0, -1.8, -1.6, -2.5
  ),
  padj = runif(30, 0.0001, 0.05),
  stringsAsFactors = FALSE
)

message("\nSample DE genes input:")
message("  Total genes: ", nrow(sample_de_genes))
message("  Upregulated: ", sum(sample_de_genes$log2FC > 0))
message("  Downregulated: ", sum(sample_de_genes$log2FC < 0))

# Run the full analysis
results <- run_reactome_analysis(
  de_data = sample_de_genes,
  species = "mouse",
  cache_dir = "test_cache",
  output_dir = "test_cache/output",
  agr_threshold = 0.1,  # Lower threshold for test data
  afc_threshold = 0.3,  # Lower threshold for test data
  group_name = "Test_Sample"
)

# ============================================================
# Test 5: Examine Results
# ============================================================

message("\n\nTEST 5: Examining results...")
message(strrep("-", 50))

message("\nRaw pathway results (first 10 rows):")
print(head(results$all_pathways_raw, 10))

message("\nFiltered significant pathways:")
if (nrow(results$pathway_results_filtered) > 0) {
  print(results$pathway_results_filtered[, c("super_pathway", "subcategory", "pathway",
                                              "gene_ratio", "n_de_genes_total")])
} else {
  message("  No pathways met the significance threshold.")
  message("  This may be expected with a small test gene set.")
  message("\n  All pathway-level results (first 10):")
  print(head(results$pathway_level[, c("super_pathway", "pathway", "gene_ratio", "n_de_genes_total")], 10))
}

message("\nSummary statistics:")
print(as.data.frame(results$summary_stats))

# ============================================================
# Test 6: Quick Analysis Function
# ============================================================

message("\n\nTEST 6: Testing quick_reactome_analysis()...")
message(strrep("-", 50))

# Quick analysis with just gene names
quick_results <- quick_reactome_analysis(
  genes = c("Trp53", "Brca1", "Brca2", "Atm", "Chek2", "Rad51", "Palb2"),
  species = "mouse",
  direction = "down",
  cache_dir = "test_cache",
  output_dir = "test_cache/output",
  agr_threshold = 0.05,
  afc_threshold = 0.1
)

message("\nQuick analysis results:")
if (nrow(quick_results) > 0) {
  print(quick_results[, c("super_pathway", "pathway", "gene_ratio")])
} else {
  message("  No significant pathways found (expected with small gene set)")
}

# ============================================================
# Test 7: Get Super-Pathways
# ============================================================

message("\n\nTEST 7: Getting available super-pathways...")
message(strrep("-", 50))

super_pathways <- get_reactome_superpathways("mouse", cache_dir = "test_cache")
message("\nTop 10 super-pathways by pathway count:")
print(head(super_pathways, 10))

# ============================================================
# Summary
# ============================================================

message("\n", strrep("=", 70))
message("All tests completed!")
message(strrep("=", 70))
message("\nOutput files saved to: test_cache/output/")
message("\nKey functions tested:")
message("  - load_reactome_data()")
message("  - build_pathway_hierarchy()")
message("  - create_gmt_list()")
message("  - run_reactome_analysis()")
message("  - quick_reactome_analysis()")
message("  - get_reactome_superpathways()")

# List output files
output_dirs <- list.dirs("test_cache/output", recursive = FALSE)
if (length(output_dirs) > 0) {
  message("\nGenerated output directories:")
  for (dir in output_dirs) {
    message("  ", dir)
    files <- list.files(dir, full.names = FALSE)
    for (f in files) {
      message("    - ", f)
    }
  }
}

message("\nPhase 3 integration complete!")
