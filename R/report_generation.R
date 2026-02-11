# report_generation.R
# Functions for generating comprehensive SuperPathway analysis reports
# Includes heatmaps, lollipop plots, and summary visualizations

#' Generate Complete Analysis Report
#'
#' Creates a comprehensive report with multiple visualizations for SuperPathway analysis.
#'
#' @param results_dir Directory containing analysis results (with *_Pathway_Level_Summary_Filtered.csv files)
#' @param output_dir Directory to save report outputs
#' @param group_colors Named vector of colors for groups (optional, auto-generated if NULL
#' @param report_title Title for the report
#'
#' @return List of generated file paths
#' @export
generate_analysis_report <- function(results_dir,
                                      output_dir = NULL,
                                      group_colors = NULL,
                                      report_title = "SuperPathway Analysis Report") {

  message("\n", strrep("=", 70))
  message("Generating SuperPathway Analysis Report")
  message(strrep("=", 70))

  # Set output directory

  if (is.null(output_dir)) {
    output_dir <- file.path(results_dir, "Report")
  }
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

  # Load all filtered results
  filtered_files <- list.files(results_dir, pattern = "_Pathway_Level_Summary_Filtered\\.csv$", full.names = TRUE)

  if (length(filtered_files) == 0) {
    stop("No filtered pathway results found in: ", results_dir)
  }

  message("\nLoading results from ", length(filtered_files), " groups...")

  all_results <- lapply(filtered_files, function(f) {
    df <- read.csv(f, stringsAsFactors = FALSE)
    # Extract group name from filename
    group_name <- gsub("_Pathway_Level_Summary_Filtered\\.csv$", "", basename(f))
    df$group <- group_name
    df
  })

  combined_results <- do.call(rbind, all_results)
  groups <- unique(combined_results$group)

  message("  Groups found: ", paste(groups, collapse = ", "))
  message("  Total significant pathways: ", nrow(combined_results))

  # Generate colors if not provided
  if (is.null(group_colors)) {
    group_colors <- auto_generate_colors(groups)
  }

  # List to store output file paths
  output_files <- list()

  # ============================================================
  # 1. Super-pathway Heatmap (Net Gene Ratio)
  # ============================================================
  message("\n--- Creating Super-pathway Heatmap ---")

  heatmap_file <- file.path(output_dir, "01_SuperPathway_Heatmap.pdf")
  create_superpathway_heatmap_report(
    combined_results,
    output_file = heatmap_file,
    group_colors = group_colors,
    title = "Super-pathway Net Gene Ratio"
  )
  output_files$heatmap <- heatmap_file

  # ============================================================
  # 2. Pathway-level Heatmap (Grouped by Super-pathway)
  # ============================================================
  message("\n--- Creating Pathway-level Heatmap ---")

  pathway_heatmap_file <- file.path(output_dir, "02_Pathway_Heatmap_by_SuperPathway.pdf")
  create_pathway_heatmap_grouped(
    combined_results,
    output_file = pathway_heatmap_file,
    group_colors = group_colors,
    title = "Pathway Gene Ratios by Super-pathway"
  )
  output_files$pathway_heatmap <- pathway_heatmap_file

  # ============================================================
  # 3. Lollipop Plots (UP and DOWN separately)
  # ============================================================
  message("\n--- Creating Lollipop Plots ---")

  for (grp in groups) {
    grp_data <- combined_results[combined_results$group == grp, ]

    lollipop_file <- file.path(output_dir, paste0("03_Lollipop_", grp, ".pdf"))
    create_lollipop_plot(
      grp_data,
      output_file = lollipop_file,
      group_name = grp,
      group_color = group_colors[grp]
    )
    output_files[[paste0("lollipop_", grp)]] <- lollipop_file
  }

  # ============================================================
  # 4. Combined Lollipop Plot (All groups)
  # ============================================================
  message("\n--- Creating Combined Lollipop Plot ---")

  combined_lollipop_file <- file.path(output_dir, "04_Lollipop_All_Groups.pdf")
  create_combined_lollipop_plot(
    combined_results,
    output_file = combined_lollipop_file,
    group_colors = group_colors
  )
  output_files$combined_lollipop <- combined_lollipop_file

  # ============================================================
  # 5. Summary Bar Plot
  # ============================================================
  message("\n--- Creating Summary Statistics Plot ---")

  summary_file <- file.path(output_dir, "05_Summary_Statistics.pdf")
  create_summary_barplot(
    combined_results,
    output_file = summary_file,
    group_colors = group_colors
  )
  output_files$summary <- summary_file

  # ============================================================
  # 6. Super-pathway Distribution Plot
  # ============================================================
  message("\n--- Creating Super-pathway Distribution Plot ---")

  distribution_file <- file.path(output_dir, "06_SuperPathway_Distribution.pdf")
  create_superpathway_distribution(
    combined_results,
    output_file = distribution_file,
    group_colors = group_colors
  )
  output_files$distribution <- distribution_file

  # ============================================================
  # Save combined results
  # ============================================================
  combined_file <- file.path(output_dir, "Combined_Filtered_Results.csv")
  write.csv(combined_results, combined_file, row.names = FALSE)
  output_files$combined_csv <- combined_file

  message("\n", strrep("=", 70))
  message("Report generation complete!")
  message("Output directory: ", output_dir)
  message(strrep("=", 70))

  return(invisible(output_files))
}


#' Create Super-pathway Heatmap for Report
#'
#' @keywords internal
create_superpathway_heatmap_report <- function(combined_results,
                                                output_file,
                                                group_colors,
                                                title = "Super-pathway Net Gene Ratio") {

  suppressPackageStartupMessages({
    require(ggplot2)
    require(dplyr)
    require(tidyr)
  })

  # Aggregate by super-pathway and group
  sp_summary <- combined_results %>%
    dplyr::group_by(super_pathway, group) %>%
    dplyr::summarise(
      mean_gene_ratio = mean(gene_ratio, na.rm = TRUE),
      n_pathways = dplyr::n(),
      .groups = "drop"
    )

  # Create matrix format for heatmap
  sp_wide <- sp_summary %>%
    tidyr::pivot_wider(
      id_cols = super_pathway,
      names_from = group,
      values_from = mean_gene_ratio,
      values_fill = NA
    )

  # Convert back to long format for ggplot
  sp_long <- sp_summary

  # Order super-pathways by total absolute gene ratio
  sp_order <- sp_summary %>%
    dplyr::group_by(super_pathway) %>%
    dplyr::summarise(total_abs = sum(abs(mean_gene_ratio), na.rm = TRUE)) %>%
    dplyr::arrange(dplyr::desc(total_abs)) %>%
    dplyr::pull(super_pathway)

  sp_long$super_pathway <- factor(sp_long$super_pathway, levels = rev(sp_order))

  # Determine color scale limits
  max_val <- max(abs(sp_long$mean_gene_ratio), na.rm = TRUE)

  # Create heatmap
  p <- ggplot(sp_long, aes(x = group, y = super_pathway, fill = mean_gene_ratio)) +
    geom_tile(color = "white", linewidth = 0.5) +
    geom_text(aes(label = sprintf("%.2f", mean_gene_ratio)),
              size = 3, color = "black") +
    scale_fill_gradient2(
      low = "#2166AC", mid = "white", high = "#B2182B",
      midpoint = 0, limits = c(-max_val, max_val),
      name = "Net Gene\nRatio"
    ) +
    labs(
      title = title,
      subtitle = "Mean gene ratio across pathways within each super-pathway",
      x = "Group",
      y = "Super-pathway"
    ) +
    theme_minimal(base_size = 11) +
    theme(
      axis.text.x = element_text(angle = 45, hjust = 1, face = "bold"),
      axis.text.y = element_text(size = 9),
      panel.grid = element_blank(),
      plot.title = element_text(face = "bold", size = 14),
      legend.position = "right"
    )

  # Calculate dimensions
  n_sp <- length(unique(sp_long$super_pathway))
  n_groups <- length(unique(sp_long$group))

  ggsave(output_file, p, width = 6 + n_groups * 0.8, height = 4 + n_sp * 0.35, limitsize = FALSE)
  message("  Saved: ", basename(output_file))
}


#' Create Pathway-level Heatmap Grouped by Super-pathway
#'
#' @keywords internal
create_pathway_heatmap_grouped <- function(combined_results,
                                            output_file,
                                            group_colors,
                                            title = "Pathway Gene Ratios") {

  suppressPackageStartupMessages({
    require(ggplot2)
    require(dplyr)
  })

  # Order pathways by super-pathway, then by gene ratio
  pathway_order <- combined_results %>%
    dplyr::group_by(super_pathway, pathway) %>%
    dplyr::summarise(mean_ratio = mean(gene_ratio, na.rm = TRUE), .groups = "drop") %>%
    dplyr::arrange(super_pathway, dplyr::desc(mean_ratio)) %>%
    dplyr::pull(pathway)

  combined_results$pathway <- factor(combined_results$pathway, levels = rev(pathway_order))

  # Limit to top pathways per super-pathway for readability
  top_pathways <- combined_results %>%
    dplyr::group_by(super_pathway) %>%
    dplyr::slice_max(order_by = abs(gene_ratio), n = 10, with_ties = FALSE) %>%
    dplyr::pull(pathway) %>%
    unique()

  plot_data <- combined_results[combined_results$pathway %in% top_pathways, ]

  max_val <- max(abs(plot_data$gene_ratio), na.rm = TRUE)

  p <- ggplot(plot_data, aes(x = group, y = pathway, fill = gene_ratio)) +
    geom_tile(color = "white", linewidth = 0.3) +
    scale_fill_gradient2(
      low = "#2166AC", mid = "white", high = "#B2182B",
      midpoint = 0, limits = c(-max_val, max_val),
      name = "Gene\nRatio"
    ) +
    facet_grid(super_pathway ~ ., scales = "free_y", space = "free_y") +
    labs(
      title = title,
      subtitle = "Top 10 pathways per super-pathway",
      x = "Group",
      y = NULL
    ) +
    theme_minimal(base_size = 10) +
    theme(
      axis.text.x = element_text(angle = 45, hjust = 1, face = "bold"),
      axis.text.y = element_text(size = 7),
      strip.text.y = element_text(angle = 0, hjust = 0, face = "bold", size = 8),
      strip.background = element_rect(fill = "grey90", color = NA),
      panel.grid = element_blank(),
      plot.title = element_text(face = "bold"),
      legend.position = "right"
    )

  n_pathways <- length(unique(plot_data$pathway))
  ggsave(output_file, p, width = 10, height = max(8, n_pathways * 0.2), limitsize = FALSE)
  message("  Saved: ", basename(output_file))
}


#' Create Lollipop Plot for Single Group
#'
#' Shows UP and DOWN gene ratios separately with dot size representing magnitude
#'
#' @keywords internal
create_lollipop_plot <- function(group_data,
                                  output_file,
                                  group_name,
                                  group_color = "#4A90D9") {

  suppressPackageStartupMessages({
    require(ggplot2)
    require(dplyr)
    require(tidyr)
  })

  # Prepare data - separate UP and DOWN
  plot_data <- group_data %>%
    dplyr::select(super_pathway, pathway, gene_ratio_up, gene_ratio_down) %>%
    tidyr::pivot_longer(
      cols = c(gene_ratio_up, gene_ratio_down),
      names_to = "direction",
      values_to = "gene_ratio"
    ) %>%
    dplyr::filter(!is.na(gene_ratio)) %>%
    dplyr::mutate(
      direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN"),
      direction = factor(direction, levels = c("DOWN", "UP"))
    )

  if (nrow(plot_data) == 0) {
    message("  No data for ", group_name, ", skipping...")
    return(invisible(NULL))
  }

  # Order pathways by super-pathway
  pathway_order <- plot_data %>%
    dplyr::arrange(super_pathway, dplyr::desc(abs(gene_ratio))) %>%
    dplyr::pull(pathway) %>%
    unique()

  plot_data$pathway <- factor(plot_data$pathway, levels = rev(pathway_order))

  # Create lollipop plot
  p <- ggplot(plot_data, aes(x = gene_ratio, y = pathway)) +
    # Lollipop stem
    geom_segment(aes(x = 0, xend = gene_ratio, y = pathway, yend = pathway),
                 color = "grey60", linewidth = 0.5) +
    # Lollipop head
    geom_point(aes(size = abs(gene_ratio), color = direction), alpha = 0.8) +
    # Vertical line at 0
    geom_vline(xintercept = 0, linetype = "dashed", color = "grey40") +
    # Facet by super-pathway
    facet_grid(super_pathway ~ ., scales = "free_y", space = "free_y") +
    # Colors
    scale_color_manual(
      values = c("UP" = "#D73027", "DOWN" = "#4575B4"),
      name = "Direction"
    ) +
    scale_size_continuous(
      range = c(2, 8),
      name = "Gene Ratio"
    ) +
    # Labels
    labs(
      title = paste0("Pathway Gene Ratios: ", group_name),
      subtitle = "Dot size represents gene ratio magnitude",
      x = "Gene Ratio (UP = positive, DOWN = negative)",
      y = NULL
    ) +
    theme_minimal(base_size = 10) +
    theme(
      axis.text.y = element_text(size = 7),
      strip.text.y = element_text(angle = 0, hjust = 0, face = "bold", size = 8),
      strip.background = element_rect(fill = "grey90", color = NA),
      panel.grid.major.y = element_blank(),
      panel.grid.minor = element_blank(),
      plot.title = element_text(face = "bold", size = 14),
      legend.position = "bottom",
      legend.box = "horizontal"
    ) +
    guides(
      color = guide_legend(override.aes = list(size = 4)),
      size = guide_legend(nrow = 1)
    )

  n_pathways <- length(unique(plot_data$pathway))
  ggsave(output_file, p, width = 12, height = max(8, n_pathways * 0.25), limitsize = FALSE)
  message("  Saved: ", basename(output_file))
}


#' Create Combined Lollipop Plot for All Groups
#'
#' @keywords internal
create_combined_lollipop_plot <- function(combined_results,
                                           output_file,
                                           group_colors) {

  suppressPackageStartupMessages({
    require(ggplot2)
    require(dplyr)
    require(tidyr)
  })

  # Prepare data
  plot_data <- combined_results %>%
    dplyr::select(super_pathway, pathway, group, gene_ratio_up, gene_ratio_down) %>%
    tidyr::pivot_longer(
      cols = c(gene_ratio_up, gene_ratio_down),
      names_to = "direction",
      values_to = "gene_ratio"
    ) %>%
    dplyr::filter(!is.na(gene_ratio)) %>%
    dplyr::mutate(
      direction = ifelse(direction == "gene_ratio_up", "UP", "DOWN")
    )

  # Select top pathways for readability
  top_pathways <- combined_results %>%
    dplyr::group_by(pathway) %>%
    dplyr::summarise(max_ratio = max(abs(gene_ratio), na.rm = TRUE)) %>%
    dplyr::slice_max(order_by = max_ratio, n = 50) %>%
    dplyr::pull(pathway)

  plot_data <- plot_data[plot_data$pathway %in% top_pathways, ]

  # Order pathways
  pathway_order <- plot_data %>%
    dplyr::group_by(pathway) %>%
    dplyr::summarise(mean_ratio = mean(gene_ratio, na.rm = TRUE)) %>%
    dplyr::arrange(dplyr::desc(mean_ratio)) %>%
    dplyr::pull(pathway)

  plot_data$pathway <- factor(plot_data$pathway, levels = rev(pathway_order))

  p <- ggplot(plot_data, aes(x = gene_ratio, y = pathway)) +
    geom_segment(aes(x = 0, xend = gene_ratio, y = pathway, yend = pathway),
                 color = "grey70", linewidth = 0.3) +
    geom_point(aes(size = abs(gene_ratio), color = direction, shape = group), alpha = 0.7) +
    geom_vline(xintercept = 0, linetype = "dashed", color = "grey40") +
    scale_color_manual(values = c("UP" = "#D73027", "DOWN" = "#4575B4")) +
    scale_size_continuous(range = c(1.5, 6)) +
    labs(
      title = "Pathway Gene Ratios Across All Groups",
      subtitle = "Top 50 pathways by maximum gene ratio",
      x = "Gene Ratio",
      y = NULL
    ) +
    theme_minimal(base_size = 10) +
    theme(
      axis.text.y = element_text(size = 6),
      panel.grid.major.y = element_blank(),
      plot.title = element_text(face = "bold"),
      legend.position = "bottom"
    ) +
    guides(
      shape = guide_legend(nrow = 1),
      color = guide_legend(override.aes = list(size = 4)),
      size = guide_legend(nrow = 1)
    )

  ggsave(output_file, p, width = 14, height = 14, limitsize = FALSE)
  message("  Saved: ", basename(output_file))
}


#' Create Summary Bar Plot
#'
#' @keywords internal
create_summary_barplot <- function(combined_results, output_file, group_colors) {

  suppressPackageStartupMessages({
    require(ggplot2)
    require(dplyr)
    require(tidyr)
  })

  # Calculate summary statistics
  summary_stats <- combined_results %>%
    dplyr::group_by(group) %>%
    dplyr::summarise(
      Total_Pathways = dplyr::n(),
      UP_Only = sum(!is.na(gene_ratio_up) & is.na(gene_ratio_down)),
      DOWN_Only = sum(is.na(gene_ratio_up) & !is.na(gene_ratio_down)),
      Both = sum(!is.na(gene_ratio_up) & !is.na(gene_ratio_down)),
      .groups = "drop"
    ) %>%
    tidyr::pivot_longer(
      cols = c(UP_Only, DOWN_Only, Both),
      names_to = "Category",
      values_to = "Count"
    )

  summary_stats$Category <- factor(summary_stats$Category,
                                    levels = c("UP_Only", "DOWN_Only", "Both"))

  p <- ggplot(summary_stats, aes(x = group, y = Count, fill = Category)) +
    geom_bar(stat = "identity", position = "stack", color = "white", linewidth = 0.3) +
    geom_text(aes(label = Count), position = position_stack(vjust = 0.5), size = 3) +
    scale_fill_manual(
      values = c("UP_Only" = "#D73027", "DOWN_Only" = "#4575B4", "Both" = "#7570B3"),
      labels = c("UP Only", "DOWN Only", "Both UP & DOWN")
    ) +
    labs(
      title = "Significant Pathways by Direction",
      subtitle = "Number of pathways meeting significance threshold (GR >= 0.2)",
      x = "Group",
      y = "Number of Pathways",
      fill = "Direction"
    ) +
    theme_minimal(base_size = 12) +
    theme(
      axis.text.x = element_text(angle = 45, hjust = 1, face = "bold"),
      plot.title = element_text(face = "bold"),
      legend.position = "top"
    )

  ggsave(output_file, p, width = 8, height = 6)
  message("  Saved: ", basename(output_file))
}


#' Create Super-pathway Distribution Plot
#'
#' @keywords internal
create_superpathway_distribution <- function(combined_results, output_file, group_colors) {

  suppressPackageStartupMessages({
    require(ggplot2)
    require(dplyr)
  })

  # Count pathways per super-pathway per group
  sp_counts <- combined_results %>%
    dplyr::group_by(group, super_pathway) %>%
    dplyr::summarise(n_pathways = dplyr::n(), .groups = "drop")

  # Order super-pathways by total count
  sp_order <- sp_counts %>%
    dplyr::group_by(super_pathway) %>%
    dplyr::summarise(total = sum(n_pathways)) %>%
    dplyr::arrange(dplyr::desc(total)) %>%
    dplyr::pull(super_pathway)

  sp_counts$super_pathway <- factor(sp_counts$super_pathway, levels = rev(sp_order))

  p <- ggplot(sp_counts, aes(x = n_pathways, y = super_pathway, fill = group)) +
    geom_bar(stat = "identity", position = "dodge", color = "white", linewidth = 0.2) +
    scale_fill_manual(values = group_colors) +
    labs(
      title = "Significant Pathways per Super-pathway",
      subtitle = "Distribution across groups",
      x = "Number of Significant Pathways",
      y = "Super-pathway",
      fill = "Group"
    ) +
    theme_minimal(base_size = 11) +
    theme(
      axis.text.y = element_text(size = 9),
      plot.title = element_text(face = "bold"),
      legend.position = "top"
    )

  n_sp <- length(unique(sp_counts$super_pathway))
  ggsave(output_file, p, width = 10, height = max(6, n_sp * 0.4), limitsize = FALSE)
  message("  Saved: ", basename(output_file))
}


#' Auto-generate Color Palette for Groups
#'
#' @keywords internal
auto_generate_colors <- function(groups) {
  n <- length(groups)

  if (n <= 4) {
    colors <- c("#E41A1C", "#377EB8", "#4DAF4A", "#984EA3")[1:n]
  } else if (n <= 8) {
    colors <- RColorBrewer::brewer.pal(n, "Set1")
  } else {
    colors <- grDevices::colorRampPalette(RColorBrewer::brewer.pal(8, "Set1"))(n)
  }

  setNames(colors, groups)
}
