#' Create Pathway-Level Summary
#'
#' Aggregates directional pathway results into pathway-level summaries with net enrichment
#'
#' @param all_pathways_raw Data frame with pathway-direction combinations
#' @param full_pathway_table Data frame with full pathway hierarchy information
#' @return Data frame with pathway-level summaries
#' @export
#' @importFrom dplyr %>% group_by summarise mutate select left_join filter
#' @examples
#' \dontrun{
#' pathway_summary <- create_pathway_summary(raw_results, pathway_table)
#' }
create_pathway_summary <- function(all_pathways_raw, full_pathway_table) {

  message("\n=== Creating Pathway-Level Summary ===")

  # Create pathway-level summary
  # Aggregates UP and DOWN directions into net pathway enrichment
  pathway_level <- all_pathways_raw %>%
    dplyr::group_by(super_pathway, subcategory, pathway, group) %>%
    dplyr::summarise(
      # Net gene ratio (sum of signed ratios: up is positive, down is negative)
      gene_ratio = sum(gene_ratio_signed, na.rm = TRUE),
      # Gene counts
      n_de_genes_up = sum(n_de_genes[direction == "up"], na.rm = TRUE),
      n_de_genes_down = sum(n_de_genes[direction == "down"], na.rm = TRUE),
      n_de_genes_total = n_de_genes_up + n_de_genes_down,
      n_pathway_genes = unique(n_pathway_genes)[1],
      # Separate gene lists
      overlapping_genes_up = paste(unique(unlist(strsplit(
        paste(overlapping_genes[direction == "up"], collapse = ";"), ";"))),
        collapse = ";"),
      overlapping_genes_down = paste(unique(unlist(strsplit(
        paste(overlapping_genes[direction == "down"], collapse = ";"), ";"))),
        collapse = ";"),
      overlapping_genes_all = paste(unique(unlist(strsplit(
        paste(overlapping_genes, collapse = ";"), ";"))), collapse = ";"),
      .groups = "drop"
    ) %>%
    # Clean up empty gene lists
    dplyr::mutate(
      overlapping_genes_up = ifelse(overlapping_genes_up == "" | overlapping_genes_up == "UP:",
                                    NA, overlapping_genes_up),
      overlapping_genes_down = ifelse(overlapping_genes_down == "" | overlapping_genes_down == "DOWN:",
                                      NA, overlapping_genes_down),
      overlapping_genes_all = ifelse(overlapping_genes_all == "", NA, overlapping_genes_all),
      gene_ratio_up = n_de_genes_up/n_pathway_genes,
      gene_ratio_down = -(n_de_genes_down/n_pathway_genes)
    )

  # Clean pathway names using lookup tables (if available)
  if ("P1.Pathway" %in% colnames(full_pathway_table)) {
    pathway_lookup_sp <- full_pathway_table %>%
      dplyr::select(P1.Name, P1.Pathway) %>%
      dplyr::distinct(P1.Name, .keep_all = TRUE)

    pathway_level <- pathway_level %>%
      dplyr::left_join(pathway_lookup_sp, by = c("super_pathway" = "P1.Name")) %>%
      dplyr::mutate(
        super_pathway_original = super_pathway,
        super_pathway = dplyr::coalesce(P1.Pathway, super_pathway)
      ) %>%
      dplyr::select(-P1.Pathway)
  }

  if ("C1.Pathway" %in% colnames(full_pathway_table)) {
    pathway_lookup_sub <- full_pathway_table %>%
      dplyr::select(C1.Name, C1.Pathway) %>%
      dplyr::distinct(C1.Name, .keep_all = TRUE)

    pathway_level <- pathway_level %>%
      dplyr::left_join(pathway_lookup_sub, by = c("subcategory" = "C1.Name")) %>%
      dplyr::mutate(
        subcategory_original = subcategory,
        subcategory = dplyr::coalesce(C1.Pathway, subcategory)
      ) %>%
      dplyr::select(-C1.Pathway)
  }

  if ("CAll.Pathway" %in% colnames(full_pathway_table)) {
    pathway_lookup_path <- full_pathway_table %>%
      dplyr::select(CAll.Name, CAll.Pathway) %>%
      dplyr::distinct(CAll.Name, .keep_all = TRUE)

    pathway_level <- pathway_level %>%
      dplyr::left_join(pathway_lookup_path, by = c("pathway" = "CAll.Name")) %>%
      dplyr::mutate(
        pathway_original = pathway,
        pathway = dplyr::coalesce(CAll.Pathway, pathway)
      ) %>%
      dplyr::select(-CAll.Pathway)
  }

  return(pathway_level)
}


#' Filter Pathways
#'
#' Applies significance filters to pathway results based on four criteria:
#' 1. Minimum pathway size (gene set size)
#' 2. Maximum pathway size (gene set size)
#' 3. Minimum number of DE genes within pathway
#' 4. Minimum gene ratio in either direction (UP or DOWN)
#'
#' @param pathway_level Data frame with pathway-level summaries
#' @param min_pathway_size Minimum number of genes in pathway (default: 10)
#' @param max_pathway_size Maximum number of genes in pathway (default: NULL, no limit)
#' @param min_de_genes Minimum number of DE genes within pathway (default: 2)
#' @param min_effect_size Minimum gene ratio threshold (default: 0.2).
#'   A pathway passes if GR-UP >= threshold OR |GR-DOWN| >= threshold.
#' @param group_order Optional vector specifying order of groups
#' @return Filtered data frame with pathway results
#' @export
#' @importFrom dplyr %>% filter mutate across
#' @details
#' Pathways are considered significantly changed if ALL of the following are met:
#' \itemize{
#'   \item Pathway size >= min_pathway_size (default: 10 genes)
#'   \item Pathway size <= max_pathway_size (default: no limit)
#'   \item At least min_de_genes DE genes in pathway (default: 2 genes)
#'   \item GR-UP >= min_effect_size OR |GR-DOWN| >= min_effect_size (default: 0.2)
#' }
#'
#' This means >=20% of genes within the pathway were significantly changed
#' in at least one direction (up OR down).
#'
#' @examples
#' \dontrun{
#' filtered <- filter_pathways(pathway_summary, min_pathway_size = 10,
#'                             min_de_genes = 2, min_effect_size = 0.2)
#' }
filter_pathways <- function(pathway_level,
                           min_pathway_size = 10,
                           max_pathway_size = NULL,
                           min_de_genes = 2,
                           min_effect_size = 0.2,
                           group_order = NULL) {

  message("Applying pathway significance filters:")
  message("  1. Pathway size >= ", min_pathway_size, " genes")
  if (!is.null(max_pathway_size)) {
    message("  2. Pathway size <= ", max_pathway_size, " genes")
  }
  message("  ", ifelse(is.null(max_pathway_size), "2", "3"), ". DE genes in pathway >= ", min_de_genes)
  message("  ", ifelse(is.null(max_pathway_size), "3", "4"), ". GR-UP >= ", min_effect_size, " OR |GR-DOWN| >= ", min_effect_size)
  message("  Note: UP and DOWN ratios filtered independently")

  # First apply independent filtering to UP and DOWN ratios
  # Set to NA if they don't meet the threshold
  pathway_level <- pathway_level %>%
    dplyr::mutate(
      # Filter UP: set to NA if doesn't meet threshold or is 0
      gene_ratio_up = dplyr::if_else(
        gene_ratio_up >= min_effect_size,
        gene_ratio_up,
        NA_real_
      ),
      # Filter DOWN: set to NA if doesn't meet threshold or is 0
      gene_ratio_down = dplyr::if_else(
        abs(gene_ratio_down) >= min_effect_size,
        gene_ratio_down,
        NA_real_
      ),
      # Also filter the gene counts to match
      n_de_genes_up = dplyr::if_else(
        !is.na(gene_ratio_up),
        n_de_genes_up,
        NA_integer_
      ),
      n_de_genes_down = dplyr::if_else(
        !is.na(gene_ratio_down),
        n_de_genes_down,
        NA_integer_
      ),
      # Filter overlapping genes lists to match
      overlapping_genes_up = dplyr::if_else(
        !is.na(gene_ratio_up),
        overlapping_genes_up,
        NA_character_
      ),
      overlapping_genes_down = dplyr::if_else(
        !is.na(gene_ratio_down),
        overlapping_genes_down,
        NA_character_
      )
    )

  # Now filter pathways: keep if at least one direction passes
  pathway_results_filtered <- pathway_level %>%
    dplyr::filter(
      # Criterion 1: Minimum pathway size
      n_pathway_genes >= min_pathway_size,
      # Criterion 2: Maximum pathway size (if specified)
      if (!is.null(max_pathway_size)) n_pathway_genes <= max_pathway_size else TRUE,
      # Criterion 3: Minimum DE genes in pathway (use original total, checked before NA conversion)
      n_de_genes_total >= min_de_genes,
      # Criterion 4: At least one direction has significant ratio (not NA after filtering)
      !is.na(gene_ratio_up) | !is.na(gene_ratio_down)
    )

  # Recalculate gene_ratio as sum of only the significant directions
  pathway_results_filtered <- pathway_results_filtered %>%
    dplyr::mutate(
      gene_ratio = dplyr::coalesce(gene_ratio_up, 0) + dplyr::coalesce(gene_ratio_down, 0)
    )

  # Set group order
  if (!is.null(group_order)) {
    available_groups <- intersect(group_order, unique(pathway_results_filtered$group))
  } else {
    available_groups <- unique(pathway_results_filtered$group)
  }
  pathway_results_filtered$group <- factor(pathway_results_filtered$group, levels = available_groups)

  message("\nPathway filtering results:")
  message("  - Total pathways before filtering: ", nrow(pathway_level))
  message("  - Pathways after filtering: ", nrow(pathway_results_filtered))
  message("  - Unique super-pathways: ", length(unique(pathway_results_filtered$super_pathway)))

  # Report how many passed each direction
  n_up_only <- sum(!is.na(pathway_results_filtered$gene_ratio_up) & is.na(pathway_results_filtered$gene_ratio_down))
  n_down_only <- sum(is.na(pathway_results_filtered$gene_ratio_up) & !is.na(pathway_results_filtered$gene_ratio_down))
  n_both <- sum(!is.na(pathway_results_filtered$gene_ratio_up) & !is.na(pathway_results_filtered$gene_ratio_down))
  message("  - Pathways with significant UP only: ", n_up_only)
  message("  - Pathways with significant DOWN only: ", n_down_only)
  message("  - Pathways with both UP and DOWN: ", n_both)

  return(pathway_results_filtered)
}
