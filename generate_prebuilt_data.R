# generate_prebuilt_data.R
# One-time script to pre-generate hierarchy and GMT files for all version x species combos.
# Usage: Rscript generate_prebuilt_data.R
#
# Requires raw Reactome files to already exist in database/reactome/{version}/
# Outputs are saved to database/reactome/{version}/prebuilt/

# Source only the R modules needed for generation
r_dir <- file.path(getwd(), "original-build", "R")
needed_files <- c("reactome_download.R", "reactome_parser.R",
                   "hierarchy_builder.R", "gmt_builder.R")
for (f in needed_files) {
  source(file.path(r_dir, f))
}

# Load annotation packages (needed for NCBI -> symbol conversion)
suppressPackageStartupMessages({
  library(AnnotationDbi)
  library(org.Mm.eg.db)
  library(org.Hs.eg.db)
})

versions <- c("V91", "V92", "V93", "V94", "V95")
species_list <- c("mouse", "human")

for (version in versions) {
  raw_dir <- file.path("database", "reactome", version)

  if (!dir.exists(raw_dir)) {
    message("Skipping ", version, " — directory not found: ", raw_dir)
    next
  }

  prebuilt_dir <- file.path(raw_dir, "prebuilt")
  dir.create(prebuilt_dir, recursive = TRUE, showWarnings = FALSE)

  for (species in species_list) {
    message("\n", strrep("=", 60))
    message("Generating: ", version, " / ", species)
    message(strrep("=", 60), "\n")

    # Step 1: Parse raw files (load_reactome_data uses cache_dir to find .txt files)
    reactome_data <- load_reactome_data(species = species, cache_dir = raw_dir)

    # Step 2: Build 3-tier hierarchy
    hierarchy <- build_pathway_hierarchy(reactome_data)

    # Step 3: Create UNFILTERED GMT (min_genes=1, max_genes=NULL)
    # Includes terminals + intermediates; runtime filtering happens in the app
    gmt_list <- create_gmt_list(
      reactome_data,
      terminal_only = FALSE,
      min_genes = 1,
      max_genes = NULL,
      use_pathway_names = TRUE
    )

    # Step 4: Save files
    hierarchy_path <- file.path(prebuilt_dir, paste0(species, "_hierarchy.csv"))
    gmt_path <- file.path(prebuilt_dir, paste0(species, "_gmt.gmt"))

    export_hierarchy_csv(hierarchy, hierarchy_path)
    write_gmt_file(gmt_list, gmt_path)

    message("\n  Saved: ", hierarchy_path)
    message("  Saved: ", gmt_path)
    message("  Hierarchy rows: ", nrow(hierarchy))
    message("  GMT pathways: ", length(gmt_list))
  }
}

message("\n", strrep("=", 60))
message("All prebuilt data generated successfully")
message(strrep("=", 60), "\n")
