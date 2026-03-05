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


# ============================================================
# Gene Concordance Score (GCS) Functions
# ============================================================

#' Compute Gene-Level Concordance Scores
#'
#' For each pathway shared between two groups, identifies genes present in both
#' groups and computes a concordance score based on fold-change agreement.
#'
#' Formula: GCS = (FC_G1 * FC_G2) / (1 + abs(FC_G1 - FC_G2))
#'
#' @param pathway_data Prioritized pathway data (from prioritized_all_groups()).
#'   Must contain: pathway, super_pathway, sub_pathway, group, all_DE_genes
#' @param de_data_std Named list of standardized DE data frames (rv$de_data_std).
#'   Each element has columns: gene, log2FC
#' @param group_x Name of group 1
#' @param group_y Name of group 2
#' @return Data frame with columns: pathway, super_pathway, sub_pathway,
#'   gene, fc_g1, fc_g2, gcs, concordance_type
#' @export
compute_gene_concordance <- function(pathway_data, de_data_std, group_x, group_y) {

  # Get DE lookup tables for each group (deduplicate, keep largest |FC|)
  de_x <- de_data_std[[group_x]]
  de_y <- de_data_std[[group_y]]

  if (is.null(de_x) || is.null(de_y)) {
    return(data.frame(
      pathway = character(), super_pathway = character(),
      sub_pathway = character(), gene = character(),
      fc_g1 = numeric(), fc_g2 = numeric(),
      gcs = numeric(), concordance_type = character(),
      is_weak = logical(), stringsAsFactors = FALSE
    ))
  }

  # Build lookup: toupper(gene) -> log2FC (keep max |FC| per gene)
  build_fc_lookup <- function(de_df) {
    de_df <- de_df[order(-abs(de_df$log2FC)), ]
    de_df <- de_df[!duplicated(toupper(de_df$gene)), ]
    stats::setNames(de_df$log2FC, toupper(de_df$gene))
  }

  fc_lookup_x <- build_fc_lookup(de_x)
  fc_lookup_y <- build_fc_lookup(de_y)

  # Filter to pathways present in both groups
  pw_x <- pathway_data[pathway_data$group == group_x, ]
  pw_y <- pathway_data[pathway_data$group == group_y, ]
  shared_pathways <- intersect(pw_x$pathway, pw_y$pathway)

  if (length(shared_pathways) == 0) {
    return(data.frame(
      pathway = character(), super_pathway = character(),
      sub_pathway = character(), gene = character(),
      fc_g1 = numeric(), fc_g2 = numeric(),
      gcs = numeric(), concordance_type = character(),
      is_weak = logical(), stringsAsFactors = FALSE
    ))
  }

  results <- list()

  for (pw in shared_pathways) {
    # Get gene lists from both groups for this pathway
    row_x <- pw_x[pw_x$pathway == pw, ]
    row_y <- pw_y[pw_y$pathway == pw, ]

    genes_x <- parse_gene_list(row_x$all_DE_genes[1])
    genes_y <- parse_gene_list(row_y$all_DE_genes[1])

    if (length(genes_x) == 0 && length(genes_y) == 0) next

    # Union of genes from both groups (case-insensitive)
    genes_x_upper <- toupper(genes_x)
    genes_y_upper <- toupper(genes_y)
    all_genes <- union(genes_x_upper, genes_y_upper)

    if (length(all_genes) == 0) next

    # Look up fold changes; genes missing from a group get FC = 0
    fc_g1 <- ifelse(all_genes %in% names(fc_lookup_x), fc_lookup_x[all_genes], 0)
    fc_g2 <- ifelse(all_genes %in% names(fc_lookup_y), fc_lookup_y[all_genes], 0)

    # GCS = (FC_G1 * FC_G2) / (1 + abs(FC_G1 - FC_G2))
    gcs <- (fc_g1 * fc_g2) / (1 + abs(fc_g1 - fc_g2))

    # Three-category classification:
    #   concordant (GCS > 0), discordant (GCS < 0), group-unique (one FC == 0)
    is_unique <- (fc_g1 == 0) | (fc_g2 == 0)
    concordance_type <- ifelse(is_unique, "unique",
                        ifelse(gcs > 0, "concordant", "discordant"))
    is_weak <- abs(gcs) < 0.1

    # Get hierarchy info
    sp <- row_x$super_pathway[1]
    sub <- row_x$sub_pathway[1]

    results[[pw]] <- data.frame(
      pathway = pw,
      super_pathway = sp,
      sub_pathway = sub,
      gene = all_genes,
      fc_g1 = as.numeric(fc_g1),
      fc_g2 = as.numeric(fc_g2),
      gcs = as.numeric(gcs),
      concordance_type = concordance_type,
      is_weak = is_weak,
      stringsAsFactors = FALSE,
      row.names = NULL
    )
  }

  if (length(results) == 0) {
    return(data.frame(
      pathway = character(), super_pathway = character(),
      sub_pathway = character(), gene = character(),
      fc_g1 = numeric(), fc_g2 = numeric(),
      gcs = numeric(), concordance_type = character(),
      is_weak = logical(), stringsAsFactors = FALSE
    ))
  }

  dplyr::bind_rows(results)
}


#' Parse Gene List String
#'
#' Splits comma/semicolon-separated gene strings from all_DE_genes column.
#'
#' @param gene_string Character string of gene names
#' @return Character vector of trimmed, unique, non-empty gene names
#' @keywords internal
parse_gene_list <- function(gene_string) {
  if (is.na(gene_string) || nchar(gene_string) == 0) return(character())
  genes <- unlist(strsplit(gene_string, "[,;]+"))
  genes <- trimws(genes)
  genes <- genes[nchar(genes) > 0]
  unique(genes)
}


#' Aggregate Gene Concordance to Pathway Level
#'
#' Computes mean and median GCS per pathway (Pathway Gene Concordance Score).
#' PGCS is computed from shared genes only (excludes group-unique).
#'
#' @param gene_concordance Data frame from compute_gene_concordance()
#' @return Data frame with columns: pathway, super_pathway, sub_pathway,
#'   pgcs_mean, pgcs_median, n_union, n_shared_genes, n_concordant, n_discordant,
#'   n_unique, n_weak, pct_concordant, gene_overlap
#' @export
aggregate_gene_concordance <- function(gene_concordance) {
  if (nrow(gene_concordance) == 0) {
    return(data.frame(
      pathway = character(), super_pathway = character(),
      sub_pathway = character(), pgcs_mean = numeric(),
      pgcs_median = numeric(), n_shared_genes = integer(),
      n_concordant = integer(), n_discordant = integer(),
      n_weak = integer(), pct_concordant = numeric(),
      stringsAsFactors = FALSE
    ))
  }

  gene_concordance %>%
    dplyr::group_by(pathway, super_pathway, sub_pathway) %>%
    dplyr::summarise(
      # PGCS from shared genes only (excludes group-unique)
      pgcs_mean = mean(gcs[concordance_type != "unique"], na.rm = TRUE),
      pgcs_median = stats::median(gcs[concordance_type != "unique"], na.rm = TRUE),
      n_union = dplyr::n(),
      n_shared_genes = sum(concordance_type != "unique"),
      n_concordant = sum(concordance_type == "concordant"),
      n_discordant = sum(concordance_type == "discordant"),
      n_unique = sum(concordance_type == "unique"),
      n_weak = sum(is_weak & concordance_type != "unique"),
      # Direction concordance among shared genes only
      pct_concordant = ifelse(n_shared_genes > 0,
        n_concordant / n_shared_genes, NA_real_),
      # Gene overlap = shared / union
      gene_overlap = n_shared_genes / dplyr::n(),
      .groups = "drop"
    ) %>%
    dplyr::arrange(dplyr::desc(abs(pgcs_mean)))
}


#' Aggregate Gene Concordance to Super-Pathway Level
#'
#' Computes concordance summary statistics per super-pathway.
#'
#' @param gene_concordance Data frame from compute_gene_concordance()
#' @return Data frame with columns: super_pathway, sp_pgcs_mean, sp_pgcs_median,
#'   n_pathways, n_shared_genes, n_concordant, n_discordant, n_weak, pct_concordant
#' @export
aggregate_sp_concordance <- function(gene_concordance) {
  if (nrow(gene_concordance) == 0) {
    return(data.frame(
      super_pathway = character(), sp_pgcs_mean = numeric(),
      sp_pgcs_median = numeric(), n_pathways = integer(),
      n_shared_genes = integer(), n_concordant = integer(),
      n_discordant = integer(), n_weak = integer(),
      n_weak_concordant = integer(), n_weak_discordant = integer(),
      pct_concordant = numeric(), stringsAsFactors = FALSE
    ))
  }

  # 1. Compute pathway-level PGCS from shared genes only
  pw_level <- gene_concordance %>%
    dplyr::filter(concordance_type != "unique") %>%
    dplyr::group_by(super_pathway, pathway) %>%
    dplyr::summarise(
      pgcs_mean = mean(gcs, na.rm = TRUE),
      pgcs_median = stats::median(gcs, na.rm = TRUE),
      .groups = "drop"
    )

  # 2. SP-level GCS = mean/median of pathway-level PGCS (equal weight per pathway)
  sp_gcs <- pw_level %>%
    dplyr::group_by(super_pathway) %>%
    dplyr::summarise(
      sp_pgcs_mean = mean(pgcs_mean, na.rm = TRUE),
      sp_pgcs_median = stats::median(pgcs_median, na.rm = TRUE),
      n_pathways = dplyr::n(),
      .groups = "drop"
    )

  # 3. Deduplicate genes within each SP for gene counts
  gc_dedup <- gene_concordance %>%
    dplyr::mutate(gene_upper = toupper(gene)) %>%
    dplyr::arrange(dplyr::desc(abs(gcs))) %>%
    dplyr::distinct(super_pathway, gene_upper, .keep_all = TRUE)

  sp_genes <- gc_dedup %>%
    dplyr::group_by(super_pathway) %>%
    dplyr::summarise(
      n_union = dplyr::n(),
      n_shared_genes = sum(concordance_type != "unique"),
      n_concordant = sum(concordance_type == "concordant"),
      n_discordant = sum(concordance_type == "discordant"),
      n_unique = sum(concordance_type == "unique"),
      n_weak = sum(is_weak & concordance_type != "unique"),
      n_weak_concordant = sum(is_weak & concordance_type == "concordant"),
      n_weak_discordant = sum(is_weak & concordance_type == "discordant"),
      # Direction concordance among shared genes only
      pct_concordant = ifelse(n_shared_genes > 0,
        n_concordant / n_shared_genes, NA_real_),
      # Gene overlap
      gene_overlap = n_shared_genes / dplyr::n(),
      .groups = "drop"
    )

  # 4. Join pathway-level GCS with gene-level counts
  sp_gcs %>%
    dplyr::left_join(sp_genes, by = "super_pathway") %>%
    dplyr::arrange(dplyr::desc(sp_pgcs_mean))
}


#' Get Gene-Level Detail for a Single Pathway
#'
#' Returns gene-level concordance data for a specific pathway, sorted by GCS.
#'
#' @param gene_concordance Data frame from compute_gene_concordance()
#' @param pathway_name Name of the pathway to drill into
#' @return Data frame filtered to the selected pathway, sorted by gcs descending
#' @export
get_gene_concordance_detail <- function(gene_concordance, pathway_name) {
  gene_concordance %>%
    dplyr::filter(pathway == pathway_name) %>%
    dplyr::arrange(dplyr::desc(gcs))
}


#' Format Gene Concordance Data for CSV Export
#'
#' Produces a Prism-ready data frame with pathway-level and gene-level data.
#'
#' @param gene_concordance Data frame from compute_gene_concordance()
#' @param aggregated Data frame from aggregate_gene_concordance()
#' @param group_x Name of group 1
#' @param group_y Name of group 2
#' @return Data frame ready for write.csv()
#' @export
format_concordance_export <- function(gene_concordance, aggregated, group_x, group_y) {
  # Gene-level export
  gene_export <- gene_concordance %>%
    dplyr::arrange(pathway, dplyr::desc(gcs)) %>%
    dplyr::select(
      Pathway = pathway,
      Super_Pathway = super_pathway,
      Sub_Pathway = sub_pathway,
      Gene = gene,
      fc_g1, fc_g2,
      GCS = gcs,
      Type = concordance_type,
      Weak = is_weak
    )

  names(gene_export)[names(gene_export) == "fc_g1"] <- paste0("log2FC_", group_x)
  names(gene_export)[names(gene_export) == "fc_g2"] <- paste0("log2FC_", group_y)

  # Append pathway summary as trailing rows
  n_cols <- ncol(gene_export)
  sep_row <- as.data.frame(matrix("", nrow = 1, ncol = n_cols), stringsAsFactors = FALSE)
  names(sep_row) <- names(gene_export)
  sep_row[[1]] <- "--- Pathway Summary (PGCS) ---"

  summary_rows <- lapply(seq_len(nrow(aggregated)), function(i) {
    row <- as.data.frame(matrix("", nrow = 1, ncol = n_cols), stringsAsFactors = FALSE)
    names(row) <- names(gene_export)
    row[[1]] <- aggregated$pathway[i]
    row[[2]] <- aggregated$super_pathway[i]
    row[[3]] <- aggregated$sub_pathway[i]
    row[[4]] <- paste0("n_shared=", aggregated$n_shared_genes[i],
                       " n_unique=", aggregated$n_unique[i])
    row[[5]] <- paste0("mean_GCS=", round(aggregated$pgcs_mean[i], 4))
    row[[6]] <- paste0("median_GCS=", round(aggregated$pgcs_median[i], 4))
    row[[7]] <- paste0("concordant=", round(aggregated$pct_concordant[i] * 100, 1),
                       "% overlap=", round(aggregated$gene_overlap[i] * 100, 1), "%")
    row
  })

  rbind(gene_export, sep_row, do.call(rbind, summary_rows))
}
