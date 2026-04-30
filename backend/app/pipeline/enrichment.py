"""Calculate pathway enrichment — gene ratio for each pathway-direction pair."""

import logging

import pandas as pd

logger = logging.getLogger(__name__)


def calculate_pathway_enrichment(
    de_genes: pd.DataFrame,
    gmt: dict[str, list[str]],
    hierarchy: pd.DataFrame,
) -> pd.DataFrame:
    """Calculate enrichment for each pathway in each direction (up/down).

    Args:
        de_genes: DataFrame with columns [gene, log2FC, group]
        gmt: dict of pathway_name -> [gene_symbols]
        hierarchy: DataFrame with P1.Name, C1.Name, CAll.Name columns

    Returns:
        DataFrame with one row per pathway-direction combination:
            group, pathway, super_pathway, sub_pathway, direction,
            gene_ratio, gene_ratio_signed, n_de_genes, n_pathway_genes,
            sum_abs_fc, overlapping_genes
    """
    # Build pathway -> super/sub mapping from hierarchy.
    # The KEY is uppercased so the GMT lookup is case-insensitive, but the
    # VALUES preserve Reactome's original casing (e.g. "Signal Transduction",
    # not "SIGNAL TRANSDUCTION") so display strings stay legible.
    pathway_map = {}
    for _, row in hierarchy.iterrows():
        call_name = row.get("CAll.Name") or row.get("CAll_Name") or ""
        p1_name = row.get("P1.Name") or row.get("P1_Name") or ""
        c1_name = row.get("C1.Name") or row.get("C1_Name") or ""
        if call_name:
            pathway_map[call_name.upper()] = {
                "super_pathway": p1_name or "",
                "sub_pathway": c1_name or "",
            }

    # Split DE genes by direction
    up_genes = de_genes[de_genes["log2FC"] > 0].copy()
    down_genes = de_genes[de_genes["log2FC"] < 0].copy()

    group_name = de_genes["group"].iloc[0] if len(de_genes) > 0 else "unknown"

    results = []

    for pathway_name, pathway_genes in gmt.items():
        pathway_key = pathway_name.upper()
        mapping = pathway_map.get(pathway_key, {})
        super_pathway = mapping.get("super_pathway", "")
        sub_pathway = mapping.get("sub_pathway", "")
        n_pathway_genes = len(pathway_genes)
        pathway_genes_upper = {g.upper() for g in pathway_genes}

        for direction, dir_genes in [("up", up_genes), ("down", down_genes)]:
            if dir_genes.empty:
                continue

            de_gene_set = {g.upper() for g in dir_genes["gene"]}
            overlap = de_gene_set & pathway_genes_upper

            if not overlap:
                continue

            n_de = len(overlap)
            gene_ratio = n_de / n_pathway_genes

            # Get the actual gene names and their FC values
            overlap_genes_mask = dir_genes["gene"].str.upper().isin(overlap)
            matched = dir_genes[overlap_genes_mask]
            sum_abs_fc = matched["log2FC"].abs().sum()
            overlapping_gene_list = matched["gene"].tolist()

            results.append({
                "group": group_name,
                "pathway": pathway_name,
                "super_pathway": super_pathway,
                "sub_pathway": sub_pathway,
                "direction": direction,
                "gene_ratio": gene_ratio,
                "gene_ratio_signed": gene_ratio if direction == "up" else -gene_ratio,
                "n_de_genes": n_de,
                "n_pathway_genes": n_pathway_genes,
                "sum_abs_fc": sum_abs_fc,
                "overlapping_genes": ";".join(overlapping_gene_list),
            })

    if not results:
        logger.warning("No pathway enrichment found for group %s", group_name)
        return pd.DataFrame()

    result_df = pd.DataFrame(results)
    logger.info(
        "Enrichment: %d pathway-direction pairs for group %s",
        len(result_df), group_name,
    )
    return result_df
