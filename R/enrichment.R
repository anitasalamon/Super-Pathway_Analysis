#' Calculate Pathway Enrichment
#'
#' Calculates pathway enrichment for each group with directional analysis (up/down regulation)
#'
#' @param de_results_all Named list of DE result data frames
#' @param pathway_mapping Data frame with pathway hierarchy mapping
#' @param pathway_gene_list Named list of pathway gene sets from GMT file
#' @return Data frame with pathway-direction combinations
#' @export
#' @importFrom dplyr %>% filter bind_rows
#' @examples
#' \dontrun{
#' enrichment <- calculate_pathway_enrichment(de_results, pathway_mapping, pathway_genes)
#' }
calculate_pathway_enrichment <- function(de_results_all,
                                        pathway_mapping,
                                        pathway_gene_list) {

  message("=== Calculating Gene Ratios for Pathways ===")

  all_pathway_results <- list()

  for (group in names(de_results_all)) {
    message("Processing pathways for ", group, "...")

    de_data <- de_results_all[[group]]
    group_results <- list()

    for (i in 1:nrow(pathway_mapping)) {
      pathway_name <- pathway_mapping$pathway[i]

      if (!pathway_name %in% names(pathway_gene_list)) next

      pathway_genes <- pathway_gene_list[[pathway_name]]

      # Calculate ratios for upregulated genes
      up_genes <- de_data %>% dplyr::filter(log2FC > 0)
      up_result <- calculate_gene_ratio_filtered(up_genes, pathway_genes, gene_column = "gene")

      # Calculate ratios for downregulated genes
      down_genes <- de_data %>% dplyr::filter(log2FC < 0)
      down_result <- calculate_gene_ratio_filtered(down_genes, pathway_genes, gene_column = "gene")

      # Process UP direction
      if (!is.null(up_result)) {
        up_genes_str <- paste("UP:", paste(up_result$de_genes$gene, collapse = ","), sep = "")
        up_sum_abs_fc <- sum(abs(up_result$de_genes$log2FC), na.rm = TRUE)

        group_results[[paste(group, pathway_name, "UP", sep = "_")]] <- data.frame(
          group = group,
          pathway = pathway_name,
          super_pathway = pathway_mapping$super_pathway[i],
          subcategory = pathway_mapping$subcategory[i],
          direction = "up",
          gene_ratio = up_result$gene_ratio,
          gene_ratio_signed = up_result$gene_ratio,  # Positive for up
          n_de_genes = up_result$n_de_genes,
          n_pathway_genes = up_result$n_pathway_genes,
          sum_abs_fc = up_sum_abs_fc,
          overlapping_genes = up_genes_str,
          stringsAsFactors = FALSE
        )
      }

      # Process DOWN direction
      if (!is.null(down_result)) {
        down_genes_str <- paste("DOWN:", paste(down_result$de_genes$gene, collapse = ","), sep = "")
        down_sum_abs_fc <- sum(abs(down_result$de_genes$log2FC), na.rm = TRUE)

        group_results[[paste(group, pathway_name, "DOWN", sep = "_")]] <- data.frame(
          group = group,
          pathway = pathway_name,
          super_pathway = pathway_mapping$super_pathway[i],
          subcategory = pathway_mapping$subcategory[i],
          direction = "down",
          gene_ratio = down_result$gene_ratio,
          gene_ratio_signed = -down_result$gene_ratio,  # Negative for down
          n_de_genes = down_result$n_de_genes,
          n_pathway_genes = down_result$n_pathway_genes,
          sum_abs_fc = down_sum_abs_fc,
          overlapping_genes = down_genes_str,
          stringsAsFactors = FALSE
        )
      }
    }

    all_pathway_results[[group]] <- dplyr::bind_rows(group_results)
    message("  - Found ", length(group_results), " pathway-direction combinations")
  }

  # Combine all results
  all_pathways_raw <- dplyr::bind_rows(all_pathway_results)
  message("Total pathway-direction combinations: ", nrow(all_pathways_raw))

  return(all_pathways_raw)
}
