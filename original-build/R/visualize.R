#' Create SuperPathway Heatmap
#'
#' Creates a heatmap showing super-pathway enrichment across groups
#'
#' @param pathway_results_filtered Data frame with filtered pathway results
#' @param output_file Path to output PDF file
#' @param group_colors Named vector of colors for groups
#' @param heatmap_colors Vector of 3 colors for heatmap gradient (low, mid, high)
#' @param width PDF width in inches (default: 8)
#' @param height PDF height in inches (default: 10)
#' @return Invisibly returns the heatmap object
#' @export
#' @importFrom dplyr %>% group_by summarise select
#' @importFrom tidyr pivot_wider
#' @importFrom ComplexHeatmap Heatmap HeatmapAnnotation draw
#' @importFrom circlize colorRamp2
#' @importFrom grid gpar
#' @examples
#' \dontrun{
#' create_superpathway_heatmap(filtered_results, "output.pdf", group_colors)
#' }
create_superpathway_heatmap <- function(pathway_results_filtered,
                                       output_file,
                                       group_colors,
                                       heatmap_colors = c("#2E5C97", "white", "#D73027"),
                                       width = 8,
                                       height = 10) {

  message("=== Creating SuperPathway Heatmap ===")

  if (nrow(pathway_results_filtered) == 0) {
    warning("No filtered pathways to visualize")
    return(invisible(NULL))
  }

  # Aggregate by SuperPathway
  superpathway_summary <- pathway_results_filtered %>%
    dplyr::group_by(super_pathway, group) %>%
    dplyr::summarise(
      mean_gene_ratio = mean(gene_ratio, na.rm = TRUE),
      sum_gene_ratio = sum(gene_ratio, na.rm = TRUE),
      n_pathways = dplyr::n(),
      n_pathways_up = sum(n_de_genes_up > 0),
      n_pathways_down = sum(n_de_genes_down > 0),
      .groups = "drop"
    )

  # Create matrix for heatmap
  if (nrow(superpathway_summary) == 0) {
    warning("No superpathway data to visualize")
    return(invisible(NULL))
  }

  sp_matrix <- superpathway_summary %>%
    dplyr::select(super_pathway, group, mean_gene_ratio) %>%
    tidyr::pivot_wider(names_from = group, values_from = mean_gene_ratio, values_fill = 0) %>%
    tibble::column_to_rownames("super_pathway") %>%
    as.matrix()

  # Order columns
  available_groups <- intersect(names(group_colors), colnames(sp_matrix))
  if (length(available_groups) > 0) {
    sp_matrix <- sp_matrix[, available_groups, drop = FALSE]
  }

  # Only create heatmap if we have data
  if (nrow(sp_matrix) == 0 || ncol(sp_matrix) == 0) {
    warning("Insufficient data for heatmap")
    return(invisible(NULL))
  }

  # Create heatmap
  grDevices::pdf(output_file, width = max(width, ncol(sp_matrix) * 0.8),
                height = max(height, nrow(sp_matrix) * 0.3))

  # Column annotation
  col_annotation <- ComplexHeatmap::HeatmapAnnotation(
    Group = colnames(sp_matrix),
    col = list(Group = group_colors[colnames(sp_matrix)])
  )

  # Determine color scale
  max_val <- max(abs(sp_matrix), na.rm = TRUE)

  # Create heatmap
  ht <- ComplexHeatmap::Heatmap(
    sp_matrix,
    name = "Mean\nGene Ratio",
    col = circlize::colorRamp2(c(-max_val, 0, max_val), heatmap_colors),
    top_annotation = col_annotation,
    cluster_rows = TRUE,
    cluster_columns = FALSE,
    column_title = "SuperPathway Enrichment Across Groups",
    row_names_side = "left",
    row_names_gp = grid::gpar(fontsize = 10),
    column_names_gp = grid::gpar(fontsize = 10),
    column_title_gp = grid::gpar(fontsize = 12, fontface = "bold"),
    heatmap_legend_param = list(
      title_gp = grid::gpar(fontsize = 10),
      labels_gp = grid::gpar(fontsize = 8)
    )
  )

  ComplexHeatmap::draw(ht)
  grDevices::dev.off()

  message("SuperPathway heatmap saved to: ", output_file)
  return(invisible(ht))
}
