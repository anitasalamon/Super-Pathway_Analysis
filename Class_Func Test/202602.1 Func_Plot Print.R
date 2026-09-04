#####################################################################
###Seurat Analysis Print############# - v1.0
# Last edit: 02/24/2026 Unstable
# Author: Vlad Serbulea
#####################################################################
#Edit 02/24/2026 - Began adding functions
#Function list:
#plotprint - Saves ggplot objects to file with custom naming convention
#
#
#
#
#####################################################################
#%% Library Prep
library(Seurat)
library(ggplot2)
library(dplyr)
debug1 = 0

#Require loading of Seurat object before running any code below. Use LoadData function or load manually with readRDS().


#%%################################
#### Data Visualization commands ##
###################################
#plot1 = dimplot$plot

plotprint = function(plot = rnaData$plots$dimplot$dimplot_1,resolution = 1200, width = 12, height = 12, units = "cm",append = ""){
  plot_expr = deparse(substitute(plot))
  plot_name = tail(strsplit(plot_expr, "\\$")[[1]], 1)
  filename1 = paste0(rnaData$pastepath, "/", Sys.Date(), "_", rnaData$filename, "_", plot_name, append, ".tiff")
  tiff(file=filename1,res = resolution,width = width,height = height, units = units, bg = "transparent") #Plot&Save feature plot allCells
    print(plot)
  dev.off()
    message("Plot saved to: ", filename1)
}

#plotprint(dimplot)