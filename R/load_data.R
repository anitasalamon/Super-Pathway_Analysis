#' Load Pathway Databases
#'
#' Loads pathway hierarchy table and GMT file
#'
#' @param pathway_database_dir Directory containing pathway database files
#' @param pathway_table_path Optional: specific path to pathway hierarchy table CSV
#' @param gmt_file_path Optional: specific path to GMT file
#' @return List containing pathway_mapping and pathway_gene_list
#' @export
#' @importFrom dplyr %>% select filter bind_rows distinct arrange
#' @importFrom utils read.csv
#' @examples
#' \dontrun{
#' databases <- load_pathway_databases("path/to/database")
#' }
load_pathway_databases <- function(pathway_database_dir,
                                   pathway_table_path = NULL,
                                   gmt_file_path = NULL) {

  message("=== Loading Pathway Databases ===")

  # Find pathway table file
  if (is.null(pathway_table_path)) {
    pathway_table_files <- list.files(
      pathway_database_dir,
      pattern = ".*SuperParentPathwayTable\\.csv$|.*[Pp]athway.*[Tt]able.*\\.csv$",
      full.names = TRUE
    )

    if (length(pathway_table_files) == 0) {
      stop("Pathway table file not found in: ", pathway_database_dir)
    }
    pathway_table_path <- pathway_table_files[1]
  }

  if (!file.exists(pathway_table_path)) {
    stop("Pathway table not found: ", pathway_table_path)
  }

  # Find GMT file
  if (is.null(gmt_file_path)) {
    gmt_files <- list.files(
      pathway_database_dir,
      pattern = "\\.gmt$",
      full.names = TRUE,
      recursive = TRUE
    )

    if (length(gmt_files) == 0) {
      stop("GMT files not found in: ", pathway_database_dir)
    }

    # Try to find superpathway GMT file first
    superpathway_gmt <- gmt_files[grep("superpathway", gmt_files, ignore.case = TRUE)]
    gmt_file_path <- if (length(superpathway_gmt) > 0) superpathway_gmt[1] else gmt_files[1]
  }

  if (!file.exists(gmt_file_path)) {
    stop("GMT file not found: ", gmt_file_path)
  }

  message("Using pathway table: ", basename(pathway_table_path))
  message("Using GMT file: ", basename(gmt_file_path))

  # Load pathway hierarchy
  message("Loading pathway hierarchy...")
  full_pathway_table <- utils::read.csv(pathway_table_path, stringsAsFactors = FALSE)

  # Create comprehensive pathway mapping
  all_pathway_mapping <- dplyr::bind_rows(
    # CAll pathways (individual pathways)
    full_pathway_table %>%
      dplyr::select(pathway = CAll.Name, super_pathway = P1.Name, subcategory = C1.Name) %>%
      dplyr::filter(!is.na(pathway) & !is.na(super_pathway) &
                    pathway != "" & super_pathway != ""),
    # C1 pathways (subcategories can also be pathways)
    full_pathway_table %>%
      dplyr::select(pathway = C1.Name, super_pathway = P1.Name) %>%
      dplyr::filter(!is.na(pathway) & !is.na(super_pathway) &
                    pathway != "" & super_pathway != "") %>%
      dplyr::mutate(subcategory = pathway)
  ) %>%
    dplyr::distinct() %>%
    dplyr::arrange(super_pathway, subcategory, pathway)

  # Load GMT
  message("Loading GMT file...")
  pathway_gene_list <- read_gmt(gmt_file_path)

  return(list(
    pathway_mapping = all_pathway_mapping,
    pathway_gene_list = pathway_gene_list,
    full_pathway_table = full_pathway_table
  ))
}


#' Load Differential Expression Results
#'
#' Loads DE results from files in either combined or split format
#'
#' @param de_results_dir Directory containing DE result files
#' @param groups_to_compare Character vector of groups to analyze
#' @param input_format Either "combined" (single file) or "split_up_down" (separate UP/DOWN files)
#' @param reference_group Reference group name (for file matching)
#' @param comparison_type Type of comparison ("reference", "all_vs_all", etc.)
#' @param gene_column Gene column name (NULL for auto-detection)
#' @param fc_column Fold change column name (NULL for auto-detection)
#' @return Named list of data frames, one per group
#' @export
#' @importFrom dplyr %>% filter bind_rows
#' @importFrom utils read.csv
#' @examples
#' \dontrun{
#' de_results <- load_de_results("data/differential_expression",
#'                               groups_to_compare = c("TreatmentA", "TreatmentB"),
#'                               input_format = "combined",
#'                               reference_group = "Control")
#' }
load_de_results <- function(de_results_dir,
                           groups_to_compare,
                           input_format = "combined",
                           reference_group = NULL,
                           comparison_type = "reference",
                           gene_column = NULL,
                           fc_column = NULL) {

  message("=== Loading Differential Expression Results ===")
  de_results_all <- list()

  if (input_format == "combined") {
    # Single-cell style: one file with positive/negative log2FC
    message("Loading combined DE format (single-cell style)...")

    for (group in groups_to_compare) {
      # Construct filename pattern
      if (comparison_type == "reference" && !is.null(reference_group)) {
        pattern <- paste0("DE_", group, "_vs_", reference_group, ".*\\.csv$")
      } else {
        pattern <- paste0("DE_", group, ".*\\.csv$")
      }

      de_files <- list.files(de_results_dir, pattern = pattern, full.names = TRUE)

      if (length(de_files) == 0) {
        warning("No DE file found for ", group)
        next
      }

      # Use the most recent file
      de_file <- de_files[length(de_files)]
      message("Loading DE results for ", group, " from: ", basename(de_file))

      # Read the results
      markers <- utils::read.csv(de_file, stringsAsFactors = FALSE)

      # Auto-detect columns if not specified
      if (is.null(gene_column)) {
        gene_column <- detect_gene_column(markers)
      }
      if (is.null(fc_column)) {
        fc_column <- detect_fc_column(markers)
      }

      # Standardize column names
      markers$gene <- markers[[gene_column]]
      markers$log2FC <- markers[[fc_column]]
      markers$group <- group

      de_results_all[[group]] <- markers

      message("  - Found ", nrow(markers), " DE genes")
      message("  - Upregulated (log2FC > 0): ", sum(markers$log2FC > 0, na.rm = TRUE))
      message("  - Downregulated (log2FC < 0): ", sum(markers$log2FC < 0, na.rm = TRUE))
    }

  } else if (input_format == "split_up_down") {
    # Bulk RNA-seq style: separate UP and DOWN files
    message("Loading split UP/DOWN format (bulk RNA-seq style)...")

    for (group in groups_to_compare) {
      # Construct filename patterns
      if (comparison_type == "reference" && !is.null(reference_group)) {
        up_pattern <- paste0("UP_.*", group, ".*vs.*", reference_group, ".*\\.csv$")
        down_pattern <- paste0("DOWN_.*", group, ".*vs.*", reference_group, ".*\\.csv$")
      } else {
        up_pattern <- paste0("UP_.*", group, ".*\\.csv$")
        down_pattern <- paste0("DOWN_.*", group, ".*\\.csv$")
      }

      up_files <- list.files(de_results_dir, pattern = up_pattern,
                            full.names = TRUE, ignore.case = TRUE)
      down_files <- list.files(de_results_dir, pattern = down_pattern,
                              full.names = TRUE, ignore.case = TRUE)

      if (length(up_files) == 0 && length(down_files) == 0) {
        warning("No UP/DOWN files found for ", group)
        next
      }

      message("Loading DE results for ", group)

      # Read UP genes
      up_genes <- NULL
      if (length(up_files) > 0) {
        up_file <- up_files[length(up_files)]
        up_genes <- utils::read.csv(up_file, stringsAsFactors = FALSE)
        up_genes$direction <- "up"
        message("  - UP genes: ", nrow(up_genes))
      }

      # Read DOWN genes
      down_genes <- NULL
      if (length(down_files) > 0) {
        down_file <- down_files[length(down_files)]
        down_genes <- utils::read.csv(down_file, stringsAsFactors = FALSE)
        down_genes$direction <- "down"
        message("  - DOWN genes: ", nrow(down_genes))
      }

      # Combine
      markers <- dplyr::bind_rows(up_genes, down_genes)

      # Auto-detect gene column if not specified
      if (is.null(gene_column)) {
        gene_column <- detect_gene_column(markers)
      }

      # Standardize column names
      markers$gene <- markers[[gene_column]]
      if ("log2FoldChange" %in% colnames(markers)) {
        markers$log2FC <- ifelse(markers$direction == "down",
                                -abs(markers$log2FoldChange),
                                abs(markers$log2FoldChange))
      } else {
        markers$log2FC <- ifelse(markers$direction == "down", -1, 1)
      }

      markers$group <- group
      de_results_all[[group]] <- markers
      message("  - Total DE genes: ", nrow(markers))
    }
  } else {
    stop("Invalid input_format. Must be 'combined' or 'split_up_down'")
  }

  if (length(de_results_all) == 0) {
    stop("No DE results could be loaded. Check your input_format and file naming patterns.")
  }

  message("Successfully loaded DE results for ", length(de_results_all), " groups\n")
  return(de_results_all)
}
