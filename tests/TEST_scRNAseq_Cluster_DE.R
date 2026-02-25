#Test for scRNAseq_Cluster_DE functions


clusternames = c(2,0)
find_cluster_column(SeurObj,clusternames)

SC_DE_analysis(SeurObj,species = "human",cluster1 = 2,cluster2 = 0)
