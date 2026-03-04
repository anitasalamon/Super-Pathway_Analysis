# reactome_download.R
# Functions for downloading and caching Reactome database files
# Part of the automated SuperPathway Analysis pipeline

#' Get Default Cache Directory for Reactome Data
#'
#' Returns the default directory for caching downloaded Reactome files.
#' Creates the directory if it doesn't exist.
#'
#' @param version Character. Reactome version (e.g., "94") or "current"
#' @return Character. Path to cache directory
#' @export
get_reactome_cache_dir <- function(version = "current") {
  cache_base <- tools::R_user_dir("SuperPathwayAnalysis", "cache")
  cache_dir <- file.path(cache_base, "reactome", version)

  if (!dir.exists(cache_dir)) {
    dir.create(cache_dir, recursive = TRUE)
    message("Created cache directory: ", cache_dir)
  }

  return(cache_dir)
}

#' Get Current Reactome Version
#'
#' Queries the Reactome Content Service API to get the current database version.
#'
#' @return Character. Current Reactome version number (e.g., "94")
#' @export
get_current_reactome_version <- function() {
  url <- "https://reactome.org/ContentService/data/database/version"

  tryCatch({
    response <- readLines(url, warn = FALSE)
    version <- trimws(response[1])
    message("Current Reactome version: ", version)
    return(version)
  }, error = function(e) {
    warning("Could not fetch Reactome version: ", e$message)
    return("unknown")
  })
}

#' Define Reactome File URLs
#'
#' Returns a named list of URLs for required Reactome data files.
#'
#' @return Named list of file URLs
#' @keywords internal
get_reactome_file_urls <- function() {

  base_url <- "https://reactome.org/download/current/"

  list(
    # PE file contains gene symbols AND pathway names/species - primary file
    pe_mapping = paste0(base_url, "NCBI2Reactome_PE_All_Levels.txt"),

    # Pathway hierarchy relationships
    pathway_relations = paste0(base_url, "ReactomePathwaysRelation.txt")
  )
}

#' Download a Single Reactome File
#'
#' Downloads a file from Reactome with progress reporting and caching.
#'
#' @param url Character. URL to download from
#' @param dest_path Character. Local path to save file
#' @param force Logical. Re-download even if file exists
#' @param quiet Logical. Suppress progress messages
#' @return Character. Path to downloaded file (invisible)
#' @keywords internal
download_reactome_file <- function(url, dest_path, force = FALSE, quiet = FALSE) {


  # Check if file already exists


  if (file.exists(dest_path) && !force) {
    if (!quiet) {
      message("Using cached file: ", basename(dest_path))
    }
    return(invisible(dest_path))
  }

  # Create directory if needed
  dest_dir <- dirname(dest_path)
  if (!dir.exists(dest_dir)) {
    dir.create(dest_dir, recursive = TRUE)
  }

  if (!quiet) {
    message("Downloading: ", basename(dest_path), " ...")
  }

  # Download with error handling
  tryCatch({
    # Use curl for better progress and reliability
    if (requireNamespace("curl", quietly = TRUE)) {
      curl::curl_download(url, dest_path, quiet = quiet)
    } else {
      download.file(url, dest_path, mode = "wb", quiet = quiet)
    }

    if (!quiet) {
      file_size <- file.size(dest_path)
      message("  Downloaded: ", format(file_size, big.mark = ","), " bytes")
    }

    return(invisible(dest_path))

  }, error = function(e) {
    if (file.exists(dest_path)) {
      file.remove(dest_path)
    }
    stop("Failed to download ", basename(dest_path), ": ", e$message)
  })
}

#' Download All Required Reactome Files
#'
#' Downloads the core Reactome data files needed for SuperPathway analysis.
#' Files are cached locally to avoid repeated downloads.
#'
#' @param cache_dir Character. Directory to store downloaded files.
#'   If NULL, uses default cache directory.
#' @param version Character. Reactome version - currently only "current" is supported
#'   for direct download. Historical versions require manual download from Zenodo.
#' @param force Logical. Force re-download even if files exist
#' @param quiet Logical. Suppress progress messages
#'
#' @return Named list with paths to downloaded files:
#'   \itemize{
#'     \item pe_mapping: NCBI2Reactome_PE_All_Levels.txt (contains gene symbols)
#'     \item pathway_relations: ReactomePathwaysRelation.txt
#'     \item pathway_names: ReactomePathways.txt
#'   }
#'
#' @examples
#' \dontrun{
#' # Download to default cache
#' files <- download_reactome_data()
#'
#' # Download to custom directory
#' files <- download_reactome_data(cache_dir = "my_data/reactome")
#'
#' # Force re-download
#' files <- download_reactome_data(force = TRUE)
#' }
#'
#' @export
download_reactome_data <- function(cache_dir = NULL,
                                   version = "current",
                                   force = FALSE,
                                   quiet = FALSE) {

  # Set up cache directory

  if (is.null(cache_dir)) {
    cache_dir <- get_reactome_cache_dir(version)
  } else {
    if (!dir.exists(cache_dir)) {
      dir.create(cache_dir, recursive = TRUE)
    }
  }

  # Get URLs
  urls <- get_reactome_file_urls()

  # Define files to download (core files needed for analysis)
  # Note: PE file contains pathway names/species, so ReactomePathways.txt is not needed
  files_to_download <- c(
    "pe_mapping",        # Gene symbols + pathway mapping + pathway names + species
    "pathway_relations"  # Hierarchy
  )

  if (!quiet) {
    message("\n=== Downloading Reactome Data ===")
    message("Cache directory: ", cache_dir)
    message("Version: ", version)

    # Try to get actual version number
    if (version == "current") {
      actual_version <- get_current_reactome_version()
    }
    message("")
  }

  # Download each file
  downloaded_files <- list()

  for (file_key in files_to_download) {
    url <- urls[[file_key]]
    filename <- basename(url)
    dest_path <- file.path(cache_dir, filename)

    download_reactome_file(url, dest_path, force = force, quiet = quiet)
    downloaded_files[[file_key]] <- dest_path
  }

  # Save manifest with download metadata
  pkg_version <- tryCatch(
    as.character(utils::packageVersion("SuperPathwayAnalysis")),
    error = function(e) "dev"
  )

  manifest <- list(
    download_date = Sys.time(),
    version = version,
    actual_version = if (exists("actual_version")) actual_version else version,
    files = downloaded_files,
    r_version = R.version.string,
    package_version = pkg_version
  )

  manifest_path <- file.path(cache_dir, "manifest.rds")
  saveRDS(manifest, manifest_path)

  if (!quiet) {
    message("\n=== Download Complete ===")
    message("Files saved to: ", cache_dir)
    message("")
  }

  # Return file paths
  class(downloaded_files) <- c("reactome_files", class(downloaded_files))
  return(downloaded_files)
}

#' Check if Reactome Data is Cached
#'
#' Checks whether Reactome data files exist in the cache directory.
#'
#' @param cache_dir Character. Cache directory to check.
#'   If NULL, checks default cache directory.
#' @param version Character. Reactome version to check
#'
#' @return Logical. TRUE if all required files are cached
#' @export
is_reactome_cached <- function(cache_dir = NULL, version = "current") {
  if (is.null(cache_dir)) {
    cache_dir <- get_reactome_cache_dir(version)
  }

  required_files <- c(
    "NCBI2Reactome_PE_All_Levels.txt",
    "ReactomePathwaysRelation.txt"
  )

  all(file.exists(file.path(cache_dir, required_files)))
}

#' Get Cached Reactome File Paths
#'
#' Returns paths to cached Reactome files if they exist.
#'
#' @param cache_dir Character. Cache directory. If NULL, uses default.
#' @param version Character. Reactome version
#'
#' @return Named list of file paths, or NULL if not cached
#' @export
get_cached_reactome_files <- function(cache_dir = NULL, version = "current") {
  if (is.null(cache_dir)) {
    cache_dir <- get_reactome_cache_dir(version)
  }

  if (!is_reactome_cached(cache_dir, version)) {
    return(NULL)
  }

  list(
    pe_mapping = file.path(cache_dir, "NCBI2Reactome_PE_All_Levels.txt"),
    pathway_relations = file.path(cache_dir, "ReactomePathwaysRelation.txt")
  )
}

#' Clear Reactome Cache
#'
#' Removes cached Reactome data files.
#'
#' @param version Character. Version to clear, or "all" to clear everything
#' @param cache_dir Character. Base cache directory. If NULL, uses default.
#'
#' @return Invisible NULL
#' @export
clear_reactome_cache <- function(version = "current", cache_dir = NULL) {
  if (is.null(cache_dir)) {
    cache_base <- tools::R_user_dir("SuperPathwayAnalysis", "cache")
    cache_dir <- file.path(cache_base, "reactome")
  }


  if (version == "all") {
    if (dir.exists(cache_dir)) {
      unlink(cache_dir, recursive = TRUE)
      message("Cleared all Reactome cache")
    }
  } else {
    version_dir <- file.path(cache_dir, version)
    if (dir.exists(version_dir)) {
      unlink(version_dir, recursive = TRUE)
      message("Cleared Reactome cache for version: ", version)
    }
  }

  invisible(NULL)
}

#' Print Method for Reactome Files
#'
#' @param x reactome_files object
#' @param ... Additional arguments (ignored)
#' @export
print.reactome_files <- function(x, ...) {
  cat("Reactome Data Files:\n")
  cat("--------------------\n")
  for (name in names(x)) {
    file_path <- x[[name]]
    if (file.exists(file_path)) {
      size <- format(file.size(file_path), big.mark = ",")
      cat(sprintf("  %s: %s (%s bytes)\n", name, basename(file_path), size))
    } else {
      cat(sprintf("  %s: %s (NOT FOUND)\n", name, basename(file_path)))
    }
  }
  invisible(x)
}
