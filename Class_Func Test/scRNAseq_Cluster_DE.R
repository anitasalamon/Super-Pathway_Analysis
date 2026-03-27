###################################################################################
###scRNAseq Cluster Pathway Analysis###############################################
#Contains the following functions:
#1. find_cluster_column: Helper function to identify where cluster names are stored in the Seurat object
#2. de_analysis: Updated DE function that automatically detects cluster location and performs DE analysis using Seurat's FindMarkers

if (!require("MAST", quietly = TRUE)) {
  BiocManager::install("MAST")
}

# Helper function to find cluster names across all Seurat slots
find_cluster_column <- function(SeurObj, cluster_names) {
  # 1. Check metadata columns first
  metadata <- SeurObj@meta.data
  for (col in names(metadata)) {
    col_values <- unique(as.character(metadata[[col]]))
    if (all(cluster_names %in% col_values)) {
      return(list(location = "metadata", column = col))
    }
  }

  # 2. Check active.ident (current cell identities)
  ident_values <- unique(as.character(Seurat::Idents(SeurObj)))
  if (all(cluster_names %in% ident_values)) {
    return(list(location = "active.ident", column = NA))
  }

  # 3. Check all assays
  for (assay_name in names(SeurObj@assays)) {
    assay_obj <- SeurObj@assays[[assay_name]]
    # Check if cluster names are in feature names (gene names)
    features <- rownames(assay_obj)
    if (all(cluster_names %in% features)) {
      return(list(location = "assay_features", column = assay_name))
    }
  }

  # 4. Check dimensional reductions (PCA, UMAP, etc.)
  for (dr_name in names(SeurObj@reductions)) {
    dr_obj <- SeurObj@reductions[[dr_name]]
    if (!is.null(dr_obj@misc)) {
      if (all(cluster_names %in% names(dr_obj@misc))) {
        return(list(location = "reduction_misc", column = dr_name))
      }
    }
  }

  # If nothing found, return NULL with message
  warning(
    "No location found containing all cluster names: ",
    paste(cluster_names, collapse = ", "),
    "\n Available metadata columns: ",
    paste(names(metadata), collapse = ", ")
  )
  return(NULL)
}

# Updated DE function
#cluster1 is numerator, cluster2 is denominator
SC_DE_analysis <- function(
  SeurObj = rnaData$seurat_obj,
  species = rnaData$species,
  cluster1,
  cluster2,
  assay = "RNA",
  test.use = "MAST",
  logfc.threshold = 0.25,
  min.pct = 0.3,
  verbose = TRUE
) {
  if(cluster1 == "" || cluster2 == ""){
    stop("Specify clusters to compare.")
  }
  # Find the correct location of clusters
  cluster_info <- find_cluster_column(SeurObj, c(cluster1, cluster2))

  if (is.null(cluster_info)) {
    stop("Could not find cluster names in Seurat object")
  }

  if (verbose) {
    message(
      "Cluster location: ",
      cluster_info$location,
      ifelse(
        is.na(cluster_info$column),
        "",
        paste(" (", cluster_info$column, ")")
      )
    )
  }

  # Set active identity based on location
  if (cluster_info$location == "metadata") {
    Seurat::Idents(SeurObj) <- SeurObj@meta.data[[cluster_info$column]]
  } else if (cluster_info$location == "active.ident") {
    # Already set, no action needed
  }

  # Verify clusters exist
  cells_1 <- names(Seurat::Idents(SeurObj))[
    Seurat::Idents(SeurObj) == cluster1
  ]
  cells_2 <- names(Seurat::Idents(SeurObj))[
    Seurat::Idents(SeurObj) == cluster2
  ]

  if (length(cells_1) == 0 || length(cells_2) == 0) {
    stop("One or both clusters not found or contain no cells")
  }

  if (verbose) {
    message("Cluster '", cluster1, "': ", length(cells_1), " cells")
    message("Cluster '", cluster2, "': ", length(cells_2), " cells")
  }

# Check what layers exist
SeurObj[["RNA"]]@layers

# Check the layer names
names(SeurObj[["RNA"]]@layers)

# See the structure
str(SeurObj[["RNA"]])

#Ensue normalization is done on the correct assay and layer
SeurObj <- Seurat::NormalizeData(SeurObj, assay = assay, verbose = verbose)

  # Run FindMarkers
  de_results <- Seurat::FindMarkers(
    object = SeurObj,
    ident.1 = cluster1,
    ident.2 = cluster2,
    assay = assay,
    test.use = test.use,
    logfc.threshold = logfc.threshold,
    min.pct = min.pct,
    verbose = TRUE
  )

  # Add gene names and significance column
  de_results$gene <- rownames(de_results)
  de_results <- de_results[, c("gene", setdiff(names(de_results), "gene"))]
  de_results$sig <- de_results$p_val_adj < 0.05

  tibble::as_tibble(de_results, rownames = NA)
  message("Writing file...")
  filename = paste0(rnaData$pastepath,"/",Sys.Date(),"_",species,"-",cluster1,"vs",cluster2,"_DE-analysis.xlsx")
  openxlsx::write.xlsx(de_results, filename)
  message(paste0("Written file: ", filename))
}
