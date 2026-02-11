#' Run Super-Pathway Analysis
#'
#' Main function to run complete super-pathway enrichment analysis
#'
#' @param config Named list with analysis configuration parameters. Required fields:
#' \itemize{
#'   \item base_dir: Base analysis directory
#'   \item analysis_type: Type of analysis ("singlecell", "bulk", "timeseries")
#'   \item comparison_type: Comparison type ("reference", "all_vs_all", "pairwise")
#'   \item groups_to_compare: Character vector of groups to analyze
#'   \item pathway_database_dir: Directory containing pathway databases
#'   \item input_format: "combined" or "split_up_down"
#' }
#' Optional fields: reference_group, group_colors, min_pathway_size, min_effect_size, etc.
#'
#' @return List containing:
#' \itemize{
#'   \item all_pathways_raw: Raw pathway-direction combinations
#'   \item pathway_level: Pathway-level summaries
#'   \item pathway_results_filtered: Filtered significant pathways
#'   \item summary_stats: Analysis summary statistics
#' }
#' @export
#' @examples
#' \dontrun{
#' # Create configuration
#' config <- list(
#'   base_dir = "/path/to/analysis",
#'   analysis_type = "singlecell",
#'   comparison_type = "reference",
#'   reference_group = "Control",
#'   groups_to_compare = c("TreatmentA", "TreatmentB"),
#'   pathway_database_dir = "/path/to/database",
#'   input_format = "combined",
#'   min_pathway_size = 10,
#'   min_effect_size = 0.2
#' )
#'
#' # Run analysis
#' results <- run_superpathway_analysis(config)
#' }
run_superpathway_analysis <- function(config) {

  # Validate required config parameters
  required_params <- c("base_dir", "analysis_type", "comparison_type",
                       "groups_to_compare", "pathway_database_dir", "input_format")
  missing_params <- required_params[!required_params %in% names(config)]
  if (length(missing_params) > 0) {
    stop("Missing required configuration parameters: ", paste(missing_params, collapse = ", "))
  }

  # Set defaults for optional parameters
  if (!"work_dir_outputs" %in% names(config)) {
    config$work_dir_outputs <- file.path(config$base_dir, "outputs")
  }
  if (!"de_results_dir" %in% names(config)) {
    config$de_results_dir <- file.path(config$base_dir, "data", "differential_expression")
  }
  if (!"min_pathway_size" %in% names(config)) {
    config$min_pathway_size <- 10
  }
  if (!"min_effect_size" %in% names(config)) {
    config$min_effect_size <- 0.2
  }
  if (!"reference_group" %in% names(config)) {
    config$reference_group <- NULL
  }
  if (!"gene_column" %in% names(config)) {
    config$gene_column <- NULL
  }
  if (!"fc_column" %in% names(config)) {
    config$fc_column <- NULL
  }

  # Create output directories
  date_processed <- format(Sys.Date(), "%Y%m%d")
  pathway_dir <- file.path(config$work_dir_outputs, paste0("SuperPathway_Analysis_", date_processed))
  dir.create(pathway_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(config$work_dir_outputs, recursive = TRUE, showWarnings = FALSE)

  message("=== Super-Pathway Analysis ===")
  message("Starting analysis at: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
  message("Analysis type: ", config$analysis_type)
  message("Comparison type: ", config$comparison_type)
  message("Base directory: ", config$base_dir)
  message("Output directory: ", pathway_dir, "\n")

  # Auto-generate colors if not provided
  if (!"group_colors" %in% names(config) || is.null(config$group_colors)) {
    all_groups <- if (!is.null(config$reference_group)) {
      c(config$reference_group, config$groups_to_compare)
    } else {
      config$groups_to_compare
    }
    config$group_colors <- auto_generate_colors(all_groups)
    message("Auto-generated colors for groups")
  }

  # Set heatmap colors
  if (!"heatmap_colors" %in% names(config)) {
    config$heatmap_colors <- c("#2E5C97", "white", "#D73027")
  }

  # Load pathway databases
  databases <- load_pathway_databases(
    pathway_database_dir = config$pathway_database_dir,
    pathway_table_path = if ("pathway_table_path" %in% names(config)) config$pathway_table_path else NULL,
    gmt_file_path = if ("gmt_file_path" %in% names(config)) config$gmt_file_path else NULL
  )

  # Load DE results
  de_results_all <- load_de_results(
    de_results_dir = config$de_results_dir,
    groups_to_compare = config$groups_to_compare,
    input_format = config$input_format,
    reference_group = config$reference_group,
    comparison_type = config$comparison_type,
    gene_column = config$gene_column,
    fc_column = config$fc_column
  )

  # Calculate pathway enrichment
  all_pathways_raw <- calculate_pathway_enrichment(
    de_results_all = de_results_all,
    pathway_mapping = databases$pathway_mapping,
    pathway_gene_list = databases$pathway_gene_list
  )

  # Create pathway-level summary
  pathway_level <- create_pathway_summary(
    all_pathways_raw = all_pathways_raw,
    full_pathway_table = databases$full_pathway_table
  )

  # Filter pathways
  pathway_results_filtered <- filter_pathways(
    pathway_level = pathway_level,
    min_pathway_size = config$min_pathway_size,
    min_effect_size = config$min_effect_size,
    group_order = if ("group_order" %in% names(config)) config$group_order else NULL
  )

  # Save results
  message("\n=== Saving Results ===")

  utils::write.csv(all_pathways_raw,
            file.path(pathway_dir, "All_Pathway_Results_Raw.csv"),
            row.names = FALSE)

  utils::write.csv(pathway_level,
            file.path(pathway_dir, "Pathway_Level_Summary_All.csv"),
            row.names = FALSE)

  utils::write.csv(pathway_results_filtered,
            file.path(pathway_dir, "Pathway_Level_Summary_Filtered.csv"),
            row.names = FALSE)

  # Create supplementary table
  pathway_supplementary <- pathway_results_filtered %>%
    dplyr::arrange(group, super_pathway, subcategory, pathway) %>%
    dplyr::select(
      Group = group,
      SuperPathway = super_pathway,
      Subcategory = subcategory,
      Pathway = pathway,
      `Total Pathway Genes` = n_pathway_genes,
      `DE Genes Up` = n_de_genes_up,
      `DE Genes Down` = n_de_genes_down,
      `Total DE Genes` = n_de_genes_total,
      `Gene Ratio Up` = gene_ratio_up,
      `Gene Ratio Down` = gene_ratio_down,
      `Net Gene Ratio` = gene_ratio,
      `Genes Up` = overlapping_genes_up,
      `Genes Down` = overlapping_genes_down
    ) %>%
    dplyr::mutate(
      `Gene Ratio Up` = round(`Gene Ratio Up`, 3),
      `Gene Ratio Down` = round(`Gene Ratio Down`, 3),
      `Net Gene Ratio` = round(`Net Gene Ratio`, 3)
    )

  utils::write.csv(pathway_supplementary,
            file.path(pathway_dir, "Supplementary_Table_Pathway_Analysis.csv"),
            row.names = FALSE)

  message("Results saved to: ", pathway_dir)

  # Create visualizations
  create_superpathway_heatmap(
    pathway_results_filtered = pathway_results_filtered,
    output_file = file.path(pathway_dir, "SuperPathway_Heatmap.pdf"),
    group_colors = config$group_colors,
    heatmap_colors = config$heatmap_colors
  )

  # Summary statistics
  message("\n=== Analysis Summary ===")

  summary_stats <- list(
    n_groups_analyzed = length(de_results_all),
    n_pathways_tested = length(unique(all_pathways_raw$pathway)),
    n_pathways_significant = length(unique(pathway_results_filtered$pathway)),
    n_superpathways = length(unique(pathway_results_filtered$super_pathway)),
    analysis_date = as.character(Sys.Date()),
    analysis_type = config$analysis_type,
    comparison_type = config$comparison_type,
    base_directory = config$base_dir,
    output_directory = pathway_dir
  )

  # Print summary
  message("Analysis completed successfully!")
  message("- Groups analyzed: ", paste(names(de_results_all), collapse = ", "))
  message("- Pathways tested: ", summary_stats$n_pathways_tested)
  message("- Significant pathways: ", summary_stats$n_pathways_significant)
  message("- SuperPathways represented: ", summary_stats$n_superpathways)

  # Save summary
  utils::write.csv(as.data.frame(summary_stats),
            file.path(pathway_dir, "Analysis_Summary_Statistics.csv"),
            row.names = FALSE)

  message("Analysis completed at: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
  message("All results saved to: ", pathway_dir)

  # Return results
  return(invisible(list(
    all_pathways_raw = all_pathways_raw,
    pathway_level = pathway_level,
    pathway_results_filtered = pathway_results_filtered,
    summary_stats = summary_stats,
    output_directory = pathway_dir
  )))
}
