# reactome_parser.R
# Functions for parsing Reactome database files
# Part of the automated SuperPathway Analysis pipeline

#' Convert NCBI Gene IDs to Official Gene Symbols
#'
#' Uses org.Mm.eg.db or org.Hs.eg.db to convert NCBI Entrez IDs to
#' official gene symbols.
#'
#' @param ncbi_ids Character or integer vector of NCBI gene IDs
#' @param species Character. "human" or "mouse"
#'
#' @return Named character vector: names are NCBI IDs, values are gene symbols
#' @export
convert_ncbi_to_symbol <- function(ncbi_ids, species = c("human", "mouse")) {
  species <- match.arg(species)

  # Load appropriate annotation database
  if (species == "human") {
    if (!requireNamespace("org.Hs.eg.db", quietly = TRUE)) {
      stop("Package 'org.Hs.eg.db' required. Install with: BiocManager::install('org.Hs.eg.db')")
    }
    org_db <- org.Hs.eg.db::org.Hs.eg.db
  } else {
    if (!requireNamespace("org.Mm.eg.db", quietly = TRUE)) {
      stop("Package 'org.Mm.eg.db' required. Install with: BiocManager::install('org.Mm.eg.db')")
    }
    org_db <- org.Mm.eg.db::org.Mm.eg.db
  }

  if (!requireNamespace("AnnotationDbi", quietly = TRUE)) {
    stop("Package 'AnnotationDbi' required. Install with: BiocManager::install('AnnotationDbi')")
  }

  # Convert to character
  ncbi_ids <- as.character(unique(ncbi_ids))

  message("  Converting ", length(ncbi_ids), " NCBI IDs to gene symbols...")

  # Map IDs to symbols
  symbols <- AnnotationDbi::mapIds(
    org_db,
    keys = ncbi_ids,
    column = "SYMBOL",
    keytype = "ENTREZID",
    multiVals = "first"
  )

  # Report conversion stats
  n_mapped <- sum(!is.na(symbols))
  message("  Mapped: ", n_mapped, " / ", length(ncbi_ids),
          " (", round(100 * n_mapped / length(ncbi_ids), 1), "%)")

  return(symbols)
}

#' Parse NCBI2Reactome_PE_All_Levels.txt
#'
#' Parses the Physical Entity mapping file and converts NCBI Gene IDs to
#' official gene symbols using Bioconductor annotation databases.
#'
#' @param file_path Character. Path to NCBI2Reactome_PE_All_Levels.txt
#' @param species Character. Filter by species: "human", "mouse", or "all"
#' @param convert_symbols Logical. If TRUE (default), convert NCBI IDs to
#'   official gene symbols using org.Mm.eg.db/org.Hs.eg.db
#'
#' @return A data.frame with columns:
#'   \itemize{
#'     \item ncbi_id: NCBI Gene ID (integer)
#'     \item pe_id: Physical Entity stable ID (e.g., R-HSA-12345)
#'     \item gene_symbol: Official gene symbol from NCBI (if convert_symbols=TRUE)
#'     \item pe_name_full: Full PE name with cellular location
#'     \item pathway_id: Reactome pathway stable ID
#'     \item pathway_url: URL to pathway browser
#'     \item pathway_name: Human-readable pathway name
#'     \item evidence_code: Evidence code (TAS, IEA, etc.)
#'     \item species: Species name
#'   }
#'
#' @details
#' The PE file format is tab-separated with columns:
#' NCBI_ID | PE_ID | GeneName [location] | Pathway_ID | URL | Pathway_Name | Evidence | Species
#'
#' When convert_symbols=TRUE, gene symbols are obtained from NCBI annotation
#' databases (org.Mm.eg.db for mouse, org.Hs.eg.db for human) to ensure
#' official nomenclature. This fixes issues like "POLA1" -> "Pola1" for mouse
#' and removes modified protein names like "phospho-Rb1".
#'
#' @examples
#' \dontrun{
#' # Parse for mouse with proper gene symbols
#' mouse_data <- parse_pe_mapping("NCBI2Reactome_PE_All_Levels.txt", species = "mouse")
#'
#' # Parse without symbol conversion (faster, uses PE names)
#' mouse_data <- parse_pe_mapping("NCBI2Reactome_PE_All_Levels.txt",
#'                                species = "mouse", convert_symbols = FALSE)
#' }
#'
#' @export
parse_pe_mapping <- function(file_path, species = c("human", "mouse", "all"),
                             convert_symbols = TRUE) {
  species <- match.arg(species)

  if (!file.exists(file_path)) {
    stop("File not found: ", file_path)
  }

  message("Parsing PE mapping file: ", basename(file_path))

  # Read the tab-separated file (no header)
  data <- utils::read.delim(
    file_path,
    header = FALSE,
    sep = "\t",
    quote = "",
    stringsAsFactors = FALSE,
    col.names = c("ncbi_id", "pe_id", "pe_name_full", "pathway_id",
                  "pathway_url", "pathway_name", "evidence_code", "species")
  )

  message("  Read ", format(nrow(data), big.mark = ","), " rows")

  # Filter by species if requested (do this BEFORE symbol conversion for efficiency)
  if (species != "all") {
    species_name <- switch(species,
      human = "Homo sapiens",
      mouse = "Mus musculus"
    )
    data <- data[data$species == species_name, ]
    message("  Filtered to ", species, ": ", format(nrow(data), big.mark = ","), " rows")
  }

  # Convert NCBI IDs to official gene symbols
  if (convert_symbols && species != "all") {
    # Get unique NCBI IDs
    unique_ids <- unique(data$ncbi_id)

    # Convert to symbols
    symbol_map <- convert_ncbi_to_symbol(unique_ids, species = species)

    # Map symbols back to data
    data$gene_symbol <- symbol_map[as.character(data$ncbi_id)]

    # Remove rows where symbol couldn't be mapped
    n_before <- nrow(data)
    data <- data[!is.na(data$gene_symbol), ]
    n_removed <- n_before - nrow(data)
    if (n_removed > 0) {
      message("  Removed ", n_removed, " rows with unmapped gene IDs")
    }
  } else {
    # Fallback: extract from PE name (less accurate)
    data$gene_symbol <- sub(" \\[.*\\]$", "", data$pe_name_full)
    if (species == "all" && convert_symbols) {
      message("  Note: Symbol conversion skipped (species='all'). Using PE names.")
    }
  }

  # Reorder columns for clarity
  data <- data[, c("ncbi_id", "pe_id", "gene_symbol", "pe_name_full",
                   "pathway_id", "pathway_url", "pathway_name",
                   "evidence_code", "species")]

  # Report statistics
  n_genes <- length(unique(data$gene_symbol))
  n_pathways <- length(unique(data$pathway_id))
  message("  Unique genes: ", format(n_genes, big.mark = ","))
  message("  Unique pathways: ", format(n_pathways, big.mark = ","))

  return(data)
}

#' Parse ReactomePathwaysRelation.txt
#'
#' Parses the pathway hierarchy file containing parent-child relationships.
#' This file defines the hierarchical structure of Reactome pathways.
#'
#' @param file_path Character. Path to ReactomePathwaysRelation.txt
#' @param species Character. Filter by species: "human", "mouse", or "all"
#'
#' @return A data.frame with columns:
#'   \itemize{
#'     \item parent_id: Parent pathway ID (e.g., R-HSA-1430728)
#'     \item child_id: Child pathway ID
#'     \item species: Species code extracted from pathway ID (HSA or MMU)
#'   }
#'
#' @details
#' The file format is tab-separated with columns: Parent_ID | Child_ID
#'
#' Species is inferred from the pathway ID prefix:
#' - R-HSA-* = Homo sapiens (human)
#' - R-MMU-* = Mus musculus (mouse)
#'
#' @examples
#' \dontrun{
#' # Parse mouse hierarchy
#' mouse_relations <- parse_pathway_relations("ReactomePathwaysRelation.txt", species = "mouse")
#' }
#'
#' @export
parse_pathway_relations <- function(file_path, species = c("human", "mouse", "all")) {
  species <- match.arg(species)

  if (!file.exists(file_path)) {
    stop("File not found: ", file_path)
  }

  message("Parsing pathway relations: ", basename(file_path))

  # Read the tab-separated file (no header)
  data <- utils::read.delim(
    file_path,
    header = FALSE,
    sep = "\t",
    quote = "",
    stringsAsFactors = FALSE,
    col.names = c("parent_id", "child_id")
  )

  message("  Read ", format(nrow(data), big.mark = ","), " relationships")

  # Extract species from pathway ID
  # R-HSA-12345 -> HSA (human)
  # R-MMU-12345 -> MMU (mouse)
  data$species_code <- sub("^R-([A-Z]+)-.*$", "\\1", data$parent_id)

  # Filter by species if requested
  if (species != "all") {
    species_code <- switch(species,
      human = "HSA",
      mouse = "MMU"
    )
    data <- data[data$species_code == species_code, ]
    message("  Filtered to ", species, ": ", format(nrow(data), big.mark = ","), " relationships")
  }

  # Report hierarchy statistics
  n_parents <- length(unique(data$parent_id))
  n_children <- length(unique(data$child_id))
  message("  Unique parent pathways: ", format(n_parents, big.mark = ","))
  message("  Unique child pathways: ", format(n_children, big.mark = ","))

  return(data)
}

#' Extract Pathway Names from PE Mapping
#'
#' Extracts unique pathway ID to name mapping from the PE mapping data.
#' This replaces the need for a separate ReactomePathways.txt file.
#'
#' @param pe_mapping data.frame from parse_pe_mapping()
#'
#' @return A data.frame with columns:
#'   \itemize{
#'     \item pathway_id: Reactome pathway stable ID
#'     \item pathway_name: Human-readable pathway name
#'   }
#'
#' @export
extract_pathway_names <- function(pe_mapping) {
  # Get unique pathway_id -> pathway_name pairs
  unique(pe_mapping[, c("pathway_id", "pathway_name")])
}

#' Load and Parse All Reactome Data
#'
#' Convenience function that downloads (if needed) and parses all required
#' Reactome files for a given species.
#'
#' @param species Character. Species to load: "human" or "mouse"
#' @param cache_dir Character. Cache directory for downloaded files.
#'   If NULL, uses default cache directory.
#' @param force_download Logical. Force re-download of files
#'
#' @return A list with parsed data:
#'   \itemize{
#'     \item pe_mapping: Gene-to-pathway mapping with symbols and pathway names
#'     \item pathway_relations: Parent-child hierarchy
#'     \item pathway_names: Pathway ID to name mapping (extracted from pe_mapping)
#'     \item species: Species loaded
#'     \item version: Reactome version
#'   }
#'
#' @examples
#' \dontrun{
#' # Load mouse Reactome data
#' mouse_data <- load_reactome_data("mouse")
#'
#' # Access the gene mapping
#' head(mouse_data$pe_mapping)
#' }
#'
#' @export
load_reactome_data <- function(species = c("human", "mouse"),
                               cache_dir = NULL,
                               force_download = FALSE) {
  species <- match.arg(species)

  message("\n=== Loading Reactome Data for ", species, " ===\n")

  # Download files if needed
  files <- get_cached_reactome_files(cache_dir)

  if (is.null(files) || force_download) {
    files <- download_reactome_data(cache_dir = cache_dir, force = force_download)
  }


  # Parse each file
  pe_mapping <- parse_pe_mapping(files$pe_mapping, species = species)
  pathway_relations <- parse_pathway_relations(files$pathway_relations, species = species)

  # Extract pathway names from PE mapping (no separate file needed)
  pathway_names <- extract_pathway_names(pe_mapping)

  # Get version info
  version <- get_current_reactome_version()

  result <- list(
    pe_mapping = pe_mapping,
    pathway_relations = pathway_relations,
    pathway_names = pathway_names,
    species = species,
    version = version,
    loaded_at = Sys.time()
  )

  class(result) <- c("reactome_data", class(result))

  message("\n=== Reactome Data Loaded Successfully ===\n")


  return(result)
}

#' Get Unique Genes from PE Mapping
#'
#' Extracts unique gene symbols from the PE mapping data.
#'
#' @param pe_mapping data.frame from parse_pe_mapping()
#'
#' @return Character vector of unique gene symbols
#' @export
get_unique_genes <- function(pe_mapping) {
  unique(pe_mapping$gene_symbol)
}

#' Get Unique Pathways from PE Mapping
#'
#' Extracts unique pathway IDs from the PE mapping data.
#'
#' @param pe_mapping data.frame from parse_pe_mapping()
#'
#' @return Character vector of unique pathway IDs
#' @export
get_unique_pathways <- function(pe_mapping) {
  unique(pe_mapping$pathway_id)
}

#' Find Root Pathways (Super-Pathways)
#'
#' Identifies top-level pathways that have no parents in the hierarchy.
#' These are the "super-pathways" in the 3-tier structure.
#'
#' @param pathway_relations data.frame from parse_pathway_relations()
#'
#' @return Character vector of root pathway IDs
#' @export
find_root_pathways <- function(pathway_relations) {
  # Root pathways appear as parents but never as children
  all_parents <- unique(pathway_relations$parent_id)
  all_children <- unique(pathway_relations$child_id)

  roots <- setdiff(all_parents, all_children)

  message("Found ", length(roots), " root (super) pathways")

  return(roots)
}

#' Find Terminal Pathways (Leaf Pathways)
#'
#' Identifies pathways that have no children in the hierarchy.
#' These are the most specific pathways and are used for gene ratio calculations.
#'
#' @param pathway_relations data.frame from parse_pathway_relations()
#' @param pe_mapping data.frame from parse_pe_mapping() (optional)
#'   If provided, only returns terminal pathways that have genes assigned.
#'
#' @return Character vector of terminal pathway IDs
#' @export
find_terminal_pathways <- function(pathway_relations, pe_mapping = NULL) {
  # Terminal pathways appear as children but never as parents
  all_parents <- unique(pathway_relations$parent_id)
  all_children <- unique(pathway_relations$child_id)

  terminals <- setdiff(all_children, all_parents)

  # Also include any pathways in pe_mapping that don't appear in relations at all
  # (standalone pathways with no hierarchy)
  if (!is.null(pe_mapping)) {
    all_mapped_pathways <- unique(pe_mapping$pathway_id)
    all_in_relations <- unique(c(all_parents, all_children))

    standalone <- setdiff(all_mapped_pathways, all_in_relations)
    terminals <- unique(c(terminals, standalone))

    # Filter to only those with genes
    terminals <- terminals[terminals %in% all_mapped_pathways]
  }

  message("Found ", length(terminals), " terminal (leaf) pathways")

  return(terminals)
}

#' Find Enrichable Pathways (Terminal + Intermediate)
#'
#' Identifies all pathways suitable for enrichment analysis: any pathway that
#' appears as a child in the hierarchy (both leaf and intermediate) plus
#' standalone pathways with gene assignments. Unlike find_terminal_pathways(),
#' this includes intermediate pathways that have both parents AND children.
#'
#' @param pathway_relations data.frame from parse_pathway_relations()
#' @param pe_mapping data.frame from parse_pe_mapping()
#'
#' @return Character vector of enrichable pathway IDs
#' @export
find_enrichable_pathways <- function(pathway_relations, pe_mapping) {
  all_parents <- unique(pathway_relations$parent_id)
  all_children <- unique(pathway_relations$child_id)
  all_mapped_pathways <- unique(pe_mapping$pathway_id)

  # All children includes both terminals AND intermediates
  # Root-only pathways (Tier 1) never appear as children, so they're excluded
  enrichable <- all_children

  # Also include standalone pathways (genes but not in any relation)
  all_in_relations <- unique(c(all_parents, all_children))
  standalone <- setdiff(all_mapped_pathways, all_in_relations)
  enrichable <- unique(c(enrichable, standalone))

  # Filter to only those with gene assignments in pe_mapping
  enrichable <- enrichable[enrichable %in% all_mapped_pathways]

  # Report breakdown
  terminals <- setdiff(all_children, all_parents)
  intermediates_with_genes <- intersect(all_children, all_parents)
  intermediates_with_genes <- intermediates_with_genes[intermediates_with_genes %in% all_mapped_pathways]

  message("Found ", length(enrichable), " enrichable pathways:")
  message("  Terminal (leaf): ", sum(enrichable %in% terminals))
  message("  Intermediate: ", length(intermediates_with_genes))
  message("  Standalone: ", length(standalone))

  return(enrichable)
}

#' Create Gene-to-Pathway Lookup
#'
#' Creates a named list mapping gene symbols to their pathway IDs.
#'
#' @param pe_mapping data.frame from parse_pe_mapping()
#' @param terminal_only Logical. If TRUE, only include terminal pathways
#' @param pathway_relations data.frame from parse_pathway_relations()
#'   Required if terminal_only = TRUE
#'
#' @return Named list: gene symbol -> character vector of pathway IDs
#' @export
create_gene_to_pathway_lookup <- function(pe_mapping,
                                          terminal_only = FALSE,
                                          pathway_relations = NULL) {
  data <- pe_mapping

  if (terminal_only) {
    if (is.null(pathway_relations)) {
      stop("pathway_relations required when terminal_only = TRUE")
    }
    terminal_ids <- find_terminal_pathways(pathway_relations, pe_mapping)
    data <- data[data$pathway_id %in% terminal_ids, ]
  }

  # Split pathway IDs by gene
  split(data$pathway_id, data$gene_symbol) |>
    lapply(unique)
}

#' Create Pathway-to-Gene Lookup (GMT-like structure)
#'
#' Creates a named list mapping pathway IDs to their gene symbols.
#' This is the structure needed for GMT files and enrichment analysis.
#'
#' @param pe_mapping data.frame from parse_pe_mapping()
#' @param terminal_only Logical. If TRUE, only include terminal pathways
#' @param pathway_relations data.frame from parse_pathway_relations()
#'   Required if terminal_only = TRUE
#' @param min_genes Integer. Minimum number of genes per pathway (default: 1)
#'
#' @return Named list: pathway ID -> character vector of gene symbols
#' @export
create_pathway_to_gene_lookup <- function(pe_mapping,
                                          terminal_only = FALSE,
                                          pathway_relations = NULL,
                                          min_genes = 1) {
  data <- pe_mapping

  if (terminal_only) {
    if (is.null(pathway_relations)) {
      stop("pathway_relations required when terminal_only = TRUE")
    }
    terminal_ids <- find_terminal_pathways(pathway_relations, pe_mapping)
    data <- data[data$pathway_id %in% terminal_ids, ]
  }

  # Split gene symbols by pathway
  gene_lists <- split(data$gene_symbol, data$pathway_id) |>
    lapply(unique)

  # Filter by minimum genes
  if (min_genes > 1) {
    gene_counts <- sapply(gene_lists, length)
    gene_lists <- gene_lists[gene_counts >= min_genes]
    message("Filtered to ", length(gene_lists), " pathways with >= ", min_genes, " genes")
  }

  return(gene_lists)
}

#' Print Method for Reactome Data
#'
#' @param x reactome_data object
#' @param ... Additional arguments (ignored)
#' @export
print.reactome_data <- function(x, ...) {
  cat("Reactome Data Summary\n")
  cat("=====================\n")
  cat("Species:", x$species, "\n")
  cat("Version:", x$version, "\n")
  cat("Loaded at:", format(x$loaded_at), "\n")
  cat("\n")
  cat("Gene-Pathway Mapping (from NCBI2Reactome_PE_All_Levels.txt):\n")
  cat("  Rows:", format(nrow(x$pe_mapping), big.mark = ","), "\n")
  cat("  Unique genes:", format(length(unique(x$pe_mapping$gene_symbol)), big.mark = ","), "\n")
  cat("  Unique pathways:", format(length(unique(x$pe_mapping$pathway_id)), big.mark = ","), "\n")
  cat("\n")
  cat("Pathway Hierarchy (from ReactomePathwaysRelation.txt):\n")
  cat("  Relationships:", format(nrow(x$pathway_relations), big.mark = ","), "\n")

  invisible(x)
}
