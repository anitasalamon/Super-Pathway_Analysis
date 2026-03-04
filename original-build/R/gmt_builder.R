# gmt_builder.R
# Functions for generating GMT files from Reactome data
# GMT format: pathway_name <tab> description <tab> gene1 <tab> gene2 <tab> ...

#' Create GMT List from Reactome Data
#'
#' Creates a named list structure suitable for GMT files and enrichment analysis.
#' Each element is a pathway containing a vector of gene symbols.
#'
#' @param reactome_data List from load_reactome_data()
#' @param terminal_only Logical. If TRUE (default), only include terminal (leaf) pathways
#' @param min_genes Integer. Minimum genes per pathway (default: 10)
#' @param max_genes Integer. Maximum genes per pathway (default: 500, NULL for no limit)
#' @param use_pathway_names Logical. If TRUE, use pathway names as list names instead of IDs
#'
#' @return Named list: pathway -> character vector of gene symbols
#'
#' @examples
#' \dontrun{
#' mouse_data <- load_reactome_data("mouse", cache_dir = "test_cache")
#' gmt_list <- create_gmt_list(mouse_data, min_genes = 10)
#' length(gmt_list)  # Number of pathways
#' head(gmt_list[[1]])  # Genes in first pathway
#' }
#'
#' @export
create_gmt_list <- function(reactome_data,
                            terminal_only = TRUE,
                            min_genes = 10,
                            max_genes = 500,
                            use_pathway_names = FALSE) {

  pe_mapping <- reactome_data$pe_mapping
  relations <- reactome_data$pathway_relations

  message("Creating GMT list...")

  # Filter to appropriate pathway set
  if (terminal_only) {
    target_ids <- find_terminal_pathways(relations, pe_mapping)
    pe_mapping <- pe_mapping[pe_mapping$pathway_id %in% target_ids, ]
    message("  Filtered to ", length(target_ids), " terminal pathways")
  } else {
    # Include terminals + intermediates (all enrichable pathways)
    target_ids <- find_enrichable_pathways(relations, pe_mapping)
    pe_mapping <- pe_mapping[pe_mapping$pathway_id %in% target_ids, ]
    message("  Filtered to ", length(target_ids), " enrichable pathways (terminals + intermediates)")
  }

  # Create pathway -> genes lookup
  gmt_list <- split(pe_mapping$gene_symbol, pe_mapping$pathway_id)
  gmt_list <- lapply(gmt_list, unique)

  message("  Initial pathways: ", length(gmt_list))

  # Filter by gene count
  gene_counts <- sapply(gmt_list, length)

  if (min_genes > 1) {
    gmt_list <- gmt_list[gene_counts >= min_genes]
    message("  After min_genes filter (>=", min_genes, "): ", length(gmt_list))
  }

  if (!is.null(max_genes)) {
    gene_counts <- sapply(gmt_list, length)
    gmt_list <- gmt_list[gene_counts <= max_genes]
    message("  After max_genes filter (<=", max_genes, "): ", length(gmt_list))
  }

  # Optionally convert IDs to names
  if (use_pathway_names) {
    pathway_names <- unique(pe_mapping[, c("pathway_id", "pathway_name")])
    name_lookup <- setNames(pathway_names$pathway_name, pathway_names$pathway_id)

    old_names <- names(gmt_list)
    new_names <- name_lookup[old_names]
    new_names[is.na(new_names)] <- old_names[is.na(new_names)]
    names(gmt_list) <- new_names
  }

  # Report statistics
  gene_counts <- sapply(gmt_list, length)
  message("  Final pathways: ", length(gmt_list))
  message("  Genes per pathway: min=", min(gene_counts),
          ", median=", median(gene_counts),
          ", max=", max(gene_counts))

  return(gmt_list)
}

#' Write GMT File
#'
#' Writes a GMT list to a file in standard GMT format.
#'
#' @param gmt_list Named list from create_gmt_list()
#' @param output_path Character. Path to save GMT file
#' @param description Character. Description to use for all pathways (default: "Reactome")
#'
#' @return Invisible path to saved file
#'
#' @examples
#' \dontrun{
#' mouse_data <- load_reactome_data("mouse", cache_dir = "test_cache")
#' gmt_list <- create_gmt_list(mouse_data)
#' write_gmt_file(gmt_list, "Reactome_mouse.gmt")
#' }
#'
#' @export
write_gmt_file <- function(gmt_list, output_path, description = "Reactome") {

  # Create GMT lines
  lines <- vapply(names(gmt_list), function(pathway) {
    genes <- gmt_list[[pathway]]
    paste(c(pathway, description, genes), collapse = "\t")
  }, character(1), USE.NAMES = FALSE)

  # Write to file
  writeLines(lines, output_path)
  message("Saved GMT file: ", output_path)
  message("  Pathways: ", length(gmt_list))
  message("  Total gene-pathway associations: ", sum(sapply(gmt_list, length)))

  invisible(output_path)
}

#' Read GMT File
#'
#' Reads a GMT file into a named list structure.
#'
#' @param gmt_path Character. Path to GMT file
#'
#' @return Named list: pathway -> character vector of gene symbols
#' @export
read_gmt_file <- function(gmt_path) {
  if (!file.exists(gmt_path)) {
    stop("GMT file not found: ", gmt_path)
  }

  lines <- readLines(gmt_path)

  gmt_list <- lapply(lines, function(line) {
    parts <- strsplit(line, "\t")[[1]]
    # First element is pathway name, second is description, rest are genes
    if (length(parts) >= 3) {
      parts[3:length(parts)]
    } else {
      character(0)
    }
  })

  # Extract pathway names
  names(gmt_list) <- sapply(lines, function(line) {
    strsplit(line, "\t")[[1]][1]
  })

  message("Read ", length(gmt_list), " pathways from GMT file")

  return(gmt_list)
}

#' Generate Complete GMT Files for a Species
#'
#' Downloads Reactome data (if needed) and generates GMT files.
#'
#' @param species Character. "human" or "mouse"
#' @param output_dir Character. Directory to save GMT files
#' @param cache_dir Character. Cache directory for Reactome downloads
#' @param min_genes Integer. Minimum genes per pathway (default: 10)
#' @param max_genes Integer. Maximum genes per pathway (default: 500)
#'
#' @return List with paths to generated files
#'
#' @examples
#' \dontrun{
#' files <- generate_gmt_files("mouse", output_dir = "gmt_output")
#' }
#'
#' @export
generate_gmt_files <- function(species = c("human", "mouse"),
                               output_dir = ".",
                               cache_dir = NULL,
                               min_genes = 10,
                               max_genes = 500) {

  species <- match.arg(species)

  message("\n=== Generating GMT Files for ", species, " ===\n")

  # Create output directory
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE)
  }

  # Load Reactome data
  reactome_data <- load_reactome_data(species = species, cache_dir = cache_dir)

  # Create GMT list (includes terminals + intermediates)
  gmt_list <- create_gmt_list(
    reactome_data,
    terminal_only = FALSE,
    min_genes = min_genes,
    max_genes = max_genes,
    use_pathway_names = FALSE
  )

  # Generate file paths
  species_label <- if (species == "human") "Hs" else "Mm"
  version <- reactome_data$version

  gmt_path_id <- file.path(output_dir,
    sprintf("Reactome_v%s_%s_pathways_by_id.gmt", version, species_label))
  gmt_path_name <- file.path(output_dir,
    sprintf("Reactome_v%s_%s_pathways_by_name.gmt", version, species_label))

  # Write GMT with IDs
  write_gmt_file(gmt_list, gmt_path_id)

  # Write GMT with names
  gmt_list_named <- create_gmt_list(
    reactome_data,
    terminal_only = FALSE,
    min_genes = min_genes,
    max_genes = max_genes,
    use_pathway_names = TRUE
  )
  write_gmt_file(gmt_list_named, gmt_path_name)

  # Also build and save hierarchy
  hierarchy <- build_pathway_hierarchy(reactome_data)
  hierarchy_path <- file.path(output_dir,
    sprintf("Reactome_v%s_%s_hierarchy.csv", version, species_label))
  export_hierarchy_csv(hierarchy, hierarchy_path)

  message("\n=== GMT Generation Complete ===\n")

  return(list(
    gmt_by_id = gmt_path_id,
    gmt_by_name = gmt_path_name,
    hierarchy = hierarchy_path,
    species = species,
    version = version,
    n_pathways = length(gmt_list),
    n_genes = length(unique(unlist(gmt_list)))
  ))
}

#' Get Pathway Size Distribution
#'
#' Returns statistics about pathway sizes (number of genes).
#'
#' @param gmt_list Named list from create_gmt_list()
#'
#' @return data.frame with size distribution statistics
#' @export
get_pathway_size_distribution <- function(gmt_list) {
  sizes <- sapply(gmt_list, length)

  data.frame(
    statistic = c("min", "q1", "median", "mean", "q3", "max", "total_pathways"),
    value = c(
      min(sizes),
      quantile(sizes, 0.25),
      median(sizes),
      round(mean(sizes), 1),
      quantile(sizes, 0.75),
      max(sizes),
      length(sizes)
    )
  )
}

#' Filter GMT List by Genes
#'
#' Filters a GMT list to only include specified genes.
#' Useful for restricting to genes in your expression data.
#'
#' @param gmt_list Named list from create_gmt_list()
#' @param genes Character vector. Genes to keep
#' @param min_genes Integer. Minimum genes per pathway after filtering
#'
#' @return Filtered GMT list
#' @export
filter_gmt_by_genes <- function(gmt_list, genes, min_genes = 3) {
  # Filter each pathway to only include specified genes
  filtered <- lapply(gmt_list, function(pathway_genes) {
    intersect(pathway_genes, genes)
  })

  # Remove empty or too-small pathways
  gene_counts <- sapply(filtered, length)
  filtered <- filtered[gene_counts >= min_genes]

  message("Filtered to ", length(filtered), " pathways with >= ", min_genes, " genes")

  return(filtered)
}
