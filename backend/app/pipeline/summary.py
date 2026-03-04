"""Aggregate direction-specific enrichment into pathway-level summaries."""

import logging

import numpy as np
import pandas as pd

logger = logging.getLogger(__name__)


def create_pathway_summary(enrichment_df: pd.DataFrame) -> pd.DataFrame:
    """Aggregate up/down enrichment rows into one row per pathway.

    Input columns: group, pathway, super_pathway, sub_pathway, direction,
                   gene_ratio, gene_ratio_signed, n_de_genes, n_pathway_genes,
                   sum_abs_fc, overlapping_genes

    Output columns: group, pathway, super_pathway, sub_pathway,
                    n_de_genes_up, n_de_genes_down, n_de_genes_total,
                    n_pathway_genes, gene_ratio, gene_ratio_up, gene_ratio_down,
                    afc, afc_up, afc_down, agr, pis,
                    up_DE_genes, down_DE_genes, all_DE_genes
    """
    if enrichment_df.empty:
        return pd.DataFrame()

    rows = []

    for (group, pathway), pdf in enrichment_df.groupby(["group", "pathway"]):
        up_rows = pdf[pdf["direction"] == "up"]
        down_rows = pdf[pdf["direction"] == "down"]

        n_de_up = int(up_rows["n_de_genes"].sum()) if not up_rows.empty else 0
        n_de_down = int(down_rows["n_de_genes"].sum()) if not down_rows.empty else 0
        n_de_total = n_de_up + n_de_down
        n_pathway_genes = int(pdf["n_pathway_genes"].max())

        # Gene ratio (net = up - down)
        gene_ratio = pdf["gene_ratio_signed"].sum()

        # Directional gene ratios
        gr_up = n_de_up / n_pathway_genes if n_pathway_genes > 0 else 0.0
        gr_down = -(n_de_down / n_pathway_genes) if n_pathway_genes > 0 else 0.0

        # Average fold change
        sum_fc_up = float(up_rows["sum_abs_fc"].sum()) if not up_rows.empty else 0.0
        sum_fc_down = float(down_rows["sum_abs_fc"].sum()) if not down_rows.empty else 0.0
        sum_fc_total = sum_fc_up + sum_fc_down

        afc = sum_fc_total / n_de_total if n_de_total > 0 else 0.0
        afc_up = sum_fc_up / n_de_up if n_de_up > 0 else np.nan
        afc_down = -(sum_fc_down / n_de_down) if n_de_down > 0 else np.nan

        # Absolute Gene Ratio (AGR)
        agr = gr_up + abs(gr_down)

        # Pathway Impact Score (PIS)
        pis = agr * afc if not np.isnan(afc) and afc > 0 else np.nan

        # Consolidate gene lists
        up_genes = _parse_gene_list(up_rows)
        down_genes = _parse_gene_list(down_rows)
        all_genes = sorted(set(up_genes + down_genes))

        super_pathway = pdf["super_pathway"].iloc[0]
        sub_pathway = pdf["sub_pathway"].iloc[0]

        rows.append({
            "group": group,
            "pathway": pathway,
            "super_pathway": super_pathway,
            "sub_pathway": sub_pathway,
            "n_de_genes_up": n_de_up,
            "n_de_genes_down": n_de_down,
            "n_de_genes_total": n_de_total,
            "n_pathway_genes": n_pathway_genes,
            "gene_ratio": gene_ratio,
            "gene_ratio_up": gr_up,
            "gene_ratio_down": gr_down,
            "afc": afc,
            "afc_up": afc_up,
            "afc_down": afc_down,
            "agr": agr,
            "pis": pis,
            "up_DE_genes": ";".join(up_genes) if up_genes else None,
            "down_DE_genes": ";".join(down_genes) if down_genes else None,
            "all_DE_genes": ";".join(all_genes) if all_genes else None,
        })

    result = pd.DataFrame(rows)
    logger.info("Summary: %d pathways consolidated", len(result))
    return result


def _parse_gene_list(direction_df: pd.DataFrame) -> list[str]:
    """Extract unique gene names from overlapping_genes column."""
    if direction_df.empty:
        return []

    genes = set()
    for gene_str in direction_df["overlapping_genes"].dropna():
        for g in gene_str.split(";"):
            g = g.strip()
            if g:
                genes.add(g)
    return sorted(genes)
