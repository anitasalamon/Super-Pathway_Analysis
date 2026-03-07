#%% Source functions and classes
sourcepath = paste0(dirname(rstudioapi::getActiveDocumentContext()$path),"/")
source(paste0(sourcepath,"202602.1 Func_Loaders.R"))
source(paste0(sourcepath,"202603.1 Func_RNata Class.R"))
source(paste0(sourcepath,"202603.1 Func_Seurat Plots.R"))

#%% Load workSpace function
workSpace()

#%% Load Seurat Object (.rds file) and assign to SeurObj variable
loadRDS()

rnaData$get_summary()

Exp_DimPlot(pt_size = 2)
rnaData$get_plots("dimplot")

gene1 = "TAGLN"
Exp_FeatPlot(gene = gene1)
rnaData$get_plots("featplot",gene1)
rnaData$plots$featplot$SPP1

filename1 = paste0(rnaData$pastepath, "/", Sys.Date(), "_", dimplot$plot_type, ".tiff")
find_cluster_column(rnaData$seurat_obj,cluster_names = c("SMC-F","SMC-C"))
SC_DE_analysis(seurat_obj = rnaData$seurat_obj,cluster1 = "SMC-F",cluster2 = "SMC-C",test.use = "MAST") #Function not added to groups yet

find_cluster_column(rnaData$seurat_obj,cluster_names = c(0,1))
SC_DE_analysis(seurat_obj = rnaData$seurat_obj,cluster1 = 0,cluster2 = 1,test.use = "MAST") #Function not added to groups yet



plotprint(dimplot, resolution = 1200, width = 12, height = 12, units = "cm")

plotprint(dimplot, append = "fullhuman")
