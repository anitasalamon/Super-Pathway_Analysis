#%% Source functions and classes
sourcepath = paste0(dirname(rstudioapi::getActiveDocumentContext()$path),"/")
source(paste0(sourcepath,"202602.1 Func_Loaders.R"))
source(paste0(sourcepath,"202602.1 Func_RNata Class.R"))

#%% Load workSpace function
workSpace()

#%% Load Seurat Object (.rds file) and assign to SeurObj variable
loadRDS()

#%%Generate a Dimension Plot on SeurObj
dimplot = Exp_DimPlot(pt_size = 3) #pt_size
dimplot

filename1 = paste0(rnaData$pastepath, "/", Sys.Date(), "_", dimplot$plot_type, ".tiff")
find_cluster_column(rnaData$seurat_obj,cluster_names = c("SMC-F","SMC-C"))
SC_DE_analysis(seurat_obj = rnaData$seurat_obj,cluster1 = "SMC-F",cluster2 = "SMC-C",test.use = "MAST") #Function not added to groups yet

find_cluster_column(rnaData$seurat_obj,cluster_names = c(0,1))
SC_DE_analysis(seurat_obj = rnaData$seurat_obj,cluster1 = 0,cluster2 = 1,test.use = "MAST") #Function not added to groups yet



plotprint(dimplot, resolution = 1200, width = 12, height = 12, units = "cm")

plotprint(dimplot, append = "fullhuman")
