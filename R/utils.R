#' Read GMT File
#'
#' Reads a Gene Matrix Transposed (GMT) file and returns a named list of pathways.
#'
#' @param gmt_file Path to GMT file
#' @return Named list where names are pathway names and values are character vectors of genes
#' @export
#' @examples
#' \dontrun{
#' pathways <- read_gmt("path/to/pathways.gmt")
#' }
read_gmt <- function(gmt_file) {
  if (!file.exists(gmt_file)) {
    stop("GMT file not found: ", gmt_file)
  }

  lines <- readLines(gmt_file)
  pathway_list <- list()

  message("Reading GMT file: ", basename(gmt_file))

  for (line in lines) {
    parts <- strsplit(line, "\t")[[1]]
    if (length(parts) < 3) next

    pathway_name <- parts[1]
    genes <- parts[3:length(parts)]
    genes <- genes[genes != "" & !is.na(genes)]

    if (length(genes) > 0) {
      pathway_list[[pathway_name]] <- genes
    }
  }

  message("Loaded ", length(pathway_list), " pathways from GMT file")
  return(pathway_list)
}


#' Auto-detect Gene Column
#'
#' Automatically detects the gene identifier column in a data frame
#'
#' @param df Data frame containing gene expression data
#' @return Name of the detected gene column
#' @keywords internal
detect_gene_column <- function(df) {
  possible_cols <- c("gene", "mgi_symbol", "symbol", "gene_name", "Gene", "SYMBOL")
  available_cols <- intersect(possible_cols, colnames(df))

  if (length(available_cols) == 0) {
    stop("Could not detect gene column. Available columns: ",
         paste(colnames(df), collapse = ", "))
  }

  gene_col <- available_cols[1]
  message("Detected gene column: ", gene_col)
  return(gene_col)
}


#' Auto-detect Fold Change Column
#'
#' Automatically detects the log2 fold change column in a data frame
#'
#' @param df Data frame containing differential expression results
#' @return Name of the detected fold change column
#' @keywords internal
detect_fc_column <- function(df) {
  possible_cols <- c("avg_log2FC", "log2FoldChange", "logFC", "log2FC")
  available_cols <- intersect(possible_cols, colnames(df))

  if (length(available_cols) == 0) {
    stop("Could not detect fold change column. Available columns: ",
         paste(colnames(df), collapse = ", "))
  }

  fc_col <- available_cols[1]
  message("Detected fold change column: ", fc_col)
  return(fc_col)
}


#' Calculate Gene Ratio with Filtering
#'
#' Calculates the gene ratio (proportion of pathway genes that are DE) with
#' adaptive quality filtering.
#'
#' @param de_genes Data frame of differentially expressed genes
#' @param pathway_genes Character vector of genes in the pathway
#' @param gene_column Name of the gene column in de_genes
#' @return List with gene_ratio, n_de_genes, n_pathway_genes, and de_genes, or NULL if filtered out
#' @export
#' @details
#' Uses a 3-tier adaptive filtering system:
#' - >= 3 DE genes: Always included (strong evidence)
#' - 2 DE genes: Included if ratio > 8% (moderate evidence)
#' - 1 DE gene: Included if ratio > 10% (weak but specific evidence)
calculate_gene_ratio_filtered <- function(de_genes, pathway_genes, gene_column = "gene") {
  # Get DE genes in this pathway (case-insensitive matching)
  de_gene_list <- de_genes[[gene_column]]
  de_genes_in_pathway <- de_genes[toupper(de_gene_list) %in% toupper(pathway_genes), ]

  n_de_genes <- nrow(de_genes_in_pathway)
  n_pathway_genes <- length(pathway_genes)

  if (n_de_genes == 0) {
    return(NULL)
  }

  gene_ratio <- n_de_genes / n_pathway_genes

  # Apply 3-tier filtering criteria
  keep_pathway <- (n_de_genes >= 3) ||                     # Strong evidence
                  (n_de_genes == 2 && gene_ratio > 0.08) || # Moderate evidence
                  (n_de_genes == 1 && gene_ratio > 0.1)     # Weak but specific

  if (!keep_pathway) {
    return(NULL)
  }

  return(list(
    gene_ratio = gene_ratio,
    n_de_genes = n_de_genes,
    n_pathway_genes = n_pathway_genes,
    de_genes = de_genes_in_pathway
  ))
}


#' Auto-generate Color Palette
#'
#' Generates a color palette for groups if not provided
#'
#' @param groups Character vector of group names
#' @param palette Name of RColorBrewer palette (default: "Set2")
#' @return Named vector of colors
#' @keywords internal
auto_generate_colors <- function(groups, palette = "Set2") {
  n_groups <- length(groups)

  if (n_groups <= 8) {
    palette_colors <- RColorBrewer::brewer.pal(max(3, n_groups), palette)
  } else {
    palette_colors <- grDevices::colorRampPalette(
      RColorBrewer::brewer.pal(8, palette)
    )(n_groups)
  }

  colors <- stats::setNames(palette_colors[1:n_groups], groups)
  return(colors)
}
