#%% Source functions and classes
sourcepath = paste0(dirname(rstudioapi::getActiveDocumentContext()$path),"/")
source(paste0(sourcepath,"202602.1 Func_Loaders.R"))
source(paste0(sourcepath,"202603.1 Func_RNata Class.R"))
source(paste0(sourcepath,"202603.1 Func_Seurat Plots.R"))
source(paste0(sourcepath,"202602.1 Func_Plot Print.R"))
source(paste0(sourcepath,"202603.1 Func_Subset.R"))
#%% Load workSpace function
workSpace()

#%% Load Seurat Object (.rds file) and assign to SeurObj variable
#loadRDS() takes an optional argument to specify the type of RDS file being loaded. By default, it is set to "Seurat". If you want to load a different type of RDS file, such as "RNata", you can call the function with the appropriate argument like this: loadRDS(rdsType = "RNata"). This will allow the function to handle the loading process based on the specified type.
loadRDS()

########################################################################

#Command to retrieve quick information from the rnaData object
rnaData$get_summary()

Exp_DimPlot(pt_size = 2,legend.size = 20,plot_name = "dimplot_1")
rnaData$get_plots("dimplot")
rnaData$plots = NULL #wipe plots to test overwrite function

#Subset
Exp_Subset(cluster_name = c(2,4),dimensions = 5,resolution = 0.4,save=FALSE) #subset by cluster
Exp_Subset(cluster_name = c(0:4),dimensions = 10,resolution = 0.09,save=FALSE) #subset by cluster
Exp_Subset(cluster_name = c(0,1,2,3,5,6,9,10,11,12,17,19,21,23,26,28,29,13,14),dimensions = 20,resolution = 0.5,save=FALSE) #subset by cluster

Exp_Subset(tissue_name = "coronary artery",dimensions = 5, save = TRUE) #subset by tissue and re-run dimensionality reduction on subsetted object
Exp_Subset(tissue_name = "coronary artery",dimensions = 15,resolution = 0.5, save = TRUE) #subset by tissue and re-run dimensionality reduction on subsetted object

Exp_DimPlot(pt_size = 4, legend.size = 20, plot_name = "dimplot_2")
rnaData$get_plots("dimplot")

gene1 = "COL1A1"
gene1 = "COL1A2"
gene1 = "MYH11"
gene1 = "ACTA2"
gene1 = "LDHA"
gene1 = "SPP1"
gene1 = "TNC"
gene1 = "PRG4"
gene1 = "TAGLN"
gene1 = "TNFRSF11B"
gene1 = "TCF21"
gene1 = "CD68"
gene1 = "PECAM1"
gene1 = "FN1"
gene1 = "LGALS3"
gene1 = "ITGB3"
gene1 = "TIMP1"
gene1 = "FBLN1"
gene1 = "ACTB"
gene1 = "LOX"
gene1 = "PDGFRB"
gene1 = "PDGFRA"
gene1 = "IL6R"
gene1 = "Cxcl1"
gene1 = "Pdgfra"
gene1 = "eyfp"

Exp_FeatPlot(gene = gene1)
rnaData$get_plots("featplot")
rnaData$plots$featplot$PDGFRA
rnaData$plot_vln(
  features = gene1,
  use_custom_labels = FALSE
)
rnaData$plots$violin$vln_Pdgfra


rnaData$get_summary()

plotprint(rnaData$plots$featplot$FBLN1)
plotprint(rnaData$plots$dimplot$dimplot_1)

filename1 = paste0(rnaData$pastepath, "/", Sys.Date(), "_", dimplot$plot_type, ".tiff")
find_cluster_column(rnaData$seurat_obj,cluster_names = c("SMC-F","SMC-C"))
SC_DE_analysis(SeurObj = rnaData$seurat_obj,cluster1 = "SMC-F",cluster2 = "SMC-C",test.use = "MAST") #Function not added to groups yet


#Test DE analysis between clusters
find_cluster_column(rnaData$seurat_obj,cluster_names = c(0,1))
SC_DE_analysis(SeurObj = rnaData$seurat_obj,cluster1 = 0,cluster2 = 2,test.use = "MAST") #Function not added to groups yet



plotprint(dimplot, resolution = 1200, width = 12, height = 12, units = "cm")

plotprint(dimplot, append = "fullhuman")
