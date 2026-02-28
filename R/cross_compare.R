#' Cross-Comparison Functions
#'
#' Pure comparison functions for pairwise group analysis (no Shiny dependency).

#' Build Comparison Table
#'
#' Pivots prioritized data wide for two groups and computes presence/difference.
#'
#' @param data Prioritized data frame with pathway, super_pathway, sub_pathway, group columns
#' @param group_x Name of group for x-axis
#' @param group_y Name of group for y-axis
#' @param metric Column name of the metric to compare (e.g. "afc", "agr", "pis")
#' @return Data frame with columns: pathway, super_pathway, sub_pathway, x_val, y_val, presence, difference
#' @export
build_comparison_table <- function(data, group_x, group_y, metric) {
  df <- data %>%
    dplyr::filter(group %in% c(group_x, group_y)) %>%
    dplyr::select(pathway, super_pathway, sub_pathway, group, !!rlang::sym(metric))

  wide <- df %>%
    tidyr::pivot_wider(
      id_cols = c(pathway, super_pathway, sub_pathway),
      names_from = group,
      values_from = !!rlang::sym(metric)
    )

  wide$x_val <- wide[[group_x]]
  wide$y_val <- wide[[group_y]]

  wide$presence <- dplyr::case_when(
    !is.na(wide$x_val) & !is.na(wide$y_val) ~ "both",
    !is.na(wide$x_val) ~ "x_only",
    !is.na(wide$y_val) ~ "y_only",
    TRUE ~ NA_character_
  )

  wide$difference <- wide$x_val - wide$y_val

  wide
}


#' Compute Correlations
#'
#' Calculates Pearson r + p-value overall and per super-pathway.
#'
#' @param comparison_table Data frame from build_comparison_table()
#' @return Data frame: super_pathway | n_shared | r | p_value
#'   Row 1 = "All Pathways", remaining rows = per super-pathway (where n_shared >= 3)
#' @export
compute_correlations <- function(comparison_table) {
  shared <- comparison_table %>%
    dplyr::filter(presence == "both")

  calc_cor <- function(df) {
    n <- nrow(df)
    if (n < 3) {
      return(data.frame(
        n_shared = n, r = NA_real_,
        ccc = NA_real_, p_value = NA_real_
      ))
    }
    test <- stats::cor.test(df$x_val, df$y_val, method = "pearson")
    r <- as.numeric(test$estimate)
    # Lin's Concordance Correlation Coefficient
    mx <- mean(df$x_val, na.rm = TRUE)
    my <- mean(df$y_val, na.rm = TRUE)
    sx <- stats::sd(df$x_val, na.rm = TRUE)
    sy <- stats::sd(df$y_val, na.rm = TRUE)
    ccc <- (2 * r * sx * sy) /
      (sx^2 + sy^2 + (mx - my)^2)
    data.frame(
      n_shared = n, r = r,
      ccc = ccc, p_value = test$p.value
    )
  }

  # Overall
  overall <- calc_cor(shared)
  overall$super_pathway <- "All Pathways"

  # Per super-pathway
  sp_groups <- shared %>%
    dplyr::group_by(super_pathway) %>%
    dplyr::group_split()

  per_sp <- lapply(sp_groups, function(sp_df) {
    res <- calc_cor(sp_df)
    res$super_pathway <- sp_df$super_pathway[1]
    res
  })

  per_sp <- do.call(rbind, per_sp)
  # Only keep SPs with enough data
  per_sp <- per_sp[per_sp$n_shared >= 3, , drop = FALSE]

  result <- rbind(overall, per_sp)
  result <- result[, c("super_pathway", "n_shared", "r", "ccc", "p_value")]
  rownames(result) <- NULL
  result
}


#' Compute Top Differences
#'
#' Returns top N pathways by absolute difference, optionally filtered to one super-pathway.
#'
#' @param comparison_table Data frame from build_comparison_table()
#' @param n_top Number of top pathways to return (default 15)
#' @param super_pathway If non-NULL and non-empty, filter to this super-pathway
#' @return Data frame: pathway, super_pathway, x_val, y_val, difference, abs_difference
#' @export
compute_top_differences <- function(comparison_table, n_top = 15, super_pathway = NULL) {
  shared <- comparison_table %>%
    dplyr::filter(presence == "both") %>%
    dplyr::mutate(abs_difference = abs(difference))

  if (!is.null(super_pathway) && nchar(super_pathway) > 0) {
    shared <- shared %>%
      dplyr::filter(.data$super_pathway == !!super_pathway)
  }

  shared %>%
    dplyr::arrange(dplyr::desc(abs_difference)) %>%
    utils::head(n_top) %>%
    dplyr::select(pathway, super_pathway, x_val, y_val, difference, abs_difference)
}


#' Format Comparison Export
#'
#' Produces a Prism-ready data.frame with descriptive column headers.
#'
#' @param comparison_table Data frame from build_comparison_table()
#' @param correlations Data frame from compute_correlations()
#' @param group_x Name of x-axis group
#' @param group_y Name of y-axis group
#' @param metric_label Display label for the metric (e.g. "AFC", "AGR")
#' @return Data frame ready for write.csv()
#' @export
format_comparison_export <- function(comparison_table, correlations, group_x, group_y, metric_label) {
  export <- comparison_table %>%
    dplyr::mutate(abs_difference = abs(difference)) %>%
    dplyr::arrange(dplyr::desc(abs_difference)) %>%
    dplyr::select(
      Pathway = pathway,
      Super_Pathway = super_pathway,
      Sub_Pathway = sub_pathway,
      x_val, y_val,
      Difference = difference,
      Presence = presence
    )

  # Rename metric columns with descriptive headers
  names(export)[names(export) == "x_val"] <- paste0(metric_label, "_", group_x)
  names(export)[names(export) == "y_val"] <- paste0(metric_label, "_", group_y)

  # Append correlation summary as trailing rows
  n_cols <- ncol(export)
  sep_row <- as.data.frame(matrix("", nrow = 1, ncol = n_cols), stringsAsFactors = FALSE)
  names(sep_row) <- names(export)
  sep_row[[1]] <- "--- Correlation Summary ---"

  cor_rows <- lapply(seq_len(nrow(correlations)), function(i) {
    row <- as.data.frame(matrix("", nrow = 1, ncol = n_cols), stringsAsFactors = FALSE)
    names(row) <- names(export)
    row[[1]] <- correlations$super_pathway[i]
    row[[2]] <- paste0("n=", correlations$n_shared[i])
    row[[3]] <- paste0("r=", round(correlations$r[i], 4))
    row[[4]] <- paste0("CCC=", round(correlations$ccc[i], 4))
    row[[5]] <- paste0("p=", signif(correlations$p_value[i], 4))
    row
  })

  rbind(export, sep_row, do.call(rbind, cor_rows))
}
