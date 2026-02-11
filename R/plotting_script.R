# ============================================================
# SuperPathway Analysis - Custom Plotting Script
# ============================================================
# Use this script in RStudio to create customized plots from
# the filtered results output by the Shiny app
# ============================================================

# Load required packages
library(ggplot2)
library(dplyr)
library(tidyr)
library(readr)          # For read_csv
library(RColorBrewer)
library(scales)
library(pheatmap)       # For heatmaps
library(ComplexHeatmap) # For advanced heatmaps (install if needed)
library(circlize)       # For color mapping in ComplexHeatmap
library(ggrepel)        # For non-overlapping labels

# ============================================================
# 1. LOAD YOUR DATA
# ============================================================

# Set the path to your filtered results CSV
# Change this to your actual file path
data_path <- "/tmp/RtmpnbVZL1/Reactome_Analysis_mouse_20251216/Gene_Gln-30_hrt_m_vs_Ctrl-30_hrt_m_Pathway_Level_Summary_Filtered.csv"

# Load the data
df <- read.csv(data_path, stringsAsFactors = FALSE)

# Quick look at the data
head(df)
str(df)

# ============================================================
# 2. DATA PREPARATION FUNCTIONS
# ============================================================

# Prepare data for heatmaps (wide format)
prepare_heatmap_data <- function(data, value_col = "gene_ratio",
                                  filter_superpathway = NULL,
                                  top_n = NULL) {
  plot_data <- data

  # Filter by super-pathway if specified

if (!is.null(filter_superpathway)) {
    plot_data <- plot_data %>%
      filter(super_pathway %in% filter_superpathway)
  }

  # Select top N pathways by absolute gene ratio
  if (!is.null(top_n)) {
    plot_data <- plot_data %>%
      arrange(desc(abs(get(value_col)))) %>%
      head(top_n)
  }

  plot_data
}

# Create long format for UP/DOWN plotting
prepare_direction_data <- function(data) {
  data %>%
    select(super_pathway, subcategory, pathway,
           gene_ratio_up, gene_ratio_down,
           n_de_genes_up, n_de_genes_down, n_pathway_genes) %>%
    pivot_longer(
      cols = c(gene_ratio_up, gene_ratio_down),
      names_to = "direction",
      values_to = "gene_ratio"
    ) %>%
    mutate(
      direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
      n_de_genes = ifelse(direction == "UP", n_de_genes_up, n_de_genes_down)
    ) %>%
    filter(!is.na(gene_ratio) & gene_ratio != 0) %>%
    select(-n_de_genes_up, -n_de_genes_down)
}

# ============================================================
# 3. COLOR PALETTES
# ============================================================

# Super-pathway colors (customize as needed)
get_superpathway_colors <- function(superpaths) {
  n <- length(unique(superpaths))
  if (n <= 8) {
    colors <- brewer.pal(max(3, n), "Set2")[1:n]
  } else if (n <= 12) {
    colors <- brewer.pal(n, "Set3")
  } else {
    colors <- colorRampPalette(brewer.pal(12, "Set3"))(n)
  }
  names(colors) <- unique(superpaths)
  colors
}

# Diverging color palette for gene ratios
ratio_colors <- colorRampPalette(c("#2166AC", "#67A9CF", "#D1E5F0",
                                    "white",
                                    "#FDDBC7", "#EF8A62", "#B2182B"))

# ============================================================
# 4. HEATMAP PLOTS
# ============================================================

# --- 4A. Basic pheatmap ---
plot_pheatmap <- function(data, value_col = "gene_ratio",
                          cluster_rows = TRUE, cluster_cols = FALSE,
                          show_rownames = TRUE, fontsize_row = 8,
                          title = "Pathway Gene Ratios") {

  # Create matrix
  mat <- data %>%
    select(pathway, super_pathway, all_of(value_col)) %>%
    arrange(super_pathway, desc(abs(get(value_col))))

  # Row annotations
  row_annot <- data.frame(
    SuperPathway = mat$super_pathway,
    row.names = mat$pathway
  )

  # Create numeric matrix
  mat_numeric <- matrix(mat[[value_col]], ncol = 1)
  rownames(mat_numeric) <- mat$pathway
  colnames(mat_numeric) <- "Gene Ratio"

  # Annotation colors
  sp_colors <- get_superpathway_colors(unique(mat$super_pathway))
  annot_colors <- list(SuperPathway = sp_colors)

  # Plot
  pheatmap(
    mat_numeric,
    annotation_row = row_annot,
    annotation_colors = annot_colors,
    cluster_rows = cluster_rows,
    cluster_cols = cluster_cols,
    show_rownames = show_rownames,
    fontsize_row = fontsize_row,
    color = ratio_colors(100),
    breaks = seq(-1, 1, length.out = 101),
    main = title,
    border_color = NA
  )
}

# --- 4B. ComplexHeatmap (more customization) ---
plot_complex_heatmap <- function(data,
                                  show_up_down = TRUE,
                                  row_fontsize = 8,
                                  title = "Pathway Analysis") {

  if (show_up_down) {
    # Create matrix with UP and DOWN columns
    mat <- data %>%
      select(pathway, super_pathway, gene_ratio_up, gene_ratio_down) %>%
      arrange(super_pathway)

    mat_numeric <- as.matrix(mat[, c("gene_ratio_up", "gene_ratio_down")])
    mat_numeric[is.na(mat_numeric)] <- 0
    rownames(mat_numeric) <- mat$pathway
    colnames(mat_numeric) <- c("Upregulated", "Downregulated")

  } else {
    mat <- data %>%
      select(pathway, super_pathway, gene_ratio) %>%
      arrange(super_pathway)

    mat_numeric <- matrix(mat$gene_ratio, ncol = 1)
    rownames(mat_numeric) <- mat$pathway
    colnames(mat_numeric) <- "Gene Ratio"
  }

  # Row annotation
  sp_colors <- get_superpathway_colors(unique(mat$super_pathway))
  row_ha <- rowAnnotation(
    SuperPathway = mat$super_pathway,
    col = list(SuperPathway = sp_colors),
    show_legend = TRUE
  )

  # Color function
  col_fun <- colorRamp2(c(-1, 0, 1), c("#2166AC", "white", "#B2182B"))

  # Create heatmap
  Heatmap(
    mat_numeric,
    name = "Gene Ratio",
    col = col_fun,
    right_annotation = row_ha,
    cluster_rows = FALSE,
    cluster_columns = FALSE,
    row_names_gp = gpar(fontsize = row_fontsize),
    column_names_gp = gpar(fontsize = 10),
    column_title = title,
    heatmap_legend_param = list(
      title = "Gene Ratio",
      at = c(-1, -0.5, 0, 0.5, 1)
    )
  )
}

# --- 4C. Grouped heatmap by super-pathway ---
plot_grouped_heatmap <- function(data, superpathway,
                                  max_pathways = 30,
                                  row_fontsize = 9) {

  plot_data <- data %>%
    filter(super_pathway == superpathway) %>%
    arrange(desc(abs(gene_ratio))) %>%
    head(max_pathways)

  if (nrow(plot_data) == 0) {
    message("No data for super-pathway: ", superpathway)
    return(NULL)
  }

  mat <- as.matrix(plot_data[, c("gene_ratio_up", "gene_ratio_down")])
  mat[is.na(mat)] <- 0
  rownames(mat) <- plot_data$pathway
  colnames(mat) <- c("UP", "DOWN")

  # Subcategory annotation
  subcat_colors <- get_superpathway_colors(unique(plot_data$subcategory))
  row_ha <- rowAnnotation(
    Subcategory = plot_data$subcategory,
    col = list(Subcategory = subcat_colors)
  )

  col_fun <- colorRamp2(c(-1, 0, 1), c("#2166AC", "white", "#B2182B"))

  Heatmap(
    mat,
    name = "Gene Ratio",
    col = col_fun,
    right_annotation = row_ha,
    cluster_rows = FALSE,
    cluster_columns = FALSE,
    row_names_gp = gpar(fontsize = row_fontsize),
    column_title = paste0(superpathway, " - Top ", nrow(plot_data), " Pathways")
  )
}

# ============================================================
# 5. LOLLIPOP PLOTS
# ============================================================

# --- 5A. Basic lollipop by gene ratio ---
plot_lollipop <- function(data, top_n = 30,
                          color_by = "super_pathway",
                          title = "Top Pathways by Gene Ratio") {

  plot_data <- data %>%
    arrange(desc(abs(gene_ratio))) %>%
    head(top_n) %>%
    mutate(pathway = factor(pathway, levels = pathway[order(gene_ratio)]))

  colors <- get_superpathway_colors(unique(plot_data[[color_by]]))

  ggplot(plot_data, aes(x = gene_ratio, y = pathway)) +
    geom_segment(aes(x = 0, xend = gene_ratio, y = pathway, yend = pathway,
                     color = .data[[color_by]]), linewidth = 1) +
    geom_point(aes(color = .data[[color_by]], size = n_de_genes_total)) +
    geom_vline(xintercept = 0, linetype = "dashed", color = "grey50") +
    scale_color_manual(values = colors) +
    scale_size_continuous(range = c(3, 10), name = "# DE Genes") +
    labs(title = title, x = "Gene Ratio", y = NULL, color = color_by) +
    theme_minimal() +
    theme(
      axis.text.y = element_text(size = 9),
      legend.position = "right",
      panel.grid.major.y = element_line(color = "grey90", linetype = "dotted")
    )
}

# --- 5B. Diverging lollipop (UP vs DOWN) ---
plot_diverging_lollipop <- function(data, filter_superpathway = NULL,
                                     top_n = 25,
                                     title = "Pathway Regulation") {

  plot_data <- prepare_direction_data(data)

  if (!is.null(filter_superpathway)) {
    plot_data <- plot_data %>% filter(super_pathway %in% filter_superpathway)
  }

  # Aggregate by subcategory
  subcat_summary <- plot_data %>%
    group_by(subcategory, direction) %>%
    summarise(
      n_pathways = n(),
      mean_ratio = mean(abs(gene_ratio), na.rm = TRUE),
      super_pathway = first(super_pathway),
      .groups = "drop"
    ) %>%
    mutate(x_value = ifelse(direction == "UP", n_pathways, -n_pathways))

  # Order by total pathways
  subcat_order <- subcat_summary %>%
    group_by(subcategory) %>%
    summarise(total = sum(abs(x_value))) %>%
    arrange(desc(total)) %>%
    head(top_n) %>%
    pull(subcategory)

  subcat_summary <- subcat_summary %>%
    filter(subcategory %in% subcat_order) %>%
    mutate(subcategory = factor(subcategory, levels = rev(subcat_order)))

  colors <- get_superpathway_colors(unique(subcat_summary$super_pathway))

  ggplot(subcat_summary, aes(x = x_value, y = subcategory)) +
    geom_vline(xintercept = 0, color = "grey30", linewidth = 0.8) +
    geom_segment(aes(x = 0, xend = x_value, y = subcategory, yend = subcategory,
                     color = super_pathway), linewidth = 1, alpha = 0.7) +
    geom_point(aes(color = super_pathway, size = mean_ratio), alpha = 0.9) +
    scale_color_manual(values = colors, name = "Super-pathway") +
    scale_size_continuous(range = c(3, 12), name = "Mean Gene Ratio") +
    labs(
      title = title,
      x = "\u2190 DOWN (#pathways)
             |     UP (#pathways) \u2192",
      y = "Sub-pathway"
    ) +
    theme_minimal() +
    theme(
      axis.text.y = element_text(size = 9),
      panel.grid.major.y = element_line(color = "grey90", linetype = "dotted")
    )
}

# ============================================================
# 6. DOT/BUBBLE PLOTS
# ============================================================

# --- 6A. Dot plot colored by gene ratio, sized by # genes ---
plot_dotplot <- function(data, x_var = "subcategory",
                         top_n = 50,
                         title = "Pathway Enrichment") {

  plot_data <- data %>%
    arrange(desc(abs(gene_ratio))) %>%
    head(top_n)

  ggplot(plot_data, aes(x = gene_ratio, y = reorder(pathway, gene_ratio))) +
    geom_point(aes(size = n_de_genes_total, color = gene_ratio)) +
    scale_color_gradient2(low = "#2166AC", mid = "white", high = "#B2182B",
                          midpoint = 0, name = "Gene Ratio") +
    scale_size_continuous(range = c(2, 10), name = "# DE Genes") +
    facet_grid(super_pathway ~ ., scales = "free_y", space = "free_y") +
    labs(title = title, x = "Gene Ratio", y = NULL) +
    theme_minimal() +
    theme(
      strip.text.y = element_text(angle = 0, hjust = 0, size = 9),
      axis.text.y = element_text(size = 8),
      panel.spacing = unit(0.5, "lines")
    )
}

# --- 6B. Faceted bubble plot by direction ---
plot_bubble_faceted <- function(data, filter_superpathway = NULL,
                                 min_ratio = 0.2, max_pathways = 20) {

  plot_data <- prepare_direction_data(data)

  if (!is.null(filter_superpathway)) {
    plot_data <- plot_data %>% filter(super_pathway %in% filter_superpathway)
  }

  plot_data <- plot_data %>%
    filter(abs(gene_ratio) >= min_ratio) %>%
    group_by(direction) %>%
    arrange(desc(abs(gene_ratio))) %>%
    slice_head(n = max_pathways) %>%
    ungroup()

  colors <- get_superpathway_colors(unique(plot_data$super_pathway))

  ggplot(plot_data, aes(x = abs(gene_ratio), y = reorder(pathway, abs(gene_ratio)))) +
    geom_point(aes(color = super_pathway, size = n_de_genes)) +
    scale_color_manual(values = colors, name = "Super-pathway") +
    scale_size_continuous(range = c(3, 10), name = "# DE Genes") +
    facet_wrap(~ direction, scales = "free_y") +
    labs(x = "Gene Ratio (absolute)", y = NULL) +
    theme_minimal() +
    theme(axis.text.y = element_text(size = 8))
}

# ============================================================
# 7. BAR PLOTS
# ============================================================

# --- 7A. Stacked bar by super-pathway ---
plot_stacked_bar <- function(data) {

  summary_data <- data %>%
    mutate(regulation = case_when(
      gene_ratio > 0 ~ "Upregulated",
      gene_ratio < 0 ~ "Downregulated",
      TRUE ~ "Mixed"
    )) %>%
    count(super_pathway, regulation) %>%
    mutate(super_pathway = reorder(super_pathway, n, sum))

  ggplot(summary_data, aes(x = super_pathway, y = n, fill = regulation)) +
    geom_bar(stat = "identity", position = "stack") +
    scale_fill_manual(values = c("Upregulated" = "#B2182B",
                                  "Downregulated" = "#2166AC",
                                  "Mixed" = "#999999")) +
    coord_flip() +
    labs(x = NULL, y = "Number of Pathways", fill = "Regulation") +
    theme_minimal() +
    theme(legend.position = "bottom")
}

# --- 7B. Grouped bar showing UP/DOWN counts ---
plot_grouped_bar <- function(data) {

  summary_data <- data %>%
    group_by(super_pathway) %>%
    summarise(
      n_up = sum(!is.na(gene_ratio_up) & gene_ratio_up >= 0.2),
      n_down = sum(!is.na(gene_ratio_down) & abs(gene_ratio_down) >= 0.2),
      .groups = "drop"
    ) %>%
    pivot_longer(cols = c(n_up, n_down), names_to = "direction", values_to = "count") %>%
    mutate(
      direction = ifelse(direction == "n_up", "Upregulated", "Downregulated"),
      super_pathway = reorder(super_pathway, count, sum)
    )

  ggplot(summary_data, aes(x = super_pathway, y = count, fill = direction)) +
    geom_bar(stat = "identity", position = "dodge") +
    scale_fill_manual(values = c("Upregulated" = "#B2182B",
                                  "Downregulated" = "#2166AC")) +
    coord_flip() +
    labs(x = NULL, y = "Number of Significant Pathways", fill = "Direction") +
    theme_minimal() +
    theme(legend.position = "bottom")
}

# ============================================================
# 8. STRIP/FACETED PLOTS
# ============================================================

# --- 8A. Faceted strip plot ---
plot_faceted_strip <- function(data, filter_superpathway = NULL,
                                min_pathways = 1, max_pathways = 15,
                                title = "Pathway Analysis by Super-pathway") {

  plot_data <- prepare_direction_data(data)

  if (!is.null(filter_superpathway)) {
    plot_data <- plot_data %>% filter(super_pathway %in% filter_superpathway)
  }

  # Filter by pathway count per super-pathway
  sp_counts <- plot_data %>%
    group_by(super_pathway) %>%
    summarise(n = n_distinct(pathway))

  valid_sp <- sp_counts %>%
    filter(n >= min_pathways, n <= max_pathways) %>%
    pull(super_pathway)

  plot_data <- plot_data %>% filter(super_pathway %in% valid_sp)

  if (nrow(plot_data) == 0) {
    message("No data matching filters")
    return(NULL)
  }

  colors <- get_superpathway_colors(unique(plot_data$super_pathway))

  ggplot(plot_data, aes(x = abs(gene_ratio), y = reorder(pathway, abs(gene_ratio)))) +
    geom_segment(aes(x = 0, xend = abs(gene_ratio),
                     y = reorder(pathway, abs(gene_ratio)),
                     yend = reorder(pathway, abs(gene_ratio)),
                     color = super_pathway), linewidth = 0.8) +
    geom_point(aes(color = super_pathway, shape = direction, size = n_de_genes)) +
    scale_color_manual(values = colors, guide = "none") +
    scale_shape_manual(values = c("UP" = 17, "DOWN" = 25), name = "Direction") +
    scale_size_continuous(range = c(2, 6), name = "# DE Genes") +
    facet_wrap(~ super_pathway, scales = "free_y", ncol = 3) +
    labs(title = title, x = "Gene Ratio (absolute)", y = NULL) +
    theme_minimal() +
    theme(
      axis.text.y = element_text(size = 7),
      strip.text = element_text(size = 9, face = "bold"),
      panel.spacing = unit(1, "lines")
    )
}

# ============================================================
# 9. EXAMPLE USAGE
# ============================================================

# --- Run these examples to test your plots ---

# View available super-pathways
cat("Available super-pathways:\n")
print(unique(df$super_pathway))

# Basic pheatmap
# plot_pheatmap(df, top_n = 50, title = "Top 50 Pathways")

# ComplexHeatmap with UP/DOWN
# plot_complex_heatmap(df, show_up_down = TRUE, row_fontsize = 6)

# Heatmap for specific super-pathway
# plot_grouped_heatmap(df, "Metabolism", max_pathways = 25)

# Lollipop plot
# plot_lollipop(df, top_n = 30)

# Diverging lollipop
# plot_diverging_lollipop(df, top_n = 20)

# Dot plot
# plot_dotplot(df, top_n = 40)

# Bubble plot faceted by direction
# plot_bubble_faceted(df, max_pathways = 15)

# Stacked bar
# plot_stacked_bar(df)

# Grouped bar
# plot_grouped_bar(df)

# Faceted strip plot
# plot_faceted_strip(df, min_pathways = 3, max_pathways = 20)

# ============================================================
# 10. SAVE PLOTS
# ============================================================

# Example: Save a plot
# ggsave("my_plot.pdf", plot = last_plot(), width = 10, height = 8)
# ggsave("my_plot.png", plot = last_plot(), width = 10, height = 8, dpi = 300)

# For ComplexHeatmap, use:
# pdf("heatmap.pdf", width = 10, height = 12)
# draw(plot_complex_heatmap(df))
# dev.off()

# ============================================================
# 11. GENE-LEVEL HEATMAP BY SUBCATEGORY
# ============================================================

#' Create Gene-Level Heatmap Grouped by Subcategory
#'
#' Creates a heatmap of gene expression (VST counts) grouped by pathway subcategory,
#' similar to the pathway-level subcategory heatmap but showing individual genes.
#'
#' @param vst_counts Data frame with gene expression (VST counts). First column should be gene names.
#' @param col_metadata Sample metadata with 'sample' and 'condition' columns.
#' @param pathway_data Filtered pathway results with gene mappings.
#' @param superpathway Character. Super-pathway to filter (e.g., "Metabolism").
#' @param conditions Character vector of length 2: c("control", "treatment").
#' @param row_fontsize Numeric. Font size for gene names.
#' @param scale_data Logical. Whether to z-score scale the expression data.
#' @param cluster_genes Logical. Whether to cluster genes within subcategories.
#'
#' @return A ComplexHeatmap object
plot_gene_heatmap_by_subcategory <- function(vst_counts,
                                              col_metadata,
                                              pathway_data,
                                              superpathway = "Metabolism",
                                              conditions = c("Ctrl-30_hrt_m", "Gln-30_hrt_m"),
                                              row_fontsize = 7,
                                              scale_data = TRUE,
                                              cluster_genes = FALSE) {

  library(ComplexHeatmap)
  library(circlize)
  library(dplyr)
  library(tidyr)

  # Filter pathway data for the specified super-pathway
  sp_data <- pathway_data %>%
    filter(super_pathway == superpathway)

  if (nrow(sp_data) == 0) {
    stop(paste("No data found for super-pathway:", superpathway))
  }

  # Extract genes from overlapping_genes_all column
  # Format is "UP:Gene1,Gene2;DOWN:Gene3,Gene4"
  extract_genes <- function(gene_string) {
    if (is.na(gene_string) || gene_string == "") return(character(0))
    # Remove UP: and DOWN: prefixes
    cleaned <- gsub("UP:|DOWN:", "", gene_string)
    # Split by semicolon and comma
    genes <- unlist(strsplit(cleaned, "[;,]"))
    # Clean up whitespace
    genes <- trimws(genes)
    genes <- genes[genes != "" & !is.na(genes)]
    return(unique(genes))
  }

  # Create gene-to-subcategory mapping
  gene_subcategory_map <- sp_data %>%
    rowwise() %>%
    mutate(genes = list(extract_genes(overlapping_genes_all))) %>%
    ungroup() %>%
    select(subcategory, pathway, genes, gene_ratio) %>%
    unnest(genes) %>%
    rename(gene = genes) %>%
    # If a gene appears in multiple pathways within same subcategory, keep first
    group_by(subcategory, gene) %>%
    slice(1) %>%
    ungroup()

  # Get unique genes
  unique_genes <- unique(gene_subcategory_map$gene)
  cat("Found", length(unique_genes), "unique genes in", superpathway, "\n")

  # Filter samples by condition
  samples_to_use <- col_metadata %>%
    filter(condition %in% conditions) %>%
    pull(sample)

  cat("Using", length(samples_to_use), "samples from conditions:", paste(conditions, collapse = ", "), "\n")

  # Prepare VST counts matrix
  # Assume first column is gene name
  gene_col <- colnames(vst_counts)[1]

  # Filter for genes in our pathways and available samples
  vst_filtered <- vst_counts %>%
    filter(.data[[gene_col]] %in% unique_genes) %>%
    select(all_of(c(gene_col, intersect(samples_to_use, colnames(vst_counts)))))

  available_samples <- intersect(samples_to_use, colnames(vst_counts))
  if (length(available_samples) == 0) {
    stop("No matching samples found in VST counts. Check sample names match between metadata and VST counts.")
  }

  cat("Found", nrow(vst_filtered), "genes in VST counts\n")

  # Create expression matrix
  mat <- as.matrix(vst_filtered[, available_samples])
  rownames(mat) <- vst_filtered[[gene_col]]

  # Scale data if requested (z-score by row)
  if (scale_data) {
    mat <- t(scale(t(mat)))
    mat[is.na(mat)] <- 0  # Handle genes with zero variance
  }

  # Create gene annotation data frame
  gene_annot <- gene_subcategory_map %>%
    filter(gene %in% rownames(mat)) %>%
    group_by(gene) %>%
    slice(1) %>%  # Keep first subcategory if gene in multiple
    ungroup() %>%
    arrange(subcategory, gene)

  # Reorder matrix by subcategory
  mat <- mat[gene_annot$gene, , drop = FALSE]

  # Create sample annotation
  sample_annot <- col_metadata %>%
    filter(sample %in% available_samples) %>%
    arrange(match(sample, colnames(mat)))

  # Define colors
  subcategory_colors <- get_superpathway_colors(unique(gene_annot$subcategory))

  condition_colors <- c("#4393C3", "#D6604D")  # Blue for control, Red for treatment
  names(condition_colors) <- conditions

  # Row annotation (subcategory)
  row_ha <- rowAnnotation(
    Subcategory = gene_annot$subcategory,
    col = list(Subcategory = subcategory_colors),
    show_legend = TRUE,
    annotation_legend_param = list(
      Subcategory = list(title = "Subcategory", ncol = 1)
    )
  )

  # Column annotation (condition)
  col_ha <- HeatmapAnnotation(
    Condition = sample_annot$condition,
    col = list(Condition = condition_colors),
    show_legend = TRUE
  )

  # Color scale for expression
  if (scale_data) {
    col_fun <- colorRamp2(c(-2, 0, 2), c("#2166AC", "white", "#B2182B"))
    legend_title <- "Z-score"
  } else {
    col_fun <- colorRamp2(
      c(min(mat), median(mat), max(mat)),
      c("#2166AC", "white", "#B2182B")
    )
    legend_title <- "VST counts"
  }

  # Count subcategories and pathways
  n_pathways <- nrow(sp_data)
  n_subcats <- length(unique(sp_data$subcategory))

  # Create split factor for row grouping
  row_split <- factor(gene_annot$subcategory, levels = unique(gene_annot$subcategory))

  # Create heatmap
  ht <- Heatmap(
    mat,
    name = legend_title,
    col = col_fun,

    # Row settings
    row_names_gp = gpar(fontsize = row_fontsize),
    row_split = row_split,
    row_gap = unit(2, "mm"),
    cluster_rows = cluster_genes,
    cluster_row_slices = FALSE,
    row_title_gp = gpar(fontsize = 9, fontface = "bold"),
    row_title_rot = 0,

    # Column settings
    cluster_columns = FALSE,
    column_split = factor(sample_annot$condition, levels = conditions),
    column_gap = unit(2, "mm"),
    column_names_gp = gpar(fontsize = 8),
    column_title_gp = gpar(fontsize = 10, fontface = "bold"),

    # Annotations
    left_annotation = row_ha,
    top_annotation = col_ha,

    # Title
    column_title = paste0(superpathway, "\n", nrow(mat), " genes | ", n_subcats, " subcategories"),

    # Legend
    heatmap_legend_param = list(
      title = legend_title,
      at = if(scale_data) c(-2, -1, 0, 1, 2) else NULL
    ),

    # Appearance
    border = TRUE,
    use_raster = TRUE,
    raster_quality = 2
  )

  return(ht)
}

# ============================================================
# 12. EXAMPLE: GENE HEATMAP FOR METABOLISM
# ============================================================

# Example usage for Metabolism super-pathway with VST counts:
#
# # Set paths
# base_dir <- "/Users/anita/Library/CloudStorage/OneDrive-UniversityofVirginia/Glutamine Manuscript/Cell/new figure 5/"
#
# # Load VST counts
# vst_counts <- read_csv(paste0(base_dir, "20250724_AS-E128.VSTcounts-30weeks.hrts.males2.csv"),
#                        show_col_types = FALSE) %>%
#   rename(gene = `...1`)
#
# # Load sample metadata
# col_metadata <- read_csv(paste0(base_dir, "AS-E128.sampleinfo.csv"), show_col_types = FALSE)
#
# # Load filtered pathway results
# pathway_data <- read.csv("path/to/Gene_Gln-30_hrt_m_vs_Ctrl-30_hrt_m_Pathway_Level_Summary_Filtered.csv")
#
# # Create gene heatmap
# ht <- plot_gene_heatmap_by_subcategory(
#   vst_counts = vst_counts,
#   col_metadata = col_metadata,
#   pathway_data = pathway_data,
#   superpathway = "Metabolism",
#   conditions = c("Ctrl-30_hrt_m", "Gln-30_hrt_m"),
#   row_fontsize = 6,
#   scale_data = TRUE
# )
#
# # Save to PDF
# pdf("Metabolism_gene_heatmap.pdf", width = 10, height = 14)
# draw(ht)
# dev.off()

cat("\n=== Plotting script loaded ===\n")
cat("Update 'data_path' to your filtered results CSV\n")
cat("Then run the example functions to create plots\n")
cat("\nNew function available: plot_gene_heatmap_by_subcategory()\n")
cat("See Section 12 for usage example with VST counts\n")
