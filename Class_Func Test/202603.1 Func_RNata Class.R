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

    initialize = function(
      seurat_obj,
      filename,
      datapath,
      pastepath,
      species = NULL,
      plots = NULL
    ) {
      self$seurat_obj <- seurat_obj
      self$filename <- filename
      self$datapath <- datapath
      self$pastepath <- pastepath
      self$species <- species
      self$plots <- list()
      message("RNata object created: ", filename)
    },
    #Internal function to add plots under a given type category
    add_plot = function(plot_obj, plot_type, plot_name = NULL) {
      if (!inherits(plot_obj, "ggplot")) {
        stop("plot object must be a ggplot object")
      }
      if (!is.character(plot_type) || nchar(plot_type) == 0) {
        stop("plot_type must be a non-empty string")
      }
      #If no name provided, autogenerate
      if (is.null(plot_name)) {
        existing = length(self$plots[[plot_type]])
        plot_name = paste0(plot_type, "_", existing + 1)
      }
      #Initialize the type bucket if none is provided already
      if (is.null(self$plots[[plot_type]])) {
        self$plots[[plot_type]] = list()
      }

      #Method chaining
      self$plots[[plot_type]][[plot_name]] = plot_obj
      invisible(self)
    },
    #Retrieve plots: all, by type, or by type+name
    get_plots = function(plot_type = NULL, plot_name = NULL) {
      if (is.null(plot_type)) {
        return(self$plots)
      }
      if (!plot_type %in% names(self$plots)) {
        stop(
          "No plots found for type: '",
          plot_type,
          "'. Available: ",
          paste(names(self$plots), collapse = ", ")
        )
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
        cat(sprintf(
          "[%s] (%d plots): %s\n",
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
        filename = self$filename,
        datapath = self$datapath,
        pastepath = self$pastepath,
        species = self$species,
        plot_types = names(self$plots),
        plot_counts = plot_counts,
        dimensions = dim(self$seurat_obj),
        n_genes = nrow(self$seurat_obj),
        n_cells = ncol(self$seurat_obj),
        clusters = unique(Idents(self$seurat_obj))
      )
    },
    # Rename clusters using a named vector of old -> new labels
    rename_clusters = function(cluster_labels) {
      if (!is.character(cluster_labels) || is.null(names(cluster_labels))) {
        stop(
          "cluster_labels must be a named character vector e.g. c('0' = 'T cells', '1' = 'B cells')"
        )
      }

      # Store the new labels in metadata
      current_idents <- as.character(Idents(self$seurat_obj))
      new_idents <- ifelse(
        current_idents %in% names(cluster_labels),
        cluster_labels[current_idents],
        current_idents
      ) # Unlabelled clusters keep their original name

      self$seurat_obj[["custom_labels"]] <- new_idents
      message("Cluster labels updated. Use plot_vln() to visualise.")
      invisible(self)
    },

    # VlnPlot using custom labels
    plot_vln = function(
      features,
      plot_name = NULL,
      use_custom_labels = TRUE,
      cluster_order = NULL,
      cols = c("#F3746D", "#19BDC2", "#3EB65E"),
      ...
    ) {
      if (use_custom_labels) {
        if (!"custom_labels" %in% colnames(self$seurat_obj@meta.data)) {
          stop("No custom labels found. Run rename_clusters() first.")
        }
        Idents(self$seurat_obj) <- self$seurat_obj[["custom_labels"]][, 1]
      }

      # Apply custom ordering by setting idents as a factor with specified levels
      if (!is.null(cluster_order)) {
        current_idents <- as.character(Idents(self$seurat_obj))
        Idents(self$seurat_obj) <- factor(
          current_idents,
          levels = cluster_order
        )
      }
      if(length(unique(Idents(self$seurat_obj))) > length(cols)){
        p <- VlnPlot(self$seurat_obj, features = features, ...)
        warning("Not enough colors provided for the number of clusters. Using default colors.")
      } else {
      p <- VlnPlot(self$seurat_obj, features = features,cols = cols, ...)
      }
      if (is.null(plot_name)) {
        plot_name <- paste0("vln_", paste(features, collapse = "_"))
      }

      self$add_plot(p, plot_type = "violin", plot_name = plot_name)
      message("Plot stored as: violin / ", plot_name)
      invisible(p)
    },

    print = function() {
      cat("RNata Object\n")
      cat("-------------------------------------------\n")
      cat("Filename:   ", self$filename, "\n")
      cat("Datapath:   ", self$datapath, "\n")
      cat("Pastepath:  ", self$pastepath, "\n")
      cat(
        "Species:    ",
        ifelse(is.null(self$species), "Unknown", self$species),
        "\n"
      )
      cat(
        "Dimensions: ",
        nrow(self$seurat_obj),
        "genes x",
        ncol(self$seurat_obj),
        "cells\n"
      )
      cat(
        "Clusters:   ",
        paste(unique(Idents(self$seurat_obj)), collapse = ", "),
        "\n"
      )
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
