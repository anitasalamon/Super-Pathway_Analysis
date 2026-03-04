# reactome_analysis.R
# Integration module that connects Reactome data with the analysis pipeline
# This replaces the need for pre-downloaded MsigDB files


#' Load Pre-built Reactome Data Files
#'
#' Looks for pre-generated hierarchy CSV and GMT files in
#' database/reactome/{version}/prebuilt/. Returns NULL if files not found,
#' allowing fallback to raw file parsing.
#'
#' @param version Character. Reactome version, e.g. "V95" or "V91"
#' @param species Character. "human" or "mouse"
#' @param base_dir Character. Project root directory. Auto-detected if NULL.
#'
#' @return List with \code{hierarchy} (data.frame) and \code{gmt_list} (named list),
#'   or NULL if pre-built files are not found.
#' @keywords internal
load_prebuilt_reactome <- function(version, species, base_dir = NULL) {

  if (is.null(base_dir)) {
    # Auto-detect: look for database/ relative to working dir, parent, or grandparent
    candidates <- c(
      file.path(getwd(), "database"),
      file.path(dirname(getwd()), "database"),
      file.path(dirname(dirname(getwd())), "database")
    )
    for (cand in candidates) {
      if (dir.exists(cand)) {
        base_dir <- dirname(cand)
        break
      }
    }
    if (is.null(base_dir)) return(NULL)
  }

  prebuilt_dir <- file.path(base_dir, "database", "reactome", version, "prebuilt")

  hierarchy_path <- file.path(prebuilt_dir, paste0(species, "_hierarchy.csv"))
  gmt_path <- file.path(prebuilt_dir, paste0(species, "_gmt.gmt"))

  if (!file.exists(hierarchy_path) || !file.exists(gmt_path)) {
    message("Pre-built files not found for ", version, "/", species)
    return(NULL)
  }

  message("Loading pre-built data from: ", prebuilt_dir)

  hierarchy <- utils::read.csv(hierarchy_path, stringsAsFactors = FALSE)
  # Ensure is_leaf is logical (in case CSV reads it as integer)
  if ("is_leaf" %in% colnames(hierarchy)) {
    hierarchy$is_leaf <- as.logical(hierarchy$is_leaf)
  }
  class(hierarchy) <- c("pathway_hierarchy", class(hierarchy))

  gmt_list <- read_gmt_file(gmt_path)

  list(
    hierarchy = hierarchy,
    gmt_list = gmt_list
  )
}


#' Run SuperPathway Analysis with Reactome Database
#'
#' Main function to run complete super-pathway enrichment analysis using
#' Reactome pathway data downloaded directly from reactome.org.
#'
#' @param de_data Either a data.frame of DE results OR a path to a directory containing DE files.
#'   If a data.frame, must contain gene and log2FC columns.
#'   If a path, files will be loaded according to input_format parameter.
#' @param species Character. Species to use: "human" or "mouse"
#' @param gene_column Character. Name of gene column in DE data (default: auto-detect)
#' @param fc_column Character. Name of log2 fold change column (default: auto-detect)
#' @param padj_column Character. Name of adjusted p-value column (default: auto-detect).
#'   Required — analysis will stop if no p-value column is found.
#' @param padj_threshold Numeric. Adjusted p-value threshold for filtering DE genes (default: 0.05).
#'   Only genes with padj < padj_threshold will be included in analysis.
#' @param reactome_version Character. Reactome version to use, e.g. "V95" or "V91" (default: "V95").
#'   Uses pre-built hierarchy and GMT files when available.
#' @param cache_dir Character. Directory to cache Reactome data (default: package cache)
#' @param output_dir Character. Directory for output files (default: current directory)
#' @param max_pathway_size Integer. Maximum genes per pathway (default: NULL, no limit)
#' @param agr_threshold Numeric. Minimum AGR for enrichment cutoff (default: 0.2).
#' @param afc_threshold Numeric. Minimum AFC for enrichment cutoff (default: 0.5).
#' @param group_name Character. Name for this analysis group (default: "Analysis")
#' @param force_download Logical. Force re-download of Reactome data (default: FALSE)
#'
#' @return List containing:
#'   \itemize{
#'     \item all_pathways_raw: Raw pathway-direction combinations
#'     \item pathway_level: Pathway-level summaries
#'     \item pathway_results_filtered: Filtered significant pathways
#'     \item summary_stats: Analysis summary statistics
#'     \item reactome_data: The loaded Reactome data (for reference)
#'   }
#'
#' @examples
#' \dontrun{
#' # Using a data frame of DE results with p-value filtering
#' de_results <- data.frame(
#'   gene = c("Trp53", "Brca1", "Egfr", "Myc", "Gapdh"),
#'   log2FC = c(2.5, -1.8, 3.2, -2.1, 0.1),
#'   padj = c(0.001, 0.01, 0.005, 0.02, 0.8)
#' )
#' # Only genes with padj < 0.05 will be used (Gapdh excluded)
#' results <- run_reactome_analysis(de_results, species = "mouse")
#'
#' # Using custom p-value threshold
#' results <- run_reactome_analysis(
#'   de_data = de_results,
#'   species = "mouse",
#'   padj_threshold = 0.01  # More stringent
#' )
#'
#' # Skip p-value filtering (use all genes)
#' results <- run_reactome_analysis(
#'   de_data = de_results,
#'   species = "mouse",
#'   padj_column = NULL  # No filtering
#' )
#' }
#'
#' @export
run_reactome_analysis <- function(de_data,
                                   species = c("human", "mouse"),
                                   gene_column = NULL,
                                   fc_column = NULL,
                                   padj_column = "auto",
                                   padj_threshold = 0.05,
                                   reactome_version = "V95",
                                   cache_dir = NULL,
                                   output_dir = ".",
                                   max_pathway_size = NULL,
                                   agr_threshold = 0.2,
                                   afc_threshold = 0.5,
                                   group_name = "Analysis",
                                   force_download = FALSE) {

  species <- match.arg(species)

  message("\n", strrep("=", 60))
  message("SuperPathway Analysis with Reactome Database")
  message(strrep("=", 60))
  message("Species: ", species)
  message("Started at: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
  message("")

 # ============================================================
 # Steps 1-3: Load hierarchy + GMT (prebuilt or from scratch)
 # ============================================================

  prebuilt <- load_prebuilt_reactome(reactome_version, species)
  reactome_data <- NULL

  if (!is.null(prebuilt)) {
    message("Steps 1-3: Using pre-built data (", reactome_version, "/", species, ")")
    hierarchy <- prebuilt$hierarchy
    gmt_list <- prebuilt$gmt_list

    message("  Hierarchy: ", length(unique(hierarchy$P1)), " super-pathways (Tier 1), ",
            length(unique(hierarchy$C1)), " sub-pathways (Tier 2), ",
            length(unique(hierarchy$CAll)), " Tier 3 pathways")
    message("  GMT pathways (all sizes): ", length(gmt_list))

  } else {
    message("Step 1: Loading Reactome pathway data (no prebuilt data found)...")

    reactome_data <- load_reactome_data(
      species = species,
      cache_dir = cache_dir,
      force_download = force_download
    )

    message("  Reactome version: ", reactome_data$version)
    message("  Total pathways: ", length(unique(reactome_data$pe_mapping$pathway_id)))
    message("  Total genes: ", length(unique(reactome_data$pe_mapping$gene_symbol)))

    message("\nStep 2: Building pathway hierarchy...")
    hierarchy <- build_pathway_hierarchy(reactome_data)

    message("\nStep 3: Creating pathway gene sets...")
    gmt_list <- create_gmt_list(
      reactome_data,
      terminal_only = FALSE,
      min_genes = 1,
      max_genes = NULL,
      use_pathway_names = TRUE
    )
    message("  Pathways (all sizes): ", length(gmt_list))
  }

  # ============================================================
  # Step 4: Process DE Data
  # ============================================================

  message("\nStep 4: Processing differential expression data...")

  # Handle different input types
  if (is.data.frame(de_data)) {
    # Direct data frame input
    de_results_all <- process_de_dataframe(
      de_data,
      gene_column = gene_column,
      fc_column = fc_column,
      padj_column = padj_column,
      padj_threshold = padj_threshold,
      group_name = group_name
    )
  } else if (is.character(de_data) && dir.exists(de_data)) {
    # Directory path - not yet supported in this simplified version
    stop("Directory input not yet supported. Please provide a data.frame of DE results.")
  } else {
    stop("de_data must be a data.frame or a valid directory path")
  }

  # ============================================================
  # Step 4b: Validate gene names match selected species
  # ============================================================

  # Check if uploaded gene casing matches expected species convention
  # Mouse genes: title case (e.g., Acta2, Il6, Jak2)
  # Human genes: all uppercase (e.g., ACTA2, IL6, JAK2)
  de_genes_sample <- de_results_all[[1]]$gene
  de_genes_sample <- head(de_genes_sample[nchar(de_genes_sample) > 2], 100)

  if (length(de_genes_sample) > 0) {
    # Count genes that are all uppercase (human convention)
    n_upper <- sum(de_genes_sample == toupper(de_genes_sample))
    pct_upper <- n_upper / length(de_genes_sample)

    # Count genes that are title case (mouse convention: first letter upper, rest lower)
    n_title <- sum(grepl("^[A-Z][a-z0-9]", de_genes_sample))
    pct_title <- n_title / length(de_genes_sample)

    detected_species <- if (pct_upper > 0.7) "human" else if (pct_title > 0.5) "mouse" else "unknown"

    if (detected_species != "unknown" && detected_species != species) {
      stop(
        "Species mismatch: You selected ", toupper(species),
        " but your gene names look like ", toupper(detected_species),
        " genes (e.g., ", paste(head(de_genes_sample, 5), collapse = ", "), "). ",
        if (species == "mouse")
          "Mouse genes use title case (Acta2, Il6). Your genes are UPPERCASE — select Human instead."
        else
          "Human genes are UPPERCASE (ACTA2, IL6). Your genes are title case — select Mouse instead.",
        call. = FALSE
      )
    } else {
      message("  Gene naming convention matches selected species (", species, ")")
    }
  }

  # ============================================================
  # Step 5: Create Pathway Mapping
  # ============================================================

  message("\nStep 5: Creating pathway mapping...")

  # Convert hierarchy to the format expected by calculate_pathway_enrichment
  pathway_mapping <- create_pathway_mapping_from_hierarchy(hierarchy, gmt_list)

  message("  Mapped pathways: ", nrow(pathway_mapping))

  # ============================================================
  # Step 6: Calculate Pathway Enrichment
  # ============================================================

  message("\nStep 6: Calculating pathway enrichment...")

  all_pathways_raw <- calculate_pathway_enrichment(
    de_results_all = de_results_all,
    pathway_mapping = pathway_mapping,
    pathway_gene_list = gmt_list
  )

  # ============================================================
  # Step 7: Create Pathway Summary
  # ============================================================

  message("\nStep 7: Creating pathway summary...")

  # Create full_pathway_table format for create_pathway_summary
  full_pathway_table <- hierarchy

  pathway_level <- create_pathway_summary(
    all_pathways_raw = all_pathways_raw,
    full_pathway_table = full_pathway_table
  )

  # Step 7b: Apply quality gate (fixed: size>=10, DE>=2, computes agr/pis)
  pathway_level_unfiltered <- pathway_level
  pathway_level <- quality_gate(pathway_level)

  # ============================================================
  # Step 8: Filter Pathways (for CSV export)
  # ============================================================

  message("\nStep 8: Filtering pathways for export...")

  pathway_results_filtered <- filter_pathways(
    pathway_level = pathway_level_unfiltered,
    max_pathway_size = max_pathway_size,
    agr_threshold = agr_threshold,
    afc_threshold = afc_threshold
  )

  # ============================================================
  # Step 9: Save Results
  # ============================================================

  message("\nStep 9: Saving results...")

  # Create output directory
  date_str <- format(Sys.Date(), "%Y%m%d")
  result_dir <- file.path(output_dir, paste0("Reactome_Analysis_", species, "_", date_str))
  dir.create(result_dir, recursive = TRUE, showWarnings = FALSE)

  # Save results with group name in filename to avoid overwriting
  utils::write.csv(all_pathways_raw,
                   file.path(result_dir, paste0(group_name, "_All_Pathway_Results_Raw.csv")),
                   row.names = FALSE)

  utils::write.csv(pathway_level,
                   file.path(result_dir, paste0(group_name, "_Pathway_Level_Summary_All.csv")),
                   row.names = FALSE)

  utils::write.csv(pathway_results_filtered,
                   file.path(result_dir, paste0(group_name, "_Pathway_Level_Summary_Filtered.csv")),
                   row.names = FALSE)

  # Save hierarchy for reference (only once, no group prefix needed)
  hierarchy_file <- file.path(result_dir, "Reactome_Hierarchy.csv")
  if (!file.exists(hierarchy_file)) {
    utils::write.csv(hierarchy, hierarchy_file, row.names = FALSE)
  }

  message("  Results saved to: ", result_dir)

  # ============================================================
  # Summary Statistics
  # ============================================================

  summary_stats <- list(
    species = species,
    reactome_version = if (!is.null(reactome_data)) reactome_data$version else reactome_version,
    n_input_genes = nrow(de_results_all[[1]]),
    n_genes_up = sum(de_results_all[[1]]$log2FC > 0),
    n_genes_down = sum(de_results_all[[1]]$log2FC < 0),
    n_pathways_tested = length(unique(all_pathways_raw$pathway)),
    n_pathways_significant = length(unique(pathway_results_filtered$pathway)),
    n_superpathways = length(unique(pathway_results_filtered$super_pathway)),
    analysis_date = as.character(Sys.Date()),
    output_directory = result_dir
  )

  message("\n", strrep("=", 60))
  message("Analysis Complete!")
  message(strrep("=", 60))
  message("Input genes: ", summary_stats$n_input_genes,
          " (", summary_stats$n_genes_up, " up, ",
          summary_stats$n_genes_down, " down)")
  message("Pathways tested: ", summary_stats$n_pathways_tested)
  message("Significant pathways: ", summary_stats$n_pathways_significant)
  message("Super-pathways represented: ", summary_stats$n_superpathways)
  message("Results saved to: ", result_dir)

  # Return results
  return(invisible(list(
    all_pathways_raw = all_pathways_raw,
    pathway_level_unfiltered = pathway_level_unfiltered,
    pathway_level = pathway_level,
    pathway_results_filtered = pathway_results_filtered,
    summary_stats = summary_stats,
    reactome_data = reactome_data,
    hierarchy = hierarchy,
    gmt_list = gmt_list,
    output_directory = result_dir
  )))
}


#' Process DE Data Frame
#'
#' Standardizes a DE data frame for the analysis pipeline with optional
#' p-value filtering.
#'
#' @param de_data Data frame with DE results
#' @param gene_column Gene column name (NULL for auto-detect)
#' @param fc_column Fold change column name (NULL for auto-detect)
#' @param padj_column Adjusted p-value column name ("auto" for auto-detect,
#'   NULL to skip filtering)
#' @param padj_threshold P-value threshold for filtering (default: 0.05)
#' @param group_name Name for this analysis group
#'
#' @return Named list with single element containing standardized DE data
#' @keywords internal
process_de_dataframe <- function(de_data,
                                  gene_column = NULL,
                                  fc_column = NULL,
                                  padj_column = "auto",
                                  padj_threshold = 0.05,
                                  group_name = "Analysis") {


  original_total <- nrow(de_data)
  message("  Input genes: ", original_total)

  # Auto-detect gene column
  if (is.null(gene_column)) {
    possible_gene_cols <- c("gene", "symbol", "gene_symbol", "Gene", "SYMBOL",
                            "mgi_symbol", "gene_name", "GENE")
    gene_column <- intersect(possible_gene_cols, colnames(de_data))[1]

    if (is.na(gene_column)) {
      # Check if first column looks like genes
      if (is.character(de_data[[1]])) {
        gene_column <- colnames(de_data)[1]
        message("  Using first column as gene column: ", gene_column)
      } else {
        stop("Could not detect gene column. Please specify gene_column parameter.")
      }
    } else {
      message("  Detected gene column: ", gene_column)
    }
  }

  # Auto-detect fold change column
  if (is.null(fc_column)) {
    possible_fc_cols <- c("log2FC", "log2FoldChange", "avg_log2FC", "logFC", "FC", "foldchange")
    fc_column <- intersect(possible_fc_cols, colnames(de_data))[1]

    if (is.na(fc_column)) {
      stop("Could not detect fold change column. Please specify fc_column parameter.")
    }
    message("  Detected fold change column: ", fc_column)
  }

  # Auto-detect or validate adjusted p-value column
  if (!is.null(padj_column)) {
    if (padj_column == "auto") {
      possible_padj_cols <- c("padj", "p_val_adj", "FDR", "adj.P.Val", "qvalue",
                              "p.adjust", "BH", "fdr", "adjusted_pvalue")
      padj_column <- intersect(possible_padj_cols, colnames(de_data))[1]

      if (is.na(padj_column)) {
        stop(
          "No adjusted p-value column found in your DE file. ",
          "SuperPathway Analysis requires an adjusted p-value column to filter significant genes (padj < ", padj_threshold, ").\n",
          "  Accepted column names: padj, p_val_adj, FDR, adj.P.Val, qvalue, p.adjust, BH, fdr, adjusted_pvalue\n",
          "  Your columns: ", paste(colnames(de_data), collapse = ", "),
          call. = FALSE
        )
      } else {
        message("  Detected p-value column: ", padj_column)
      }
    } else {
      # User specified a column - verify it exists
      if (!padj_column %in% colnames(de_data)) {
        stop("Specified padj_column '", padj_column, "' not found in data. ",
             "Available columns: ", paste(colnames(de_data), collapse = ", "))
      }
      message("  Using p-value column: ", padj_column)
    }
  }

  # Standardize data
  de_data$gene <- de_data[[gene_column]]
  de_data$log2FC <- de_data[[fc_column]]

  # Auto-convert raw fold change to log2 scale
  if (tolower(fc_column) %in% c("fc", "foldchange")) {
    n_neg <- sum(de_data$log2FC <= 0, na.rm = TRUE)
    if (n_neg > 0) {
      warning("FC column contains ", n_neg, " values <= 0; these become NA after log2.")
    }
    de_data$log2FC <- log2(de_data$log2FC)
    message("  NOTE: Converted '", fc_column, "' from raw fold change to log2 scale")
  }

  de_data$group <- group_name

  # Remove rows with missing gene/FC values
  de_data <- de_data[!is.na(de_data$gene) & !is.na(de_data$log2FC), ]
  n_after_na <- nrow(de_data)

  if (n_after_na < original_total) {
    message("  Removed ", original_total - n_after_na, " rows with missing gene/FC values")
  }

  # Apply p-value filtering if column is available
  if (!is.null(padj_column)) {
    de_data$padj <- de_data[[padj_column]]

    # Count genes before filtering
    n_before_filter <- nrow(de_data)

    # Remove rows with NA p-values first
    n_na_pval <- sum(is.na(de_data$padj))
    if (n_na_pval > 0) {
      message("  Note: ", n_na_pval, " genes have NA p-values (excluded from filtering)")
    }

    # Filter by p-value threshold
    de_data <- de_data[!is.na(de_data$padj) & de_data$padj < padj_threshold, ]
    n_after_filter <- nrow(de_data)

    message("  Filtering by ", padj_column, " < ", padj_threshold, ":")
    message("    Before: ", n_before_filter, " genes")
    message("    After:  ", n_after_filter, " genes")
    message("    Removed: ", n_before_filter - n_after_filter - n_na_pval, " non-significant genes")

    if (n_after_filter == 0) {
      stop("No genes passed the p-value filter (", padj_column, " < ", padj_threshold, "). ",
           "Consider using a less stringent threshold or check your p-value column.")
    }
  } else {
    message("  P-value filtering: SKIPPED (using all ", nrow(de_data), " genes)")
  }

  # Final summary
  message("  Final DE genes for analysis: ", nrow(de_data))
  message("    Upregulated (log2FC > 0): ", sum(de_data$log2FC > 0))
  message("    Downregulated (log2FC < 0): ", sum(de_data$log2FC < 0))

  # Return as named list (format expected by calculate_pathway_enrichment)
  result <- list()
  result[[group_name]] <- de_data
  return(result)
}


#' Create Pathway Mapping from Hierarchy
#'
#' Converts the 3-tier hierarchy to the format expected by calculate_pathway_enrichment.
#'
#' @param hierarchy Data frame from build_pathway_hierarchy()
#' @param gmt_list Named list from create_gmt_list()
#'
#' @return Data frame with pathway, super_pathway, and sub_pathway columns
#' @keywords internal
create_pathway_mapping_from_hierarchy <- function(hierarchy, gmt_list) {

  # Get pathway names that are in the GMT list
  gmt_pathway_names <- names(gmt_list)

  # Create mapping using pathway names
  pathway_mapping <- data.frame(
    pathway = hierarchy$CAll.Pathway,
    super_pathway = hierarchy$P1.Name,  # Use uppercase for consistency
    sub_pathway = hierarchy$C1.Name,
    stringsAsFactors = FALSE
  )

  # Filter to only pathways in the GMT
  pathway_mapping <- pathway_mapping[pathway_mapping$pathway %in% gmt_pathway_names, ]

  # Remove duplicates
  pathway_mapping <- unique(pathway_mapping)

  return(pathway_mapping)
}


#' Quick Reactome Analysis
#'
#' Simplified wrapper for quick pathway analysis with sensible defaults.
#'
#' @param genes Character vector of gene symbols OR data.frame with gene and log2FC columns.
#'   If a data.frame with padj column, filtering will be applied automatically.
#' @param species "human" or "mouse"
#' @param direction If genes is a character vector, specify "up", "down", or "mixed"
#' @param padj_threshold P-value threshold if data.frame has padj column (default: 0.05)
#' @param ... Additional arguments passed to run_reactome_analysis()
#'
#' @return Filtered pathway results
#'
#' @examples
#' \dontrun{
#' # Quick analysis with gene list (no p-value filtering needed)
#' results <- quick_reactome_analysis(c("Trp53", "Brca1", "Myc"), species = "mouse", direction = "up")
#'
#' # Quick analysis with DE data frame (auto-filters by padj < 0.05)
#' de_genes <- data.frame(gene = c("TP53", "BRCA1"), log2FC = c(2.5, -1.8), padj = c(0.01, 0.03))
#' results <- quick_reactome_analysis(de_genes, species = "human")
#' }
#'
#' @export
quick_reactome_analysis <- function(genes, species = c("human", "mouse"),
                                     direction = c("mixed", "up", "down"),
                                     padj_threshold = 0.05, ...) {

  species <- match.arg(species)
  direction <- match.arg(direction)

  # Convert gene vector to data frame if needed
  if (is.character(genes)) {
    # Assign log2FC based on direction
    fc_values <- switch(direction,
                        "up" = rep(1, length(genes)),
                        "down" = rep(-1, length(genes)),
                        "mixed" = rep(c(1, -1), length.out = length(genes)))

    de_data <- data.frame(
      gene = genes,
      log2FC = fc_values,
      stringsAsFactors = FALSE
    )

    # No p-value column for gene lists - skip filtering
    results <- run_reactome_analysis(de_data, species = species,
                                      padj_column = NULL, ...)
  } else if (is.data.frame(genes)) {
    de_data <- genes
    # Let run_reactome_analysis auto-detect padj column
    results <- run_reactome_analysis(de_data, species = species,
                                      padj_threshold = padj_threshold, ...)
  } else {
    stop("genes must be a character vector or data.frame")
  }

  # Return just the filtered results for quick access
  return(results$pathway_results_filtered)
}


#' Get Available Reactome Super-Pathways
#'
#' Returns a summary of available super-pathways (top-level categories) in Reactome.
#'
#' @param species "human" or "mouse"
#' @param cache_dir Cache directory for Reactome data
#'
#' @return Data frame with super-pathway names and statistics
#'
#' @examples
#' \dontrun{
#' super_pathways <- get_reactome_superpathways("mouse")
#' print(super_pathways)
#' }
#'
#' @export
get_reactome_superpathways <- function(species = c("human", "mouse"), cache_dir = NULL) {

  species <- match.arg(species)

  # Load Reactome data
  reactome_data <- load_reactome_data(species = species, cache_dir = cache_dir)

  # Build hierarchy
  hierarchy <- build_pathway_hierarchy(reactome_data)

  # Get summary
  summary <- get_superpathway_summary(hierarchy, reactome_data$pathway_relations)

  return(summary)
}


#' Export Reactome Database Files
#'
#' Exports the generated hierarchy and GMT files for offline use or sharing.
#'
#' @param species "human" or "mouse"
#' @param output_dir Directory to save files
#' @param cache_dir Cache directory for Reactome data
#' @param min_genes Minimum genes per pathway for GMT
#' @param max_genes Maximum genes per pathway for GMT
#'
#' @return List with paths to exported files
#'
#' @examples
#' \dontrun{
#' files <- export_reactome_database("mouse", output_dir = "my_database")
#' }
#'
#' @export
export_reactome_database <- function(species = c("human", "mouse"),
                                      output_dir = ".",
                                      cache_dir = NULL,
                                      min_genes = 10,
                                      max_genes = 500) {

  species <- match.arg(species)

  # Use the existing generate_gmt_files function
  result <- generate_gmt_files(
    species = species,
    output_dir = output_dir,
    cache_dir = cache_dir,
    min_genes = min_genes,
    max_genes = max_genes
  )

  return(result)
}
