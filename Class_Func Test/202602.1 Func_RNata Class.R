#Generate RNata class

library(R6)

RNata <- R6::R6Class(
  "RNata",
  public = list(
    seurat_obj = NULL,
    filename = NULL,
    datapath = NULL,
    pastepath = NULL,
    species = NULL,
    plots = NULL,

    initialize = function(seurat_obj, filename, datapath, pastepath, species = NULL, plots = NULL) {
      self$seurat_obj <- seurat_obj
      self$filename <- filename
      self$datapath <- datapath
      self$pastepath <- pastepath
      self$species <- species
      self$plots <- plots
      message("RNata object created: ", filename)
    },
    
    get_summary = function() {
      if (is.null(self$seurat_obj)) {
        return("No Seurat object loaded")
      }
      
      list(
        filename = self$filename,
        datapath = self$datapath,
        pastepath = self$pastepath,
        species = self$species,
        plots = count(self$plots),
        dimensions = dim(self$seurat_obj),
        n_genes = nrow(self$seurat_obj),
        n_cells = ncol(self$seurat_obj),
        clusters = unique(Idents(self$seurat_obj))
      )
    },
    
    print = function() {
      cat("RNata Object\n")
      cat("-------------------------------------------\n")
      cat("Filename: ", self$filename, "\n")
      cat("Datapath: ", self$datapath, "\n")
      cat("Pastepath: ", self$pastepath, "\n")
      cat("Species: ", ifelse(is.null(self$species), "Unknown", self$species), "\n")
      cat("Dimensions: ", nrow(self$seurat_obj), " genes x ", ncol(self$seurat_obj), " cells\n")
      cat("Clusters: ", paste(unique(Idents(self$seurat_obj)), collapse = ", "), "\n")
      cat("-------------------------------------------\n")
    }
  )
)

# Create new RNata object
rnaData <- RNata$new(
  seurat_obj = NULL,
  filename = "",
  datapath = "",
  pastepath = "",
  species = "",
  plots = NULL
)
