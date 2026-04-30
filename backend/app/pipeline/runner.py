"""Pipeline orchestrator — ties all analysis steps together."""

import logging
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd

from app.pipeline.de_parser import detect_species, parse_de_file
from app.pipeline.enrichment import calculate_pathway_enrichment
from app.pipeline.filters import quality_gate, stage2_filter
from app.pipeline.reactome_loader import load_gmt, load_hierarchy
from app.pipeline.summary import create_pathway_summary

logger = logging.getLogger(__name__)


class ProgressCallback:
    """Simple callback to report analysis progress."""

    def __init__(self):
        self.pct = 0
        self.message = ""

    def update(self, pct: int, message: str):
        self.pct = pct
        self.message = message
        logger.info("Progress %d%%: %s", pct, message)


def run_pipeline(
    file_path: str,
    species: str,
    reactome_ver: str,
    padj_thresh: float = 0.05,
    group_name: str | None = None,
    progress: ProgressCallback | None = None,
) -> dict[str, Any]:
    """Run the full analysis pipeline on a single DE file.

    Returns a dict with all results suitable for JSON serialization.
    """
    if progress is None:
        progress = ProgressCallback()

    # Step 1: Parse DE file
    progress.update(10, "Parsing DE results file")
    de_genes = parse_de_file(file_path, padj_thresh=padj_thresh, group_name=group_name)

    if de_genes.empty:
        raise ValueError("No differentially expressed genes found after filtering")

    n_up = int((de_genes["log2FC"] > 0).sum())
    n_down = int((de_genes["log2FC"] < 0).sum())

    # Validate species
    detected = detect_species(de_genes["gene"].tolist())
    species_mismatch = detected != species

    # Step 2: Load Reactome data
    progress.update(30, f"Loading Reactome {reactome_ver} for {species}")
    hierarchy = load_hierarchy(species, reactome_ver)
    gmt = load_gmt(species, reactome_ver)

    # Step 3: Calculate enrichment
    progress.update(50, "Calculating pathway enrichment")
    enrichment_df = calculate_pathway_enrichment(de_genes, gmt, hierarchy)

    if enrichment_df.empty:
        raise ValueError("No pathway enrichment found. Check species/gene ID format.")

    # Step 4: Create pathway summary
    progress.update(70, "Creating pathway summary")
    summary_df = create_pathway_summary(enrichment_df)

    # Step 5: Apply quality gate (Stage 1)
    progress.update(80, "Applying quality gate (Stage 1)")
    filtered_df = quality_gate(summary_df)

    # Step 6: Apply Stage 2 filter (default thresholds)
    progress.update(90, "Applying enrichment filter (Stage 2)")
    stage2_df = stage2_filter(filtered_df)

    progress.update(100, "Analysis complete")

    # Build results
    return _build_results(
        de_genes=de_genes,
        enrichment_df=enrichment_df,
        summary_all=summary_df,
        summary_filtered=filtered_df,
        summary_stage2=stage2_df,
        hierarchy=hierarchy,
        n_up=n_up,
        n_down=n_down,
        species=species,
        species_mismatch=species_mismatch,
        reactome_ver=reactome_ver,
        padj_thresh=padj_thresh,
    )


def _build_results(
    de_genes: pd.DataFrame,
    enrichment_df: pd.DataFrame,
    summary_all: pd.DataFrame,
    summary_filtered: pd.DataFrame,
    summary_stage2: pd.DataFrame,
    hierarchy: pd.DataFrame,
    n_up: int,
    n_down: int,
    species: str,
    species_mismatch: bool,
    reactome_ver: str,
    padj_thresh: float,
) -> dict[str, Any]:
    """Convert DataFrames to JSON-serializable results dict."""

    def df_to_records(df: pd.DataFrame) -> list[dict]:
        """Convert DataFrame to list of dicts, handling NaN."""
        return df.replace({np.nan: None}).to_dict(orient="records")

    # Persist a slim copy of the parsed DE genes so cross-compare features
    # (which need per-gene log2FC across two groups) can reach them later
    # without having to re-parse the now-deleted upload.
    de_slim_cols = [c for c in ["gene", "log2FC", "padj"] if c in de_genes.columns]

    return {
        "summary": {
            "species": species,
            "species_mismatch": species_mismatch,
            "reactome_ver": reactome_ver,
            "padj_thresh": padj_thresh,
            "n_input_genes_up": n_up,
            "n_input_genes_down": n_down,
            "n_input_genes_total": n_up + n_down,
            "n_pathways_tested": len(summary_all),
            "n_pathways_quality_gate": len(summary_filtered),
            "n_pathways_stage2": len(summary_stage2),
        },
        "enrichment_raw": df_to_records(enrichment_df),
        "summary_all": df_to_records(summary_all),
        "summary_filtered": df_to_records(summary_filtered),
        "summary_stage2": df_to_records(summary_stage2),
        "hierarchy": df_to_records(hierarchy),
        "de_genes": df_to_records(de_genes[de_slim_cols]),
    }
