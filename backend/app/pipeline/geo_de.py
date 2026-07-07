"""Differential expression on GEO count matrices via pydeseq2 (DESeq2-equivalent).

Produces exactly the ``gene / log2FC / padj`` table the rest of the Super-Pathway
pipeline already consumes, so a GEO import rejoins the normal flow at
``parse_de_file`` / ``run_pipeline`` with no downstream changes.

Direction convention: positive log2FC = up in the *case* group relative to *control*.
"""

from __future__ import annotations

import logging

import numpy as np
import pandas as pd

logger = logging.getLogger(__name__)

# Genes below this summed raw count across the selected samples carry no usable
# signal and only slow dispersion estimation; DESeq2's own vignette pre-filters
# similarly before fitting.
_MIN_TOTAL_COUNT = 10


class DEComputationError(Exception):
    """Raised when a DE comparison cannot be computed (bad groups, missing dep)."""


def _require_pydeseq2():
    try:
        from pydeseq2.dds import DeseqDataSet
        from pydeseq2.default_inference import DefaultInference
        from pydeseq2.ds import DeseqStats
    except ImportError as exc:  # pragma: no cover - exercised only without the dep
        raise DEComputationError(
            "pydeseq2 is required for GEO differential expression but is not installed. "
            "Add 'pydeseq2' to the backend environment."
        ) from exc
    return DeseqDataSet, DefaultInference, DeseqStats


def run_deseq2(
    counts: pd.DataFrame,
    case_samples: list[str],
    control_samples: list[str],
    annotation: pd.DataFrame,
    *,
    covariates: pd.DataFrame | None = None,
    n_cpus: int = 1,
) -> pd.DataFrame:
    """Run a two-group DESeq2 comparison on a GEO count matrix (Entrez-indexed).

    Parameters
    ----------
    counts : genes (Entrez GeneID index) x GSM-sample columns, raw integer counts.
    case_samples, control_samples : GSM ids defining the two groups.
    annotation : GeneID(str) index -> ``Symbol`` column, for Entrez->symbol mapping.
    covariates : optional sample (index) x covariate-name DataFrame of categorical
        labels to adjust for; design becomes ``~ cov1 + cov2 + condition``.

    Returns
    -------
    DataFrame with columns ``gene`` (symbol), ``log2FC``, ``padj`` — one row per
    gene, positive log2FC meaning higher expression in the case group.
    """
    res = _deseq2_core(counts, case_samples, control_samples, covariates=covariates, n_cpus=n_cpus)
    return _standardize(res, symbol_map=annotation["Symbol"].to_dict())


def run_deseq2_matrix(
    counts: pd.DataFrame,
    case_samples: list[str],
    control_samples: list[str],
    *,
    symbol_map: dict[str, str] | None = None,
    covariates: pd.DataFrame | None = None,
    n_cpus: int = 1,
) -> pd.DataFrame:
    """Run DESeq2 on an arbitrary user-supplied count matrix.

    Same as :func:`run_deseq2` but the row index can be any gene identifier. If
    ``symbol_map`` is given (e.g. Entrez/Ensembl -> Symbol), it is applied;
    otherwise the index is assumed to already be gene symbols.
    """
    res = _deseq2_core(counts, case_samples, control_samples, covariates=covariates, n_cpus=n_cpus)
    return _standardize(res, symbol_map=symbol_map)


def _deseq2_core(
    counts: pd.DataFrame,
    case_samples: list[str],
    control_samples: list[str],
    *,
    covariates: pd.DataFrame | None = None,
    n_cpus: int = 1,
) -> pd.DataFrame:
    """Validate groups, fit DESeq2, and return the raw results_df (gene-id indexed)."""
    DeseqDataSet, DefaultInference, DeseqStats = _require_pydeseq2()

    case = _clean_group(case_samples)
    control = _clean_group(control_samples)
    overlap = set(case) & set(control)
    if overlap:
        raise DEComputationError(
            f"Samples cannot be in both groups: {sorted(overlap)}"
        )
    if len(case) < 2 or len(control) < 2:
        raise DEComputationError(
            "Each group needs at least 2 samples for a meaningful DESeq2 fit "
            f"(case={len(case)}, control={len(control)})."
        )

    selected = case + control
    missing = [s for s in selected if s not in counts.columns]
    if missing:
        raise DEComputationError(
            f"{len(missing)} selected sample(s) not present in the count matrix: "
            f"{missing[:5]}{'...' if len(missing) > 5 else ''}"
        )

    # pydeseq2 wants samples x genes, integer counts.
    sub = counts[selected].T
    sub = sub.loc[:, sub.sum(axis=0) >= _MIN_TOTAL_COUNT]
    if sub.shape[1] == 0:
        raise DEComputationError(
            "No genes passed the minimum-count filter for the selected samples."
        )
    sub = sub.astype("int64")

    metadata = pd.DataFrame(
        {"condition": ["case"] * len(case) + ["control"] * len(control)},
        index=selected,
    )
    cov_cols = _attach_covariates(metadata, covariates, case, control)
    design = "~ " + " + ".join([*cov_cols, "condition"])

    logger.info(
        "DESeq2: %d case vs %d control samples, %d genes after count filter, design=%s",
        len(case), len(control), sub.shape[1], design,
    )

    inference = DefaultInference(n_cpus=n_cpus)
    dds = DeseqDataSet(
        counts=sub,
        metadata=metadata,
        design=design,
        refit_cooks=True,
        inference=inference,
        quiet=True,
    )
    try:
        dds.deseq2()
        stats = DeseqStats(
            dds,
            contrast=["condition", "case", "control"],
            inference=inference,
            quiet=True,
        )
        stats.summary()
    except Exception as exc:  # numpy LinAlgError etc. from a rank-deficient design
        if cov_cols:
            raise DEComputationError(
                "DESeq2 could not fit the model with covariates "
                f"{cov_cols}. They may be collinear with the case/control split or "
                f"leave too few residual degrees of freedom. Underlying error: {exc}"
            ) from exc
        raise
    return stats.results_df.copy()


def _attach_covariates(
    metadata: pd.DataFrame,
    covariates: pd.DataFrame | None,
    case: list[str],
    control: list[str],
) -> list[str]:
    """Add validated covariate columns to ``metadata`` in place; return their names.

    Skips covariates that are constant across the selected samples (uninformative)
    and rejects ones perfectly confounded with the case/control split (aliased,
    so their effect can't be separated from condition).
    """
    if covariates is None or covariates.shape[1] == 0:
        return []

    selected = case + control
    missing = [s for s in selected if s not in covariates.index]
    if missing:
        raise DEComputationError(
            f"Covariate table is missing {len(missing)} selected sample(s): "
            f"{missing[:5]}{'...' if len(missing) > 5 else ''}"
        )

    cov = covariates.loc[selected]
    condition = pd.Series(["case"] * len(case) + ["control"] * len(control), index=selected)

    used: list[str] = []
    for name in covariates.columns:
        values = cov[name].astype(str).fillna("").str.strip()
        levels = [v for v in values.unique() if v != ""]
        if "" in set(values):
            raise DEComputationError(
                f"Covariate '{name}' has blank values for some selected samples; "
                "pick samples where it is fully annotated or drop this covariate."
            )
        if len(levels) < 2:
            logger.info("Skipping covariate '%s' (constant across selected samples)", name)
            continue
        # Confounding: every covariate level maps to a single condition value.
        confounded = all(condition[values == lvl].nunique() == 1 for lvl in levels)
        if confounded:
            raise DEComputationError(
                f"Covariate '{name}' is confounded with the case/control split "
                "(each of its groups is entirely case or entirely control), so its "
                "effect can't be separated. Remove it or rebalance the groups."
            )
        metadata[name] = values.values
        used.append(name)
    return used


def deseq2_normalized_counts(counts: pd.DataFrame) -> pd.DataFrame:
    """DESeq2 median-of-ratios normalized counts (genes x samples).

    Size factors are estimated from genes expressed in *every* sample (the
    geometric-mean reference), then each sample's counts are divided by its size
    factor — correcting for sequencing depth so a gene is comparable across
    conditions. Falls back to library-size normalization if no gene is
    universally expressed.
    """
    counts = counts.astype("float64")
    positive_all = (counts > 0).all(axis=1)
    if positive_all.any():
        logc = np.log(counts[positive_all])
        log_gmean = logc.mean(axis=1)
        size_factors = np.exp(logc.sub(log_gmean, axis=0).median(axis=0))
    else:  # sparse matrix: no gene positive in all samples
        lib = counts.sum(axis=0)
        size_factors = lib / lib[lib > 0].mean()
    size_factors = size_factors.replace([0, np.inf, -np.inf], np.nan).fillna(1.0)
    return counts.div(size_factors, axis=1)


def _clean_group(samples: list[str]) -> list[str]:
    """Strip/dedupe while preserving order."""
    seen: set[str] = set()
    out: list[str] = []
    for s in samples or []:
        s = str(s).strip()
        if s and s not in seen:
            seen.add(s)
            out.append(s)
    return out


def _standardize(res: pd.DataFrame, symbol_map: dict[str, str] | None = None) -> pd.DataFrame:
    """pydeseq2 results_df -> gene/log2FC/padj, symbols mapped, symbol-collapsed.

    If ``symbol_map`` is None the row index is assumed to already be gene symbols.
    """
    res.index = res.index.astype(str)
    res = res.rename(columns={"log2FoldChange": "log2FC"})
    if symbol_map is None:
        res["gene"] = res.index
    else:
        res["gene"] = res.index.map(symbol_map)

    # Genes with no symbol map or an undefined fold change carry no interpretable
    # pathway signal; drop them.
    out = res.loc[:, ["gene", "log2FC", "padj"]].copy()
    out = out[out["gene"].notna() & out["log2FC"].notna()]
    out["gene"] = out["gene"].astype(str).str.strip()
    out = out[out["gene"] != ""]

    # A handful of distinct Entrez ids can share a symbol; keep the most
    # significant row per symbol so gene ratios are not double-counted.
    out["_padj_sort"] = out["padj"].fillna(1.0)
    out = (
        out.sort_values("_padj_sort")
        .drop_duplicates(subset="gene", keep="first")
        .drop(columns="_padj_sort")
    )
    out = out.replace({np.inf: None, -np.inf: None}).reset_index(drop=True)
    logger.info("DESeq2 produced %d genes with symbols", len(out))
    return out
