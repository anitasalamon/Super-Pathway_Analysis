#####################################################################
###Library and Data Loading############# - v1.0
# Last edit: 02/26/2026 Unstable
# Author: Vlad Serbulea
#####################################################################
#Edit 02/09/2026 - Began adding functions
#Function list:
# workSpace - Sets working directory and paste directory
# loadRDS - Loads data into Seurat object
#
#
#
#
#####################################################################
#%% Library Prep
library(Seurat)
library(ggplot2)
library(dplyr)
library(MAST)
debug1 = 0

workSpace = function(){
  #Load Paths
  Username = Sys.info()[["user"]]
  setwd(paste0("C:/Users/",Username))
  getwd()
  message("Select the file to load to set the working directory")
  primeDirectory = dirname(file.choose())
  rnaData$datapath <- primeDirectory
  message("Prime directory set to: ", primeDirectory)
  message("Select the file to load to set the paste directory")
  pasteDirectory = dirname(file.choose())
  rnaData$pastepath <- pasteDirectory
  message("Paste directory set to: ", pasteDirectory)
  #return(list(primeDirectory = primeDirectory, pasteDirectory = pasteDirectory))
}


loadRDS <- function(rdsType = "Seurat") {
  # Open file explorer dialog
  setwd(rnaData$datapath)
  filepath = file.choose()

  if (filepath == "") {
    message("No file selected")
    return(NULL)
  }

  if (!file.exists(filepath)) {
    stop("File not found: ", filepath)
  }
  # Load the RDS file based on the specified type
  if (rdsType == "Seurat") {
      message("Loading Seurat object from: ", filepath)
      rnaData$seurat_obj <- readRDS(filepath)
  }  else if (rdsType == "RNata") {
      message("Loading RNata object from: ", filepath)
    rnaData = readRDS(filepath)
  }  else{
    stop("Unsupported rdsType: ", rdsType)
  }


  # Validate it's a Seurat object
  if (!inherits(rnaData$seurat_obj, "Seurat")) {
    stop("Loaded object is not a Seurat object")
  }
  # Use RNata object to store metadata
  rnaData$filename <- basename(filepath)
  message("Specify species for this dataset (e.g., human, mouse, etc.)")
  rnaData$species <- readline("Enter the species name: ")
  

  message("-------------------------------------------")
  message("Seurat object loaded successfully")
  message("Dimensions: ", nrow(rnaData$seurat_obj), " genes x ", ncol(rnaData$seurat_obj), " cells")
  message("Clusters: ", paste(unique(Idents(rnaData$seurat_obj)), collapse = ", "))
  message("-------------------------------------------")
}
