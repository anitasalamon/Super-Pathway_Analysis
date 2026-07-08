"""3-stage filtering pipeline for pathway results."""

import logging

import numpy as np
import pandas as pd

logger = logging.getLogger(__name__)


def quality_gate(summary_df: pd.DataFrame) -> pd.DataFrame:
    """Stage 1: Non-adjustable quality gate.

    Fixed criteria:
        - n_pathway_genes >= 10
        - n_de_genes_total >= 2
    """
    if summary_df.empty:
        return summary_df

    before = len(summary_df)
    filtered = summary_df[
        (summary_df["n_pathway_genes"] >= 10)
        & (summary_df["n_de_genes_total"] >= 2)
    ].copy()

    logger.info("Stage 1 (quality gate): %d -> %d pathways", before, len(filtered))
    return filtered.reset_index(drop=True)


def stage2_filter(
    summary_df: pd.DataFrame,
    agr_threshold: float = 0.2,
    afc_threshold: float = 0.5,
    max_pathway_size: int | None = None,
) -> pd.DataFrame:
    """Stage 2: User-adjustable enrichment cutoffs.

    Criteria:
        - agr >= agr_threshold
        - afc >= afc_threshold (if afc column has values)
        - n_pathway_genes <= max_pathway_size (if specified)
    """
    if summary_df.empty:
        return summary_df

    before = len(summary_df)
    mask = summary_df["agr"] >= agr_threshold

    if "afc" in summary_df.columns:
        afc_mask = summary_df["afc"].isna() | (summary_df["afc"] >= afc_threshold)
        mask = mask & afc_mask

    if max_pathway_size is not None:
        mask = mask & (summary_df["n_pathway_genes"] <= max_pathway_size)

    filtered = summary_df[mask].copy()
    logger.info(
        "Stage 2 (AGR>=%.2f, AFC>=%.2f): %d -> %d pathways",
        agr_threshold, afc_threshold, before, len(filtered),
    )
    return filtered.reset_index(drop=True)


def stage3_filter(
    summary_df: pd.DataFrame,
    percentile: float = 75.0,
    metric: str = "agr",
) -> pd.DataFrame:
    """Stage 3: Percentile-based filtering.

    Keep pathways at or above the Nth percentile of the specified metric.
    """
    if summary_df.empty:
        return summary_df

    if metric not in summary_df.columns:
        logger.warning("Metric '%s' not found, skipping Stage 3", metric)
        return summary_df

    values = summary_df[metric].dropna()
    if values.empty:
        return summary_df

    before = len(summary_df)
    threshold = np.percentile(values, percentile)
    filtered = summary_df[
        summary_df[metric].isna() | (summary_df[metric] >= threshold)
    ].copy()

    logger.info(
        "Stage 3 (%s >= %.0fth pctl = %.4f): %d -> %d pathways",
        metric, percentile, threshold, before, len(filtered),
    )
    return filtered.reset_index(drop=True)
