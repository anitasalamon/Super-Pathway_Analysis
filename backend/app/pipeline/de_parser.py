"""Parse uploaded DE results CSV with auto-detection of columns."""

import logging
from pathlib import Path

import numpy as np
import pandas as pd

logger = logging.getLogger(__name__)

GENE_COLUMNS = [
    "gene", "symbol", "gene_symbol", "Gene", "SYMBOL",
    "mgi_symbol", "gene_name", "GENE",
]
FC_COLUMNS = [
    "log2FC", "log2FoldChange", "avg_log2FC", "logFC", "FC", "foldchange",
]
PADJ_COLUMNS = [
    "padj", "p_val_adj", "FDR", "adj.P.Val", "qvalue",
    "p.adjust", "BH", "fdr", "adjusted_pvalue",
]


def _detect_column(df: pd.DataFrame, candidates: list[str]) -> str | None:
    """Find the first matching column name (case-insensitive)."""
    col_map = {c.lower(): c for c in df.columns}
    for candidate in candidates:
        actual = col_map.get(candidate.lower())
        if actual is not None:
            return actual
    return None


def detect_species(genes: list[str]) -> str:
    """Detect species from gene naming convention.

    Human: UPPERCASE (ACTA2, IL6)
    Mouse: Title case (Acta2, Il6)
    """
    sample = genes[:100]
    if not sample:
        return "human"

    upper_count = sum(1 for g in sample if g == g.upper())
    upper_ratio = upper_count / len(sample)

    if upper_ratio > 0.7:
        return "human"
    return "mouse"


def parse_de_file(
    file_path: str | Path,
    padj_thresh: float = 0.05,
    group_name: str | None = None,
) -> pd.DataFrame:
    """Parse a DE results file into standardized format.

    Returns DataFrame with columns: gene, log2FC, padj (optional), group
    """
    path = Path(file_path)
    suffix = path.suffix.lower()

    if suffix in (".csv",):
        df = pd.read_csv(path)
    elif suffix in (".tsv", ".txt"):
        df = pd.read_csv(path, sep="\t")
    elif suffix in (".xlsx", ".xls"):
        df = pd.read_excel(path)
    else:
        # Try CSV first, then TSV
        try:
            df = pd.read_csv(path)
        except Exception:
            df = pd.read_csv(path, sep="\t")

    if df.empty:
        raise ValueError("Uploaded file is empty")

    # Detect gene column
    gene_col = _detect_column(df, GENE_COLUMNS)
    if gene_col is None:
        # Fallback: first string column
        str_cols = df.select_dtypes(include=["object"]).columns
        if len(str_cols) > 0:
            gene_col = str_cols[0]
        else:
            raise ValueError("Could not detect gene column")

    # Detect fold change column
    fc_col = _detect_column(df, FC_COLUMNS)
    if fc_col is None:
        raise ValueError(
            f"Could not detect fold change column. "
            f"Expected one of: {', '.join(FC_COLUMNS)}"
        )

    # Detect p-value column (optional)
    padj_col = _detect_column(df, PADJ_COLUMNS)

    # Build standardized DataFrame
    result = pd.DataFrame()
    result["gene"] = df[gene_col].astype(str).str.strip()
    result["log2FC"] = pd.to_numeric(df[fc_col], errors="coerce")

    # Auto-detect if values are raw FC (not log2) — all positive and some > 2
    fc_values = result["log2FC"].dropna()
    if len(fc_values) > 0 and (fc_values > 0).all() and (fc_values > 2).any():
        logger.info("Detected raw fold change values; converting to log2 scale")
        result["log2FC"] = np.log2(result["log2FC"])

    if padj_col:
        result["padj"] = pd.to_numeric(df[padj_col], errors="coerce")

    # Set group name
    if group_name is None:
        group_name = path.stem
    result["group"] = group_name

    # Remove rows with missing gene or FC
    result = result.dropna(subset=["gene", "log2FC"])
    result = result[result["gene"] != ""]

    # Apply p-value filter if column exists
    if "padj" in result.columns:
        before = len(result)
        result = result[result["padj"].fillna(1.0) < padj_thresh]
        logger.info(
            "P-value filter (< %s): %d -> %d genes",
            padj_thresh, before, len(result),
        )

    # Drop annotation-artifact duplicates: same gene symbol with identical
    # log2FoldChange AND padj almost certainly comes from a left-join in the
    # upstream DE pipeline mapping one gene to multiple Ensembl/Entrez IDs.
    # Genuine multi-transcript DE results would have at least one differing
    # statistic, so we deduplicate only on exact triplet matches.
    dedup_cols = ["gene", "log2FC"] + (["padj"] if "padj" in result.columns else [])
    before_dedup = len(result)
    result = result.drop_duplicates(subset=dedup_cols, keep="first")
    n_dropped = before_dedup - len(result)
    if n_dropped > 0:
        logger.info(
            "Removed %d duplicate gene rows (identical symbol + log2FC + padj): %d -> %d",
            n_dropped, before_dedup, len(result),
        )

    result = result.reset_index(drop=True)
    logger.info(
        "Parsed %d DE genes from %s (group: %s)",
        len(result), path.name, group_name,
    )
    return result
