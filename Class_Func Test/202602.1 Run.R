#%% Source functions and classes
sourcepath = paste0(dirname(rstudioapi::getActiveDocumentContext()$path),"/")
source(paste0(sourcepath,"202602.1 Func_Loaders.R"))
source(paste0(sourcepath,"202603.1 Func_RNata Class.R"))
source(paste0(sourcepath,"202603.1 Func_Seurat Plots.R"))
source(paste0(sourcepath,"202602.1 Func_Plot Print.R"))

#%% Load workSpace function
workSpace()

#%% Load Seurat Object (.rds file) and assign to SeurObj variable
loadRDS()

#Command to retrieve quick information from the rnaData object
rnaData$get_summary()

Exp_DimPlot(pt_size = 2,legend.size = 20,plot_name = "dimplot_1")
rnaData$get_plots("dimplot")
rnaData$plots = NULL #wipe plots to test overwrite function

#Subset
Exp_Subset(cluster_name = c(2,4),dimensions = 5,resolution = 0.4,save=FALSE) #subset by cluster

Exp_Subset(tissue_name = "coronary artery",dimensions = 5, save = TRUE) #subset by tissue and re-run dimensionality reduction on subsetted object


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
Exp_FeatPlot(gene = gene1)
rnaData$get_plots("featplot")
rnaData$plots$featplot$MYH11

rnaData$get_summary()

plotprint(rnaData$plots$featplot$ACTA2)
plotprint(rnaData$plots$dimplot$dimplot_1)

filename1 = paste0(rnaData$pastepath, "/", Sys.Date(), "_", dimplot$plot_type, ".tiff")
find_cluster_column(rnaData$seurat_obj,cluster_names = c("SMC-F","SMC-C"))
SC_DE_analysis(seurat_obj = rnaData$seurat_obj,cluster1 = "SMC-F",cluster2 = "SMC-C",test.use = "MAST") #Function not added to groups yet

find_cluster_column(rnaData$seurat_obj,cluster_names = c(0,1))
SC_DE_analysis(seurat_obj = rnaData$seurat_obj,cluster1 = 0,cluster2 = 1,test.use = "MAST") #Function not added to groups yet



plotprint(dimplot, resolution = 1200, width = 12, height = 12, units = "cm")

plotprint(dimplot, append = "fullhuman")
