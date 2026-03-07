#Compilation of plotting functions for Seurat objects
#Implemented plot list:
#1. Exp_DimPlot
#2. SmoothFeatPlot
#

#%% Experimental Smoothed Dimplot
##################################
####Unstable: 02/24/2026 VS#########
##################################
Exp_DimPlot = function(SeurObj = rnaData$seurat_obj,pt_size = 1,text_pt_scale = 5){
  embedplot = Embeddings(SeurObj, "umap") %>% as.data.frame()
  embedplot$cluster = Idents(SeurObj)
  ptsize = pt_size
  strokesize = ptsize*0.25
  plot1 = ggplot(embedplot, aes(x = umap_1, y = umap_2, color = cluster)) +
    geom_point(
      aes(fill = cluster),
      shape = 21, # circle with fill + border
      size = ptsize, # adjust to match your scale
      stroke = strokesize, # border thickness (your screenshot is thick!)
      color = "black" # border color
    ) +
    geom_point(
      aes(fill = cluster),
      shape = 21,
      size = ptsize,
      stroke = 0,
      color = rgb(0, 0, 0, 0) # no border
    ) +
    #scale_fill_manual(values = da.cols) +
    theme_classic(base_size = 10) +
    theme(
      text = element_text(size = text_pt_scale*ptsize),
      legend.title = element_blank(),
      legend.box = element_blank(),
      panel.background = element_rect(fill = "transparent", color = NA),
      plot.background = element_rect(fill = "transparent", color = NA), # no outer plot box
      panel.grid.major = element_blank(),
      panel.grid.minor = element_blank(),
      legend.key.width = unit(0.2, "cm"),
      legend.key.height = unit(0.4, "cm"),
      legend.text = element_blank(),
      axis.line = element_line(size = ptsize/4),     # ← axis thickness
      axis.ticks = element_line(size = ptsize/4),   # optional: thicker ticks
      axis.title = element_blank(),
      plot.margin = margin(0, 0, 0, 0),
      legend.box.spacing = unit(0, "pt")
    )  
    
  rnaData$add_plot(plot1, plot_type = "dimplot")
}

#%% Experimental Smoothed Feature Plot
##################################
####Stable: 01/28/2026 VS#######
##################################
Exp_FeatPlot = function(SeurObj = rnaData$seurat_obj,gene = "",pt_size = 1)
{
  ptsize = pt_size #0.5 for mouse set
  strokesize = ptsize*1.5
  if(gene == ""){
    stop("Gene not specified. Please enter gene")
  }
  
  # Extract UMAP coordinates
  coords = Embeddings(SeurObj, "umap") %>% 
  as.data.frame() %>%
  mutate(cell = rownames(.))
  # Extract expression values
  expr = FetchData(SeurObj, vars = gene) %>%
  mutate(cell = rownames(.))
  # Merge into one data frame
  embedplot = left_join(coords, expr, by = "cell")
  embedplot = embedplot %>% arrange(!!sym(gene))
  # Custom ggplot
  plot1 = ggplot(embedplot, aes(x = umap_1, y = umap_2, color = !!sym(gene))) +
  geom_point(
    aes(fill = gene),
    shape = 21,
    size = ptsize,
    stroke = strokesize,
    color = "black",
    show.legend = FALSE
  ) +
  geom_point(
      #shape = 21,
      size = ptsize,
      stroke = ptsize,
      #color = rgb(0, 0, 0, 0)
  ) + # no border
  scale_colour_gradientn(colours = rev(rainbow(n = 32, start = 0, end = 0.7))) +  theme_minimal() +
  theme_classic(base_size = 10) +
  theme(
    text = element_text(size = 8),
    legend.title = element_blank(),
    legend.box = element_blank(),
    panel.background = element_rect(fill = "transparent", color = NA),
    plot.background = element_rect(fill = "transparent", color = NA), # no outer plot box
    panel.grid.major = element_blank(),
    panel.grid.minor = element_blank(),
    legend.key.width = unit(0.2, "cm"),
    legend.key.height = unit(0.4, "cm"),
    axis.line = element_line(size = ptsize/2),     # ← axis thickness
    axis.ticks = element_line(size = ptsize/2),   # optional: thicker ticks
    axis.title = element_blank(),
    plot.margin = margin(0, 0, 0, 0),
    legend.box.spacing = unit(0, "pt")
  ) +
  labs(x = "UMAP_1", y = "UMAP_2") + coord_cartesian(expand = TRUE)
   
  rnaData$add_plot(plot1,"featplot",gene)
}
##################################