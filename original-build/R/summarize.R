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

  # Check if AFC data is available from enrichment step
  has_afc <- "sum_abs_fc" %in% colnames(all_pathways_raw)
  if (!has_afc) {
    message("  Note: sum_abs_fc column not found — AFC will not be calculated")
  }

  # Create pathway-level summary
  # Aggregates UP and DOWN directions into net pathway enrichment
  pathway_level <- all_pathways_raw %>%
    dplyr::group_by(super_pathway, sub_pathway, pathway, group) %>%
    dplyr::summarise(
      # Net gene ratio (sum of signed ratios: up is positive, down is negative)
      gene_ratio = sum(gene_ratio_signed, na.rm = TRUE),
      # Gene counts
      n_de_genes_up = sum(n_de_genes[direction == "up"], na.rm = TRUE),
      n_de_genes_down = sum(n_de_genes[direction == "down"], na.rm = TRUE),
      n_de_genes_total = n_de_genes_up + n_de_genes_down,
      n_pathway_genes = unique(n_pathway_genes)[1],
      # Separate gene lists
      up_DE_genes = paste(unique(unlist(strsplit(
        paste(overlapping_genes[direction == "up"], collapse = ";"), ";"))),
        collapse = ";"),
      down_DE_genes = paste(unique(unlist(strsplit(
        paste(overlapping_genes[direction == "down"], collapse = ";"), ";"))),
        collapse = ";"),
      all_DE_genes = paste(unique(unlist(strsplit(
        paste(overlapping_genes, collapse = ";"), ";"))), collapse = ";"),
      .groups = "drop"
    ) %>%
    # Clean up gene lists: remove direction prefixes and empty entries
    dplyr::mutate(
      up_DE_genes = gsub("^UP:", "", up_DE_genes),
      down_DE_genes = gsub("^DOWN:", "", down_DE_genes),
      all_DE_genes = gsub("(^|;)(UP:|DOWN:)", "\\1", all_DE_genes),
      up_DE_genes = ifelse(up_DE_genes == "", NA, up_DE_genes),
      down_DE_genes = ifelse(down_DE_genes == "", NA, down_DE_genes),
      all_DE_genes = ifelse(all_DE_genes == "", NA, all_DE_genes),
      gene_ratio_up = n_de_genes_up/n_pathway_genes,
      gene_ratio_down = -(n_de_genes_down/n_pathway_genes)
    )

  # Add AFC (overall + directional) if sum_abs_fc was available from enrichment
  if (has_afc) {
    join_keys <- c("super_pathway", "sub_pathway", "pathway", "group")

    # Compute directional sums separately to avoid dplyr summarise column-shadowing
    afc_total <- all_pathways_raw %>%
      dplyr::group_by(super_pathway, sub_pathway, pathway, group) %>%
      dplyr::summarise(sum_abs_fc_total = sum(sum_abs_fc, na.rm = TRUE), .groups = "drop")

    afc_up_sums <- all_pathways_raw %>%
      dplyr::filter(direction == "up") %>%
      dplyr::group_by(super_pathway, sub_pathway, pathway, group) %>%
      dplyr::summarise(sum_abs_fc_up = sum(sum_abs_fc, na.rm = TRUE), .groups = "drop")

    afc_down_sums <- all_pathways_raw %>%
      dplyr::filter(direction == "down") %>%
      dplyr::group_by(super_pathway, sub_pathway, pathway, group) %>%
      dplyr::summarise(sum_abs_fc_down = sum(sum_abs_fc, na.rm = TRUE), .groups = "drop")

    pathway_level <- pathway_level %>%
      dplyr::left_join(afc_total, by = join_keys) %>%
      dplyr::left_join(afc_up_sums, by = join_keys) %>%
      dplyr::left_join(afc_down_sums, by = join_keys) %>%
      dplyr::mutate(
        sum_abs_fc_up = ifelse(is.na(sum_abs_fc_up), 0, sum_abs_fc_up),
        sum_abs_fc_down = ifelse(is.na(sum_abs_fc_down), 0, sum_abs_fc_down),
        afc = ifelse(n_de_genes_total > 0, sum_abs_fc_total / n_de_genes_total, NA_real_),
        afc_up = ifelse(n_de_genes_up > 0, sum_abs_fc_up / n_de_genes_up, NA_real_),
        afc_down = ifelse(n_de_genes_down > 0, -(sum_abs_fc_down / n_de_genes_down), NA_real_)
      ) %>%
      dplyr::select(-sum_abs_fc_total, -sum_abs_fc_up, -sum_abs_fc_down) %>%
      dplyr::relocate(afc_up, .after = gene_ratio_up) %>%
      dplyr::relocate(afc_down, .after = gene_ratio_down)
  }

  # Clean pathway names using lookup tables (if available)
  if ("P1.Pathway" %in% colnames(full_pathway_table)) {
    pathway_lookup_sp <- full_pathway_table %>%
      dplyr::select(P1.Name, P1.Pathway) %>%
      dplyr::distinct(P1.Name, .keep_all = TRUE)

    pathway_level <- pathway_level %>%
      dplyr::left_join(pathway_lookup_sp, by = c("super_pathway" = "P1.Name")) %>%
      dplyr::mutate(
        super_pathway = dplyr::coalesce(P1.Pathway, super_pathway)
      ) %>%
      dplyr::select(-P1.Pathway)
  }

  if ("C1.Pathway" %in% colnames(full_pathway_table)) {
    pathway_lookup_sub <- full_pathway_table %>%
      dplyr::select(C1.Name, C1.Pathway) %>%
      dplyr::distinct(C1.Name, .keep_all = TRUE)

    pathway_level <- pathway_level %>%
      dplyr::left_join(pathway_lookup_sub, by = c("sub_pathway" = "C1.Name")) %>%
      dplyr::mutate(
        sub_pathway = dplyr::coalesce(C1.Pathway, sub_pathway)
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
        pathway = dplyr::coalesce(CAll.Pathway, pathway)
      ) %>%
      dplyr::select(-CAll.Pathway)
  }

  return(pathway_level)
}


#' Quality Gate (Stage 1)
#'
#' Applies fixed data quality filters and computes derived metrics.
#' This is a non-adjustable gate that removes pathways with insufficient data.
#'
#' @param pathway_level Data frame with pathway-level summaries from create_pathway_summary()
#' @return Data frame with QC-passing pathways, plus agr and pis columns
#' @export
#' @importFrom dplyr %>% filter mutate
#' @details
#' Fixed criteria (not user-adjustable):
#' \itemize{
#'   \item Pathway size >= 10 genes
#'   \item At least 2 DE genes in pathway
#' }
#'
#' Also computes:
#' \itemize{
#'   \item agr = gene_ratio_up + |gene_ratio_down| (Absolute Gene Ratio)
#'   \item pis = agr * afc (Pathway Impact Score), if afc column exists
#' }
quality_gate <- function(pathway_level) {

  n_before <- nrow(pathway_level)
  message("Applying quality gate (Stage 1):")
  message("  - Pathway size >= 10 genes")
  message("  - DE genes >= 2")

  result <- pathway_level %>%
    dplyr::filter(
      n_pathway_genes >= 10,
      n_de_genes_total >= 2
    ) %>%
    dplyr::mutate(
      agr = gene_ratio_up + abs(gene_ratio_down)
    )

  # Compute PIS if AFC is available
  if ("afc" %in% colnames(result)) {
    result <- result %>%
      dplyr::mutate(pis = agr * afc)
  }

  message("  - Before: ", n_before, " pathways")
  message("  - After:  ", nrow(result), " pathways")

  return(result)
}


#' Filter Pathways
#'
#' Convenience function for CLI/CSV export that applies quality gate + default
#' enrichment cutoff. Used by run_reactome_analysis() for the filtered CSV output.
#'
#' @param pathway_level Data frame with pathway-level summaries
#' @param max_pathway_size Maximum number of genes in pathway (default: NULL, no limit)
#' @param agr_threshold Minimum AGR (Absolute Gene Ratio) threshold (default: 0.2)
#' @param afc_threshold Minimum AFC (Average Fold Change) threshold (default: 0.5)
#' @param group_order Optional vector specifying order of groups
#' @return Filtered data frame with pathway results
#' @export
#' @importFrom dplyr %>% filter mutate
filter_pathways <- function(pathway_level,
                           max_pathway_size = NULL,
                           agr_threshold = 0.2,
                           afc_threshold = 0.5,
                           group_order = NULL) {

  message("Applying pathway filters (quality gate + enrichment cutoff):")
  message("  - Quality gate: size >= 10, DE genes >= 2")
  if (!is.null(max_pathway_size)) {
    message("  - Max pathway size: <= ", max_pathway_size, " genes")
  }
  message("  - Enrichment cutoff: AGR >= ", agr_threshold, " AND AFC >= ", afc_threshold)

  # Apply quality gate first (adds agr/pis columns)
  pathway_results_filtered <- quality_gate(pathway_level)

  # Apply max pathway size if specified
  if (!is.null(max_pathway_size)) {
    pathway_results_filtered <- pathway_results_filtered %>%
      dplyr::filter(n_pathway_genes <= max_pathway_size)
  }

  # Apply enrichment cutoff (Stage 2): AGR AND AFC thresholds
  has_afc <- "afc" %in% colnames(pathway_results_filtered)
  pathway_results_filtered <- pathway_results_filtered %>%
    dplyr::filter(
      agr >= agr_threshold,
      if (has_afc) afc >= afc_threshold else TRUE
    )

  # Set group order
  if (!is.null(group_order)) {
    available_groups <- intersect(group_order, unique(pathway_results_filtered$group))
  } else {
    available_groups <- unique(pathway_results_filtered$group)
  }
  pathway_results_filtered$group <- factor(pathway_results_filtered$group, levels = available_groups)

  message("\nPathway filtering results:")
  message("  - Pathways after filtering: ", nrow(pathway_results_filtered))
  message("  - Unique super-pathways: ", length(unique(pathway_results_filtered$super_pathway)))

  return(pathway_results_filtered)
}
