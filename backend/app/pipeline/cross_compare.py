"""Cross-comparison pipeline: pairwise group analysis + gene concordance scoring.

Ported from R/cross_compare.R (Shiny v1, branch feat/gene-concordance-score).
Pure functions: no FastAPI / Pydantic / framework dependencies. The router
layer is responsible for assembling inputs and serializing outputs.
"""

from __future__ import annotations

import re
from typing import Any

import numpy as np
import pandas as pd
from scipy import stats


# ---------------------------------------------------------------------------
# Pathway-level comparison
# ---------------------------------------------------------------------------

def build_comparison_table(
    data: pd.DataFrame,
    group_x: str,
    group_y: str,
    metric: str,
) -> pd.DataFrame:
    """Pivot prioritized pathway data wide for two groups and compute differences.

    Args:
        data: prioritized rows; must contain pathway, super_pathway, sub_pathway,
            group, and the column named by `metric` (e.g. 'afc', 'agr').
        group_x: group plotted on the x-axis.
        group_y: group plotted on the y-axis.
        metric: column to compare.

    Returns:
        DataFrame with columns: pathway, super_pathway, sub_pathway,
        x_val, y_val, presence ('both' | 'x_only' | 'y_only'), difference.
    """
    sub = data[data["group"].isin([group_x, group_y])][
        ["pathway", "super_pathway", "sub_pathway", "group", metric]
    ]

    wide = sub.pivot_table(
        index=["pathway", "super_pathway", "sub_pathway"],
        columns="group",
        values=metric,
        aggfunc="first",
    ).reset_index()

    # Pivot drops the columns name, but pivot_table sets it; clear for cleanliness
    wide.columns.name = None

    # Either group may be entirely absent; backfill so x_val/y_val always exist
    if group_x not in wide.columns:
        wide[group_x] = np.nan
    if group_y not in wide.columns:
        wide[group_y] = np.nan

    wide["x_val"] = wide[group_x]
    wide["y_val"] = wide[group_y]

    has_x = wide["x_val"].notna()
    has_y = wide["y_val"].notna()
    wide["presence"] = np.select(
        [has_x & has_y, has_x & ~has_y, ~has_x & has_y],
        ["both", "x_only", "y_only"],
        default=None,
    )
    wide["difference"] = wide["x_val"] - wide["y_val"]

    return wide[
        ["pathway", "super_pathway", "sub_pathway",
         "x_val", "y_val", "presence", "difference"]
    ].reset_index(drop=True)


def compute_correlations(comparison_table: pd.DataFrame) -> pd.DataFrame:
    """Pearson r + Lin's concordance correlation coefficient (CCC), overall and per super-pathway.

    Args:
        comparison_table: output of build_comparison_table().

    Returns:
        DataFrame with columns: super_pathway, n_shared, r, ccc, p_value.
        Row 1 is "All Pathways"; remaining rows are per super-pathway with n_shared >= 3.
    """
    shared = comparison_table[comparison_table["presence"] == "both"]

    def _calc_cor(df: pd.DataFrame) -> dict[str, Any]:
        n = len(df)
        if n < 3:
            return {"n_shared": n, "r": np.nan, "ccc": np.nan,
                    "spearman": np.nan, "p_value": np.nan}
        x = df["x_val"].to_numpy()
        y = df["y_val"].to_numpy()
        # Pearson (linear association)
        r, p_value = stats.pearsonr(x, y)
        # Spearman (rank association); robust when the two axes aren't on the same
        # scale (e.g. in vitro vs in vivo), where CCC understates a real pattern.
        rho, _ = stats.spearmanr(x, y)
        # Lin's CCC (agreement with y=x): (2 r sx sy) / (sx^2 + sy^2 + (mx - my)^2).
        # ddof=1 matches R's sd().
        mx, my = float(np.mean(x)), float(np.mean(y))
        sx, sy = float(np.std(x, ddof=1)), float(np.std(y, ddof=1))
        denom = sx**2 + sy**2 + (mx - my) ** 2
        ccc = (2 * r * sx * sy) / denom if denom > 0 else np.nan
        return {"n_shared": n, "r": float(r), "ccc": float(ccc),
                "spearman": float(rho), "p_value": float(p_value)}

    rows: list[dict[str, Any]] = []

    # Overall
    overall = _calc_cor(shared)
    overall["super_pathway"] = "All Pathways"
    rows.append(overall)

    # Per super-pathway, only emit if n_shared >= 3
    for sp_name, sp_df in shared.groupby("super_pathway", sort=False):
        per = _calc_cor(sp_df)
        if per["n_shared"] >= 3:
            per["super_pathway"] = sp_name
            rows.append(per)

    result = pd.DataFrame(rows)
    return result[["super_pathway", "n_shared", "r", "ccc", "spearman", "p_value"]].reset_index(drop=True)


def compute_top_differences(
    comparison_table: pd.DataFrame,
    n_top: int = 15,
    super_pathway: str | None = None,
) -> pd.DataFrame:
    """Top N pathways by absolute difference, optionally filtered to one super-pathway."""
    shared = comparison_table[comparison_table["presence"] == "both"].copy()
    shared["abs_difference"] = shared["difference"].abs()

    if super_pathway:
        shared = shared[shared["super_pathway"] == super_pathway]

    return (
        shared.sort_values("abs_difference", ascending=False)
        .head(n_top)
        [["pathway", "super_pathway", "x_val", "y_val", "difference", "abs_difference"]]
        .reset_index(drop=True)
    )


# ---------------------------------------------------------------------------
# Gene Concordance Score (GCS)
# ---------------------------------------------------------------------------

_GENE_LIST_SPLIT_RE = re.compile(r"[,;]+")


def _parse_gene_list(gene_string: Any) -> list[str]:
    """Split a comma/semicolon-separated gene string. Returns trimmed, unique, non-empty."""
    if pd.isna(gene_string) or gene_string == "":
        return []
    seen: set[str] = set()
    out: list[str] = []
    for raw in _GENE_LIST_SPLIT_RE.split(str(gene_string)):
        g = raw.strip()
        if g and g not in seen:
            seen.add(g)
            out.append(g)
    return out


def _build_fc_lookup(de_df: pd.DataFrame) -> dict[str, float]:
    """Map UPPER(gene) -> log2FC, keeping the row with largest |log2FC| per gene."""
    if de_df is None or de_df.empty:
        return {}
    df = de_df.assign(_abs=de_df["log2FC"].abs(), _upper=de_df["gene"].astype(str).str.upper())
    df = df.sort_values("_abs", ascending=False).drop_duplicates("_upper", keep="first")
    return dict(zip(df["_upper"], df["log2FC"]))


def compute_gene_concordance(
    pathway_data: pd.DataFrame,
    de_data_std: dict[str, pd.DataFrame],
    group_x: str,
    group_y: str,
) -> pd.DataFrame:
    """Compute gene-level concordance scores for pathways shared between two groups.

    Formula:
        GCS = (FC_x * FC_y) / (1 + |FC_x - FC_y|)

    Categories:
        concordant: both groups have non-zero FC and GCS > 0
        discordant: both groups have non-zero FC and GCS < 0
        unique:     one of the FCs is 0 (gene DE in only one group)

    Args:
        pathway_data: prioritized pathway rows with columns pathway, super_pathway,
            sub_pathway, group, all_DE_genes.
        de_data_std: dict mapping group name -> DataFrame with columns gene, log2FC.
        group_x: name of group 1 (column fc_g1).
        group_y: name of group 2 (column fc_g2).

    Returns:
        DataFrame with one row per (pathway, gene), columns: pathway, super_pathway,
        sub_pathway, gene, fc_g1, fc_g2, gcs, concordance_type, is_weak.
    """
    empty = pd.DataFrame({
        "pathway": pd.Series(dtype=str), "super_pathway": pd.Series(dtype=str),
        "sub_pathway": pd.Series(dtype=str), "gene": pd.Series(dtype=str),
        "fc_g1": pd.Series(dtype=float), "fc_g2": pd.Series(dtype=float),
        "gcs": pd.Series(dtype=float),
        "concordance_type": pd.Series(dtype=str), "is_weak": pd.Series(dtype=bool),
    })

    de_x = de_data_std.get(group_x)
    de_y = de_data_std.get(group_y)
    if de_x is None or de_y is None:
        return empty

    fc_lookup_x = _build_fc_lookup(de_x)
    fc_lookup_y = _build_fc_lookup(de_y)

    pw_x = pathway_data[pathway_data["group"] == group_x]
    pw_y = pathway_data[pathway_data["group"] == group_y]
    shared_pathways = set(pw_x["pathway"]) & set(pw_y["pathway"])
    if not shared_pathways:
        return empty

    chunks: list[pd.DataFrame] = []
    pw_x_indexed = pw_x.set_index("pathway")
    pw_y_indexed = pw_y.set_index("pathway")

    for pw in shared_pathways:
        row_x = pw_x_indexed.loc[pw]
        row_y = pw_y_indexed.loc[pw]
        # If a pathway repeats within a group, take the first row
        if isinstance(row_x, pd.DataFrame):
            row_x = row_x.iloc[0]
        if isinstance(row_y, pd.DataFrame):
            row_y = row_y.iloc[0]

        genes_x = _parse_gene_list(row_x.get("all_DE_genes"))
        genes_y = _parse_gene_list(row_y.get("all_DE_genes"))
        if not genes_x and not genes_y:
            continue

        # Case-insensitive union; keep display casing: prefer x's casing, fall back to y's
        case_map: dict[str, str] = {g.upper(): g for g in genes_y}
        case_map.update({g.upper(): g for g in genes_x})  # x overrides y
        union_upper = list(dict.fromkeys([g.upper() for g in genes_x] + [g.upper() for g in genes_y]))
        if not union_upper:
            continue

        fc_g1 = np.array([fc_lookup_x.get(g, 0.0) for g in union_upper], dtype=float)
        fc_g2 = np.array([fc_lookup_y.get(g, 0.0) for g in union_upper], dtype=float)

        gcs = (fc_g1 * fc_g2) / (1.0 + np.abs(fc_g1 - fc_g2))

        is_unique = (fc_g1 == 0) | (fc_g2 == 0)
        concordance_type = np.where(
            is_unique, "unique",
            np.where(gcs > 0, "concordant", "discordant"),
        )
        is_weak = np.abs(gcs) < 0.1

        chunks.append(pd.DataFrame({
            "pathway": pw,
            "super_pathway": row_x.get("super_pathway"),
            "sub_pathway": row_x.get("sub_pathway"),
            "gene": [case_map[u] for u in union_upper],
            "fc_g1": fc_g1,
            "fc_g2": fc_g2,
            "gcs": gcs,
            "concordance_type": concordance_type,
            "is_weak": is_weak,
        }))

    if not chunks:
        return empty
    return pd.concat(chunks, ignore_index=True)


def _ols(xs: list[float], ys: list[float]) -> tuple[float | None, float | None]:
    """Ordinary least-squares slope + R² for paired points; None if under-determined."""
    n = len(xs)
    if n < 3:
        return None, None
    x = np.asarray(xs, dtype=float)
    y = np.asarray(ys, dtype=float)
    sx, sy = x.sum(), y.sum()
    sxx = float((x * x).sum())
    syy = float((y * y).sum())
    sxy = float((x * y).sum())
    denom = n * sxx - sx * sx
    if denom == 0:
        return None, None
    slope = (n * sxy - sx * sy) / denom
    r_den = (denom * (n * syy - sy * sy)) ** 0.5
    r2 = ((n * sxy - sx * sy) / r_den) ** 2 if r_den else 0.0
    return float(slope), float(r2)


def _casing_map(de_df: pd.DataFrame) -> dict[str, str]:
    """UPPER(gene) -> original casing (first seen)."""
    if de_df is None or de_df.empty:
        return {}
    out: dict[str, str] = {}
    for g in de_df["gene"].astype(str):
        u = g.upper()
        if u not in out:
            out[u] = g
    return out


def compute_membership_concordance(
    de_x: pd.DataFrame,
    de_y: pd.DataFrame,
    membership: dict[str, frozenset],
) -> tuple[list[dict], list[dict], dict]:
    """Cross-dataset gene concordance by Reactome super-pathway membership.

    For every super-pathway, take its member genes that are DE in at least one of
    the two comparisons, look up each gene's log2FC in A (fc_g1) and B (fc_g2),
    and classify concordant / discordant / unique. Depends only on the two DE
    tables + Reactome membership, so it works across different datasets.

    Returns (gene_rows, sp_summary, overall).
    """
    fc_x = _build_fc_lookup(de_x)   # UPPER(gene) -> log2FC (strongest)
    fc_y = _build_fc_lookup(de_y)
    case_x = _casing_map(de_x)
    case_y = _casing_map(de_y)
    de_any = set(fc_x) | set(fc_y)

    gene_rows: list[dict] = []
    sp_summary: list[dict] = []

    for sp, member_genes in membership.items():
        de_here = member_genes & de_any
        if not de_here:
            continue
        shared_x: list[float] = []
        shared_y: list[float] = []
        shared_gcs: list[float] = []
        n_conc = n_disc = n_uniq = 0
        for g in sorted(de_here):
            fx = fc_x.get(g, 0.0)
            fy = fc_y.get(g, 0.0)
            gcs = (fx * fy) / (1.0 + abs(fx - fy))
            if fx == 0.0 or fy == 0.0:
                ctype = "unique"
                n_uniq += 1
            elif gcs > 0:
                ctype = "concordant"
                n_conc += 1
                shared_x.append(fx); shared_y.append(fy); shared_gcs.append(gcs)
            else:
                ctype = "discordant"
                n_disc += 1
                shared_x.append(fx); shared_y.append(fy); shared_gcs.append(gcs)
            gene_rows.append({
                "super_pathway": sp,
                "gene": case_x.get(g) or case_y.get(g) or g,
                "fc_g1": fx, "fc_g2": fy, "gcs": gcs, "concordance_type": ctype,
            })
        slope, r2 = _ols(shared_x, shared_y)
        n_shared = n_conc + n_disc
        sp_summary.append({
            "super_pathway": sp,
            "n_shared": n_shared, "n_concordant": n_conc,
            "n_discordant": n_disc, "n_unique": n_uniq,
            "slope": slope, "r2": r2,
            "pct_concordant": (n_conc / n_shared) if n_shared else None,
            # Signed mean GCS over shared genes: the concordance-with-magnitude
            # summary (positive = net tight agreement, low/negative = divergent).
            "mean_gcs": (sum(shared_gcs) / len(shared_gcs)) if shared_gcs else None,
        })

    sp_summary.sort(key=lambda s: s["n_shared"], reverse=True)

    # Overall: every gene DE in BOTH comparisons (deduped across super-pathways).
    both = sorted(set(fc_x) & set(fc_y))
    ox = [fc_x[g] for g in both]
    oy = [fc_y[g] for g in both]
    o_slope, o_r2 = _ols(ox, oy)
    o_conc = sum(1 for g in both if fc_x[g] * fc_y[g] > 0)
    o_gcs = [(fc_x[g] * fc_y[g]) / (1.0 + abs(fc_x[g] - fc_y[g])) for g in both]
    overall = {
        "n_shared": len(both),
        "slope": o_slope, "r2": o_r2,
        "pct_concordant": (o_conc / len(both)) if both else None,
        "mean_gcs": (sum(o_gcs) / len(o_gcs)) if o_gcs else None,
    }
    return gene_rows, sp_summary, overall


def aggregate_gene_concordance(gene_concordance: pd.DataFrame) -> pd.DataFrame:
    """Pathway-level rollup of gene-level concordance.

    Returns columns: pathway, super_pathway, sub_pathway, pgcs_mean, pgcs_median,
    n_union, n_shared_genes, n_concordant, n_discordant, n_unique, n_weak,
    pct_concordant, gene_overlap. Sorted by descending |pgcs_mean|.
    """
    if gene_concordance.empty:
        return pd.DataFrame(columns=[
            "pathway", "super_pathway", "sub_pathway",
            "pgcs_mean", "pgcs_median", "n_union", "n_shared_genes",
            "n_concordant", "n_discordant", "n_unique", "n_weak",
            "pct_concordant", "gene_overlap",
        ])

    gc = gene_concordance.copy()
    gc["_is_shared"] = gc["concordance_type"] != "unique"
    gc["_gcs_shared"] = gc["gcs"].where(gc["_is_shared"])

    agg = gc.groupby(["pathway", "super_pathway", "sub_pathway"], sort=False).agg(
        pgcs_mean=("_gcs_shared", "mean"),
        pgcs_median=("_gcs_shared", "median"),
        n_union=("gene", "size"),
        n_shared_genes=("_is_shared", "sum"),
        n_concordant=("concordance_type", lambda s: int((s == "concordant").sum())),
        n_discordant=("concordance_type", lambda s: int((s == "discordant").sum())),
        n_unique=("concordance_type", lambda s: int((s == "unique").sum())),
        n_weak=("is_weak", lambda s: int((s & gc.loc[s.index, "_is_shared"]).sum())),
    ).reset_index()

    agg["pct_concordant"] = np.where(
        agg["n_shared_genes"] > 0,
        agg["n_concordant"] / agg["n_shared_genes"],
        np.nan,
    )
    agg["gene_overlap"] = agg["n_shared_genes"] / agg["n_union"]

    return agg.sort_values(
        "pgcs_mean", key=lambda s: s.abs(), ascending=False, na_position="last"
    ).reset_index(drop=True)


def aggregate_sp_concordance(gene_concordance: pd.DataFrame) -> pd.DataFrame:
    """Super-pathway-level rollup. SP-level GCS is the mean of pathway-level PGCS values
    (equal weight per pathway, not per gene).

    Returns columns: super_pathway, sp_pgcs_mean, sp_pgcs_median, n_pathways,
    n_union, n_shared_genes, n_concordant, n_discordant, n_unique, n_weak,
    n_weak_concordant, n_weak_discordant, pct_concordant, gene_overlap.
    """
    if gene_concordance.empty:
        return pd.DataFrame(columns=[
            "super_pathway", "sp_pgcs_mean", "sp_pgcs_median", "n_pathways",
            "n_union", "n_shared_genes", "n_concordant", "n_discordant",
            "n_unique", "n_weak", "n_weak_concordant", "n_weak_discordant",
            "pct_concordant", "gene_overlap",
        ])

    # 1. Pathway-level PGCS, computed from shared genes only
    shared_only = gene_concordance[gene_concordance["concordance_type"] != "unique"]
    pw_level = shared_only.groupby(["super_pathway", "pathway"], sort=False).agg(
        pgcs_mean=("gcs", "mean"),
        pgcs_median=("gcs", "median"),
    ).reset_index()

    # 2. SP-level GCS = mean/median over pathway-level PGCS (equal weight per pathway)
    sp_gcs = pw_level.groupby("super_pathway", sort=False).agg(
        sp_pgcs_mean=("pgcs_mean", "mean"),
        sp_pgcs_median=("pgcs_median", "median"),
        n_pathways=("pathway", "nunique"),
    ).reset_index()

    # 3. Deduplicate genes within each SP for gene counts (keep largest |gcs|)
    gc = gene_concordance.copy()
    gc["_gene_upper"] = gc["gene"].astype(str).str.upper()
    gc["_abs_gcs"] = gc["gcs"].abs()
    gc_dedup = gc.sort_values("_abs_gcs", ascending=False).drop_duplicates(
        ["super_pathway", "_gene_upper"], keep="first"
    )

    sp_genes = gc_dedup.groupby("super_pathway", sort=False).agg(
        n_union=("gene", "size"),
        n_shared_genes=("concordance_type", lambda s: int((s != "unique").sum())),
        n_concordant=("concordance_type", lambda s: int((s == "concordant").sum())),
        n_discordant=("concordance_type", lambda s: int((s == "discordant").sum())),
        n_unique=("concordance_type", lambda s: int((s == "unique").sum())),
    ).reset_index()

    weak_counts = gc_dedup.groupby("super_pathway", sort=False).apply(
        lambda df: pd.Series({
            "n_weak": int(((df["is_weak"]) & (df["concordance_type"] != "unique")).sum()),
            "n_weak_concordant": int(((df["is_weak"]) & (df["concordance_type"] == "concordant")).sum()),
            "n_weak_discordant": int(((df["is_weak"]) & (df["concordance_type"] == "discordant")).sum()),
        }),
        include_groups=False,
    ).reset_index()

    sp_genes = sp_genes.merge(weak_counts, on="super_pathway", how="left")
    sp_genes["pct_concordant"] = np.where(
        sp_genes["n_shared_genes"] > 0,
        sp_genes["n_concordant"] / sp_genes["n_shared_genes"],
        np.nan,
    )
    sp_genes["gene_overlap"] = sp_genes["n_shared_genes"] / sp_genes["n_union"]

    return (
        sp_gcs.merge(sp_genes, on="super_pathway", how="left")
        .sort_values("sp_pgcs_mean", ascending=False, na_position="last")
        .reset_index(drop=True)
    )


def get_gene_concordance_detail(
    gene_concordance: pd.DataFrame,
    pathway_name: str,
) -> pd.DataFrame:
    """Filter to one pathway, sorted by GCS descending."""
    return (
        gene_concordance[gene_concordance["pathway"] == pathway_name]
        .sort_values("gcs", ascending=False)
        .reset_index(drop=True)
    )


# ---------------------------------------------------------------------------
# CSV export shaping
# ---------------------------------------------------------------------------

def format_comparison_export(
    comparison_table: pd.DataFrame,
    correlations: pd.DataFrame,
    group_x: str,
    group_y: str,
    metric_label: str,
) -> pd.DataFrame:
    """Prism-ready export with descriptive headers and a trailing correlation summary."""
    df = comparison_table.copy()
    df["abs_difference"] = df["difference"].abs()
    df = df.sort_values("abs_difference", ascending=False)

    export = df[[
        "pathway", "super_pathway", "sub_pathway",
        "x_val", "y_val", "difference", "presence",
    ]].rename(columns={
        "pathway": "Pathway",
        "super_pathway": "Super_Pathway",
        "sub_pathway": "Sub_Pathway",
        "x_val": f"{metric_label}_{group_x}",
        "y_val": f"{metric_label}_{group_y}",
        "difference": "Difference",
        "presence": "Presence",
    })

    n_cols = export.shape[1]
    sep_row = pd.DataFrame([[""] * n_cols], columns=export.columns)
    sep_row.iloc[0, 0] = "--- Correlation Summary ---"

    cor_rows = []
    for _, c in correlations.iterrows():
        row = [""] * n_cols
        row[0] = c["super_pathway"]
        row[1] = f"n={int(c['n_shared'])}"
        row[2] = f"r={c['r']:.4f}" if pd.notna(c["r"]) else "r=NA"
        row[3] = f"CCC={c['ccc']:.4f}" if pd.notna(c["ccc"]) else "CCC=NA"
        row[4] = f"p={c['p_value']:.4g}" if pd.notna(c["p_value"]) else "p=NA"
        cor_rows.append(row)
    cor_df = pd.DataFrame(cor_rows, columns=export.columns)

    return pd.concat([export, sep_row, cor_df], ignore_index=True)


def format_concordance_export(
    gene_concordance: pd.DataFrame,
    group_x: str,
    group_y: str,
) -> pd.DataFrame:
    """Gene-level CSV: sortable in Excel (no summary rows)."""
    df = gene_concordance.sort_values(["pathway", "gcs"], ascending=[True, False])
    return df[[
        "pathway", "super_pathway", "sub_pathway", "gene",
        "fc_g1", "fc_g2", "gcs", "concordance_type", "is_weak",
    ]].rename(columns={
        "pathway": "Pathway",
        "super_pathway": "Super_Pathway",
        "sub_pathway": "Sub_Pathway",
        "gene": "Gene",
        "fc_g1": f"log2FC_{group_x}",
        "fc_g2": f"log2FC_{group_y}",
        "gcs": "GCS",
        "concordance_type": "Type",
        "is_weak": "Weak",
    }).reset_index(drop=True)
