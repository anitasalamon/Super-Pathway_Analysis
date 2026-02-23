# hierarchy_builder.R
# Functions for building 3-tier pathway hierarchy from Reactome data
# Converts Reactome parent-child relations to P1 (super) / C1 (sub) / CAll (terminal) format

#' Find All Ancestors of a Pathway
#'
#' Traverses the hierarchy upward to find all parent pathways.
#'
#' @param pathway_id Character. Reactome pathway ID
#' @param relations data.frame with parent_id and child_id columns
#'
#' @return Character vector of ancestor IDs, ordered from immediate parent to root
#' @keywords internal
find_ancestors <- function(pathway_id, relations) {
  ancestors <- character(0)
  current <- pathway_id

  # Traverse up the hierarchy


  while (TRUE) {
    parent <- relations$parent_id[relations$child_id == current]

    if (length(parent) == 0) {
      # No parent found - we've reached a root
      break
    }

    if (length(parent) > 1) {
      # Multiple parents - take the first one (Reactome can have multiple parents)
      parent <- parent[1]
    }

    if (parent %in% ancestors) {
      # Circular reference protection
      break
    }

    ancestors <- c(ancestors, parent)
    current <- parent
  }

  return(ancestors)
}

#' Get Pathway Name from PE Mapping
#'
#' Looks up pathway name from the PE mapping data.
#'
#' @param pathway_id Character. Reactome pathway ID
#' @param pe_mapping data.frame from parse_pe_mapping()
#'
#' @return Character. Pathway name or NA if not found
#' @keywords internal
get_pathway_name <- function(pathway_id, pe_mapping) {
  idx <- match(pathway_id, pe_mapping$pathway_id)
  if (is.na(idx)) {
    return(NA_character_)
  }
  pe_mapping$pathway_name[idx]
}

#' Build 3-Tier Pathway Hierarchy
#'
#' Converts Reactome's multi-level hierarchy into a simplified 3-tier structure:
#' - P1 (Super-pathway): Top-level root pathway
#' - C1 (Subcategory): Immediate parent of the terminal pathway
#' - CAll (Terminal): The leaf pathway with genes assigned
#'
#' @param reactome_data List from load_reactome_data() containing pe_mapping and pathway_relations
#' @param include_all_levels Logical. If TRUE, also returns full ancestry chain
#'
#' @return A data.frame with columns:
#'   \itemize{
#'     \item P1: Super-pathway Reactome ID
#'     \item P1.Name: Super-pathway name (uppercase)
#'     \item P1.Pathway: Super-pathway name (original case)
#'     \item C1: Subcategory Reactome ID
#'     \item C1.Name: Subcategory name (uppercase)
#'     \item C1.Pathway: Subcategory name (original case)
#'     \item CAll: Terminal pathway Reactome ID
#'     \item CAll.Name: Terminal pathway name (uppercase)
#'     \item CAll.Pathway: Terminal pathway name (original case)
#'   }
#'
#' @details
#' The function handles pathways at different hierarchy depths:
#' - Root pathways (no parents): P1 = C1 = CAll
#' - Direct children of root: P1 = parent, C1 = CAll = self
#' - Deeper pathways: P1 = root ancestor, C1 = immediate parent, CAll = self
#'
#' @examples
#' \dontrun{
#' mouse_data <- load_reactome_data("mouse", cache_dir = "test_cache")
#' hierarchy <- build_pathway_hierarchy(mouse_data)
#' head(hierarchy)
#' }
#'
#' @export
build_pathway_hierarchy <- function(reactome_data, include_all_levels = FALSE,
                                     include_intermediates = TRUE) {

  pe_mapping <- reactome_data$pe_mapping
  relations <- reactome_data$pathway_relations

  message("Building 3-tier pathway hierarchy...")

  # Get pathways to include in hierarchy
  if (include_intermediates) {
    enrichable_pathways <- find_enrichable_pathways(relations, pe_mapping)
    message("  Using enrichable pathways (terminals + intermediates)")
  } else {
    enrichable_pathways <- find_terminal_pathways(relations, pe_mapping)
    message("  Using terminal pathways only")
  }

  # Determine which pathways are leaves vs intermediates
  all_parents_set <- unique(relations$parent_id)
  terminal_set <- enrichable_pathways[!enrichable_pathways %in% all_parents_set]

  # Get pathway name lookup (unique pathway_id -> pathway_name)
  pathway_names <- unique(pe_mapping[, c("pathway_id", "pathway_name")])
  name_lookup <- setNames(pathway_names$pathway_name, pathway_names$pathway_id)

  # Also need names for parent pathways that might not have genes directly
  # These come from the relations file - we need to get names from children
  all_pathway_ids <- unique(c(relations$parent_id, relations$child_id, enrichable_pathways))

  # Build hierarchy for each enrichable pathway
  hierarchy_list <- vector("list", length(enrichable_pathways))

  for (i in seq_along(enrichable_pathways)) {
    pathway_id <- enrichable_pathways[i]
    ancestors <- find_ancestors(pathway_id, relations)

    # Determine P1, C1, CAll based on hierarchy depth
    if (length(ancestors) == 0) {
      # This IS a root pathway (super-pathway with genes)
      p1 <- pathway_id
      c1 <- pathway_id
      call <- pathway_id
    } else if (length(ancestors) == 1) {
      # Direct child of a super-pathway
      p1 <- ancestors[1]
      c1 <- pathway_id
      call <- pathway_id
    } else {
      # Multiple levels - take root as P1, direct child of P1 as C1
      p1 <- ancestors[length(ancestors)]  # Root (furthest ancestor = super-pathway)
      # C1 should be the direct child of P1 (second-to-last in ancestors list)
      # ancestors are ordered: [immediate_parent, ..., P1's_child, P1]
      # So ancestors[length(ancestors) - 1] is the direct child of P1
      c1 <- ancestors[length(ancestors) - 1]  # Direct child of super-pathway
      call <- pathway_id                   # Self
    }

    # Get names
    p1_name <- name_lookup[p1]
    c1_name <- name_lookup[c1]
    call_name <- name_lookup[call]

    # Handle missing names (parent pathways without direct gene assignments)
    if (is.na(p1_name)) p1_name <- p1
    if (is.na(c1_name)) c1_name <- c1
    if (is.na(call_name)) call_name <- call

    hierarchy_list[[i]] <- data.frame(
      P1 = p1,
      P1.Name = toupper(p1_name),
      P1.Pathway = p1_name,
      C1 = c1,
      C1.Name = toupper(c1_name),
      C1.Pathway = c1_name,
      CAll = call,
      CAll.Name = toupper(call_name),
      CAll.Pathway = call_name,
      is_leaf = pathway_id %in% terminal_set,
      stringsAsFactors = FALSE
    )

    if (include_all_levels) {
      hierarchy_list[[i]]$ancestors <- I(list(ancestors))
      hierarchy_list[[i]]$depth <- length(ancestors)
    }
  }

  # Combine into single data frame
  hierarchy <- do.call(rbind, hierarchy_list)

  # Report statistics
  n_super <- length(unique(hierarchy$P1))
  n_sub <- length(unique(hierarchy$C1))
  n_enrichable <- length(unique(hierarchy$CAll))
  n_leaf <- sum(hierarchy$is_leaf)
  n_intermediate <- sum(!hierarchy$is_leaf)

  message("  Super-pathways (Tier 1): ", n_super)
  message("  Sub-pathways (Tier 2): ", n_sub)
  message("  Tier 3 pathways (CAll): ", n_enrichable)
  message("    Leaf: ", n_leaf, ", Intermediate: ", n_intermediate)

  # Add class for custom printing
  class(hierarchy) <- c("pathway_hierarchy", class(hierarchy))

  return(hierarchy)
}

#' Get All Parent Pathway Names
#'
#' Retrieves names for pathways that are parents but may not have genes directly assigned.
#' Uses child pathway information to infer parent names.
#'
#' @param relations data.frame with parent_id and child_id columns
#' @param pe_mapping data.frame from parse_pe_mapping()
#'
#' @return Named character vector: pathway_id -> pathway_name
#' @keywords internal
get_all_pathway_names <- function(relations, pe_mapping) {
  # Start with names from PE mapping
  pe_names <- unique(pe_mapping[, c("pathway_id", "pathway_name")])
  name_lookup <- setNames(pe_names$pathway_name, pe_names$pathway_id)

  # Find parent pathways without names
  all_parents <- unique(relations$parent_id)
  missing_parents <- all_parents[!all_parents %in% names(name_lookup)]

  if (length(missing_parents) > 0) {
    message("  Note: ", length(missing_parents), " parent pathways without direct gene assignments")
    # These will use their ID as the name
    for (p in missing_parents) {
      name_lookup[p] <- p
    }
  }

  return(name_lookup)
}

#' Get Super-Pathways Summary
#'
#' Returns a summary of super-pathways (top-level P1) and their statistics.
#'
#' Note: n_subcategories counts the DIRECT children of the super-pathway,
#' not all intermediate parents of terminal pathways.
#'
#' @param hierarchy data.frame from build_pathway_hierarchy()
#' @param relations data.frame with parent_id and child_id columns (optional)
#'   If provided, gives accurate subcategory counts
#'
#' @return data.frame with super-pathway statistics
#' @export
get_superpathway_summary <- function(hierarchy, relations = NULL) {

  # Count terminal pathways per super-pathway
  pathway_counts <- aggregate(
    CAll ~ P1 + P1.Name + P1.Pathway,
    data = hierarchy,
    FUN = function(x) length(unique(x))
  )
  names(pathway_counts)[4] <- "n_pathways"

  # Count subcategories (direct children of P1)
  if (!is.null(relations)) {
    # Use relations to get accurate direct children count
    super_pathways <- unique(hierarchy$P1)
    subcategory_counts <- sapply(super_pathways, function(p1) {
      sum(relations$parent_id == p1)
    })
    pathway_counts$n_subcategories <- subcategory_counts[pathway_counts$P1]
  } else {
    # Estimate from hierarchy - count unique C1 that are direct children of P1
    # A C1 is a direct child of P1 if C1 != P1 and C1 != CAll (for 2-level pathways)
    subcats <- aggregate(
      C1 ~ P1,
      data = hierarchy[hierarchy$C1 != hierarchy$P1, ],
      FUN = function(x) length(unique(x))
    )
    names(subcats)[2] <- "n_subcategories"
    pathway_counts <- merge(pathway_counts, subcats, by = "P1", all.x = TRUE)
    pathway_counts$n_subcategories[is.na(pathway_counts$n_subcategories)] <- 0
  }

  # Reorder columns and sort
  pathway_counts <- pathway_counts[, c("P1", "P1.Name", "P1.Pathway", "n_subcategories", "n_pathways")]
  pathway_counts <- pathway_counts[order(-pathway_counts$n_pathways), ]

  return(pathway_counts)
}

#' Export Hierarchy to CSV
#'
#' Saves the pathway hierarchy to a CSV file in the same format as
#' the original SuperParentPathwayTable.csv.
#'
#' @param hierarchy data.frame from build_pathway_hierarchy()
#' @param output_path Character. Path to save CSV file
#'
#' @return Invisible path to saved file
#' @export
export_hierarchy_csv <- function(hierarchy, output_path) {
  # Remove extra columns if present
  cols_to_keep <- c("P1", "P1.Name", "P1.Pathway",
                    "C1", "C1.Name", "C1.Pathway",
                    "CAll", "CAll.Name", "CAll.Pathway",
                    "is_leaf")

  # Only include columns that exist (backward compat)
  cols_to_keep <- intersect(cols_to_keep, colnames(hierarchy))
  export_df <- hierarchy[, cols_to_keep]

  utils::write.csv(export_df, output_path, row.names = FALSE)
  message("Saved hierarchy to: ", output_path)

  invisible(output_path)
}

#' Print Method for Pathway Hierarchy
#'
#' @param x pathway_hierarchy object
#' @param ... Additional arguments (ignored)
#' @export
print.pathway_hierarchy <- function(x, ...) {
  cat("Pathway Hierarchy (3-Tier Structure)\n")
  cat("====================================\n")
  cat("Total Tier 3 pathways:", nrow(x), "\n")
  if ("is_leaf" %in% colnames(x)) {
    cat("  Leaf (terminal):", sum(x$is_leaf), "\n")
    cat("  Intermediate:", sum(!x$is_leaf), "\n")
  }
  cat("Super-pathways (Tier 1):", length(unique(x$P1)), "\n")
  cat("Sub-pathways (Tier 2):", length(unique(x$C1)), "\n")
  cat("\n")
  cat("Top 10 Super-pathways:\n")

  # Show top super-pathways by pathway count
  sp_counts <- table(x$P1.Pathway)
  sp_counts <- sort(sp_counts, decreasing = TRUE)
  top_sp <- head(sp_counts, 10)

  for (i in seq_along(top_sp)) {
    cat(sprintf("  %2d. %s (%d pathways)\n", i, names(top_sp)[i], top_sp[i]))
  }

  invisible(x)
}
