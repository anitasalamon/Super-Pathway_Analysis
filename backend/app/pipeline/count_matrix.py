"""Parse a user-uploaded raw RNA-seq count matrix (genes x samples).

For private / pre-publication data NCBI has no recomputed counts, so users supply
their own matrix. Real-world matrices are messy: the gene-id column isn't always
first, and extra annotation columns (gene length, biotype, description) sit
between the id and the sample counts. So parsing is a two-step dance:

  1. ``preview_count_matrix`` classifies every column (id candidate / numeric
     sample / text annotation) and guesses the gene-id column, so the UI can let
     the user confirm the gene column and pick which columns are samples.
  2. ``load_count_matrix`` builds the genes x samples integer matrix from the
     confirmed gene column and an explicit list of sample columns.
"""

from __future__ import annotations

import logging
import re
from pathlib import Path

import pandas as pd

logger = logging.getLogger(__name__)

_ENSEMBL_RE = re.compile(r"^ENS[A-Z]*G\d+", re.IGNORECASE)
# A column is treated as numeric (a sample-count candidate) when this fraction of
# its values parse as numbers.
_NUMERIC_FRACTION = 0.7


class CountMatrixError(Exception):
    """Raised when an uploaded count matrix can't be parsed into genes x samples."""


def _read_table(path: Path) -> pd.DataFrame:
    suffix = path.suffix.lower()
    if suffix in (".xlsx", ".xls"):
        return pd.read_excel(path)
    if suffix in (".tsv", ".txt"):
        return pd.read_csv(path, sep="\t")
    if suffix == ".csv":
        return pd.read_csv(path)
    # Unknown extension: sniff CSV then TSV.
    try:
        return pd.read_csv(path)
    except Exception:
        return pd.read_csv(path, sep="\t")


def _is_numeric_column(series: pd.Series) -> bool:
    coerced = pd.to_numeric(series, errors="coerce")
    n = len(series)
    return n > 0 and coerced.notna().sum() / n >= _NUMERIC_FRACTION


def detect_id_type(gene_ids: list[str]) -> str:
    """Classify the gene identifier column as 'ensembl', 'entrez', or 'symbol'."""
    sample = [g for g in gene_ids[:200] if g]
    if not sample:
        return "symbol"
    if sum(1 for g in sample if _ENSEMBL_RE.match(g)) / len(sample) > 0.7:
        return "ensembl"
    if sum(1 for g in sample if g.isdigit()) / len(sample) > 0.7:
        return "entrez"
    return "symbol"


def _strip_ensembl_version(ids: pd.Series) -> pd.Series:
    # ENSG00000123456.7 -> ENSG00000123456 so it maps to unversioned annotation.
    return ids.str.replace(r"\.\d+$", "", regex=True)


def _guess_gene_column(df: pd.DataFrame) -> str:
    """Best guess for the gene-id column: the first non-numeric column, else col 0."""
    for col in df.columns:
        if not _is_numeric_column(df[col]):
            return col
    return df.columns[0]


def preview_count_matrix(file_path: str | Path, gene_col: str | None = None) -> dict:
    """Classify columns so the UI can confirm the gene column and sample columns.

    Returns gene-id column (guessed or the passed one), the id candidates
    (non-numeric columns), numeric sample columns, ignored text-annotation
    columns, gene count, and the detected id type.
    """
    path = Path(file_path)
    df = _read_table(path)
    if df.shape[1] < 3:
        raise CountMatrixError(
            "Count matrix needs a gene-id column plus at least two sample columns."
        )

    numeric_flags = {col: _is_numeric_column(df[col]) for col in df.columns}
    id_candidates = [c for c, num in numeric_flags.items() if not num]

    if gene_col is not None and gene_col not in df.columns:
        raise CountMatrixError(f"Gene column '{gene_col}' not found in the file.")
    chosen = gene_col or (id_candidates[0] if id_candidates else _guess_gene_column(df))

    others = [c for c in df.columns if c != chosen]
    sample_columns = [c for c in others if numeric_flags[c]]
    annotation_columns = [c for c in others if not numeric_flags[c]]

    if len(sample_columns) < 2:
        raise CountMatrixError(
            "Found fewer than two numeric sample columns. Check that the gene-id "
            f"column is '{chosen}' and that sample counts are numeric."
        )

    gene_ids = _strip_ensembl_version(df[chosen].astype(str).str.strip())
    return {
        "gene_col": chosen,
        # Any column may legitimately be the gene id (e.g. an all-numeric Entrez
        # column), so offer the full list with `gene_col` as the smart default.
        "gene_col_candidates": list(df.columns),
        "sample_columns": sample_columns,
        "annotation_columns": annotation_columns,
        "n_genes": int(df[chosen].notna().sum()),
        "id_type": detect_id_type(gene_ids.tolist()),
    }


def load_count_matrix(
    file_path: str | Path, gene_col: str, sample_cols: list[str]
) -> tuple[pd.DataFrame, str]:
    """Build a genes x samples int matrix from a confirmed gene column + sample cols.

    Returns (counts, id_type). Only ``sample_cols`` are read as counts, so stray
    annotation columns are ignored entirely.
    """
    path = Path(file_path)
    df = _read_table(path)
    if gene_col not in df.columns:
        raise CountMatrixError(f"Gene column '{gene_col}' not found in the file.")
    missing = [c for c in sample_cols if c not in df.columns]
    if missing:
        raise CountMatrixError(f"Sample columns not found: {missing[:5]}")
    if len(sample_cols) < 2:
        raise CountMatrixError("Need at least two sample columns to run DESeq2.")

    gene_ids = _strip_ensembl_version(df[gene_col].astype(str).str.strip())

    counts = df[sample_cols].apply(pd.to_numeric, errors="coerce")
    non_numeric = counts.columns[counts.isna().all()].tolist()
    if non_numeric:
        raise CountMatrixError(
            f"These selected sample columns are not numeric: {non_numeric[:5]}"
            f"{'...' if len(non_numeric) > 5 else ''}."
        )
    counts = counts.fillna(0)
    if (counts < 0).any().any():
        raise CountMatrixError("Count matrix contains negative values; expected raw counts.")

    counts.index = pd.Index(gene_ids, name="gene_id")
    counts = counts.astype("int64")
    # Drop blank gene ids, then collapse duplicate ids (sum counts).
    counts = counts[counts.index.to_series().str.strip().ne("").values]
    if not counts.index.is_unique:
        counts = counts.groupby(level=0).sum()

    id_type = detect_id_type(counts.index.tolist())
    logger.info(
        "Loaded count matrix %s: %d genes x %d samples (gene_col=%s, id_type=%s)",
        path.name, counts.shape[0], counts.shape[1], gene_col, id_type,
    )
    return counts, id_type
