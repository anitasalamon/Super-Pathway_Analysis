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
    plots = list(),

    initialize = function(seurat_obj, filename, datapath, pastepath, species = NULL, plots = NULL) {
      self$seurat_obj <- seurat_obj
      self$filename <- filename
      self$datapath <- datapath
      self$pastepath <- pastepath
      self$species <- species
      self$plots <- list()
      message("RNata object created: ", filename)
    },
    #Internal function to add plots under a given type category
    add_plot = function(plot_obj, plot_type, plot_name = NULL)
    {
      if(!inherits(plot_obj,"ggplot")){
        stop("plot object must be a ggplot object")
      }
      if(!is.character(plot_type) || nchar(plot_type) == 0){
        stop("plot_type must be a non-empty string")  
      }
      #If no name provided, autogenerate
      if(is.null(plot_name)){
        existing = length(self$plots[[plot_type]])
        plot_name = paste0(plot_type,"_",existing + 1)
      }
      #Initialize the type bucket if none is provided already
      if(is.null(self$plots[[plot_type]])){
        self$plots[[plot_type]] = list()
      }

      #Method chaining
      self$plots[[plot_type]][[plot_name]] = plot_obj
      invisible(self)
    },
    #Retrieve plots: all, by type, or by type+name
    get_plots = function(plot_type = NULL, plot_name = NULL){
      if(is.null(plot_type)){
        return(self$plots)
      }
      if(!plot_type %in% names(self$plots)){
         stop("No plots found for type: '", plot_type, "'. Available: ",
             paste(names(self$plots), collapse = ", "))
      }
      if (is.null(plot_name)) {
        return(self$plots[[plot_type]])
      }
      if (!plot_name %in% names(self$plots[[plot_type]])) {
        stop("No plot named '", plot_name, "' under type '", plot_type, "'")
      }
      self$plots[[plot_type]][[plot_name]]
    },
  # Summary of stored plots by type
    list_plots = function() {
      if (length(self$plots) == 0) {
        message("No plots stored.")
        return(invisible(NULL))
      }
      for (type in names(self$plots)) {
        cat(sprintf("[%s] (%d plots): %s\n",
          type,
          length(self$plots[[type]]),
          paste(names(self$plots[[type]]), collapse = ", ")
        ))
      }
    },
    #Function to return a summary of what is in the class object
    get_summary = function() {
      if (is.null(self$seurat_obj)) {
        return("No Seurat object loaded")
      }
      plot_counts <- sapply(self$plots, length)
      list(
        filename    = self$filename,
        datapath    = self$datapath,
        pastepath   = self$pastepath,
        species     = self$species,
        plot_types  = names(self$plots),
        plot_counts = plot_counts,
        dimensions  = dim(self$seurat_obj),
        n_genes     = nrow(self$seurat_obj),
        n_cells     = ncol(self$seurat_obj),
        clusters    = unique(Idents(self$seurat_obj))
      )
    },
    
    print = function() {
      cat("RNata Object\n")
      cat("-------------------------------------------\n")
      cat("Filename:   ", self$filename, "\n")
      cat("Datapath:   ", self$datapath, "\n")
      cat("Pastepath:  ", self$pastepath, "\n")
      cat("Species:    ", ifelse(is.null(self$species), "Unknown", self$species), "\n")
      cat("Dimensions: ", nrow(self$seurat_obj), "genes x", ncol(self$seurat_obj), "cells\n")
      cat("Clusters:   ", paste(unique(Idents(self$seurat_obj)), collapse = ", "), "\n")
      cat("Plots:      ")
      if (length(self$plots) == 0) {
        cat("none\n")
      } else {
        cat(paste(names(self$plots), collapse = ", "), "\n")
      }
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
