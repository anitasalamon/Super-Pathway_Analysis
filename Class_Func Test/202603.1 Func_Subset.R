#Functions to subset Seurat objects within Rnata class object

#%% Source functions and classes
Exp_Subset = function(
  SeurObj = rnaData$seurat_obj,
  cluster_name = NULL,
  tissue_name = NULL,
  condition_name = NULL,dimensions = 20,resolution = 0.1,save=FALSE
  ) {
    j=0
  #Test to ensure cluster names are present in the Seurat object
  if (!is.null(cluster_name)) {
    for (i in 1:length(cluster_name)) {
      if (!cluster_name[i] %in% Idents(SeurObj)) {
        message("Cluster name '", cluster_name, "' not found in RNAta object.")
        j = j + 1
      }
    }
  }
  else {
    message("No cluster names provided for subsetting. Skipping cluster subsetting step.")
  }
  message(paste0(
    "Available clusters: ",
    paste(unique(Idents(SeurObj)), collapse = ", ")
  ))
  if (j > 0) {
    stop(
      "One or more cluster names not found in Seurat object. Please check cluster names and try again."
    )
  }
  if (!is.null(cluster_name)) {
    SeurObj = subset(SeurObj, idents = cluster_name)
  }
  if (!is.null(tissue_name)) {
    SeurObj = subset(SeurObj, subset = tissue == tissue_name)
  }

  #Normalize and re-run dimensionality reduction on subsetted object
  SeurObj = NormalizeData(SeurObj)
  SeurObj = FindVariableFeatures(SeurObj)
  SeurObj = ScaleData(SeurObj)
  SeurObj = RunPCA(SeurObj)
  SeurObj = FindNeighbors(SeurObj, dims = 1:dimensions)
  SeurObj = FindClusters(SeurObj, resolution = resolution)
  SeurObj = RunUMAP(SeurObj, dims = 1:dimensions)
  #Store subsetted Seurat object back in rnaData object
  rnaData$seurat_obj = SeurObj
  #Option to save subsetted Seurat object as .rds file with informative filename
  if(save==TRUE){
  saveRDS(
    object = SeurObj,
    file = paste0(
      Sys.Date(),
      "_",
      rnaData$species,"_",
      tissue_name,"_",
      paste(cluster_name, collapse = "-"),
      ".rds"
    )
  ) #saved work
  }
}