"""Tests for the cross-comparison pipeline (gene concordance scoring).

Ports the regression behavior of R/cross_compare.R from Shiny v1.
"""
import math

import numpy as np
import pandas as pd
import pytest

from app.pipeline.cross_compare import (
    _build_fc_lookup,
    _parse_gene_list,
    aggregate_gene_concordance,
    aggregate_sp_concordance,
    build_comparison_table,
    compute_correlations,
    compute_gene_concordance,
    compute_top_differences,
    format_comparison_export,
    format_concordance_export,
    get_gene_concordance_detail,
)


# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------

@pytest.fixture
def two_group_data():
    """Three pathways: P1 in both, P2 in X only, P3 in Y only."""
    return pd.DataFrame([
        {"pathway": "P1", "super_pathway": "Metabolism", "sub_pathway": "Lipid", "group": "X", "afc": 1.0, "agr": 0.5, "pis": 0.5},
        {"pathway": "P1", "super_pathway": "Metabolism", "sub_pathway": "Lipid", "group": "Y", "afc": 1.5, "agr": 0.6, "pis": 0.9},
        {"pathway": "P2", "super_pathway": "Metabolism", "sub_pathway": "Lipid", "group": "X", "afc": 2.0, "agr": 0.4, "pis": 0.8},
        {"pathway": "P3", "super_pathway": "Signaling", "sub_pathway": "GPCR",  "group": "Y", "afc": 0.5, "agr": 0.3, "pis": 0.15},
    ])


@pytest.fixture
def shared_pathway_data():
    """Five pathways present in both groups across two super-pathways for correlation tests."""
    rows = []
    for pw_idx, (sp, sub) in enumerate([
        ("Metabolism", "Lipid"),
        ("Metabolism", "Amino Acid"),
        ("Metabolism", "Carbohydrate"),
        ("Signaling", "GPCR"),
        ("Signaling", "RTK"),
    ]):
        rows.append({"pathway": f"P{pw_idx}", "super_pathway": sp, "sub_pathway": sub,
                     "group": "X", "afc": 1.0 + pw_idx * 0.5})
        rows.append({"pathway": f"P{pw_idx}", "super_pathway": sp, "sub_pathway": sub,
                     "group": "Y", "afc": 1.2 + pw_idx * 0.5})
    return pd.DataFrame(rows)


@pytest.fixture
def gcs_pathway_data():
    """One pathway in both groups with overlapping gene lists."""
    return pd.DataFrame([
        {"pathway": "Innate Immune", "super_pathway": "Immune", "sub_pathway": "Innate",
         "group": "X", "all_DE_genes": "Acta2;Il6;Tnf;Cd44"},
        {"pathway": "Innate Immune", "super_pathway": "Immune", "sub_pathway": "Innate",
         "group": "Y", "all_DE_genes": "Acta2;Il6;Cxcl10"},
    ])


@pytest.fixture
def gcs_de_data():
    return {
        "X": pd.DataFrame({"gene": ["Acta2", "Il6", "Tnf", "Cd44"],
                          "log2FC": [2.0, 1.5, -1.0, 0.5]}),
        "Y": pd.DataFrame({"gene": ["Acta2", "Il6", "Cxcl10"],
                          "log2FC": [1.8, -2.0, 1.2]}),
    }


# ---------------------------------------------------------------------------
# build_comparison_table
# ---------------------------------------------------------------------------

class TestBuildComparisonTable:
    def test_pivots_two_groups_correctly(self, two_group_data):
        result = build_comparison_table(two_group_data, "X", "Y", "afc")
        assert set(result.columns) == {"pathway", "super_pathway", "sub_pathway",
                                        "x_val", "y_val", "presence", "difference"}
        assert len(result) == 3

    def test_presence_classification(self, two_group_data):
        result = build_comparison_table(two_group_data, "X", "Y", "afc")
        by_pw = {r["pathway"]: r for _, r in result.iterrows()}
        assert by_pw["P1"]["presence"] == "both"
        assert by_pw["P2"]["presence"] == "x_only"
        assert by_pw["P3"]["presence"] == "y_only"

    def test_difference_calculation(self, two_group_data):
        result = build_comparison_table(two_group_data, "X", "Y", "afc")
        p1 = result[result["pathway"] == "P1"].iloc[0]
        # x_val (X group, afc=1.0) - y_val (Y group, afc=1.5) = -0.5
        assert p1["x_val"] == 1.0
        assert p1["y_val"] == 1.5
        assert p1["difference"] == -0.5

    def test_works_with_other_metrics(self, two_group_data):
        result = build_comparison_table(two_group_data, "X", "Y", "pis")
        p1 = result[result["pathway"] == "P1"].iloc[0]
        assert p1["x_val"] == 0.5
        assert p1["y_val"] == 0.9


# ---------------------------------------------------------------------------
# compute_correlations
# ---------------------------------------------------------------------------

class TestComputeCorrelations:
    def test_overall_row_first(self, shared_pathway_data):
        ct = build_comparison_table(shared_pathway_data, "X", "Y", "afc")
        result = compute_correlations(ct)
        assert result.iloc[0]["super_pathway"] == "All Pathways"

    def test_overall_correlation_matches_pearson(self, shared_pathway_data):
        ct = build_comparison_table(shared_pathway_data, "X", "Y", "afc")
        result = compute_correlations(ct)
        x = ct[ct["presence"] == "both"]["x_val"].to_numpy()
        y = ct[ct["presence"] == "both"]["y_val"].to_numpy()
        expected_r = np.corrcoef(x, y)[0, 1]
        assert math.isclose(result.iloc[0]["r"], expected_r, rel_tol=1e-9)

    def test_lin_ccc_formula(self, shared_pathway_data):
        ct = build_comparison_table(shared_pathway_data, "X", "Y", "afc")
        result = compute_correlations(ct)
        x = ct[ct["presence"] == "both"]["x_val"].to_numpy()
        y = ct[ct["presence"] == "both"]["y_val"].to_numpy()
        r = np.corrcoef(x, y)[0, 1]
        sx, sy = np.std(x, ddof=1), np.std(y, ddof=1)
        expected_ccc = (2 * r * sx * sy) / (sx**2 + sy**2 + (np.mean(x) - np.mean(y)) ** 2)
        assert math.isclose(result.iloc[0]["ccc"], expected_ccc, rel_tol=1e-9)

    def test_skips_super_pathways_with_fewer_than_3_shared(self, shared_pathway_data):
        # Metabolism has 3 pathways (kept), Signaling has 2 (skipped).
        ct = build_comparison_table(shared_pathway_data, "X", "Y", "afc")
        result = compute_correlations(ct)
        sp_only = result[result["super_pathway"] != "All Pathways"]
        assert set(sp_only["super_pathway"]) == {"Metabolism"}
        assert "Signaling" not in sp_only["super_pathway"].values


# ---------------------------------------------------------------------------
# compute_top_differences
# ---------------------------------------------------------------------------

class TestComputeTopDifferences:
    def test_sorts_by_abs_difference_descending(self, shared_pathway_data):
        ct = build_comparison_table(shared_pathway_data, "X", "Y", "afc")
        result = compute_top_differences(ct, n_top=10)
        diffs = result["abs_difference"].to_numpy()
        assert all(diffs[i] >= diffs[i + 1] for i in range(len(diffs) - 1))

    def test_filters_to_super_pathway(self, shared_pathway_data):
        ct = build_comparison_table(shared_pathway_data, "X", "Y", "afc")
        result = compute_top_differences(ct, n_top=10, super_pathway="Signaling")
        assert (result["super_pathway"] == "Signaling").all()

    def test_respects_n_top(self, shared_pathway_data):
        ct = build_comparison_table(shared_pathway_data, "X", "Y", "afc")
        result = compute_top_differences(ct, n_top=2)
        assert len(result) == 2


# ---------------------------------------------------------------------------
# _parse_gene_list / _build_fc_lookup
# ---------------------------------------------------------------------------

class TestParseGeneList:
    def test_comma_separated(self):
        assert _parse_gene_list("Acta2,Il6,Tnf") == ["Acta2", "Il6", "Tnf"]

    def test_semicolon_separated(self):
        assert _parse_gene_list("Acta2;Il6;Tnf") == ["Acta2", "Il6", "Tnf"]

    def test_mixed_separators(self):
        assert _parse_gene_list("Acta2,Il6;Tnf") == ["Acta2", "Il6", "Tnf"]

    def test_dedup_preserves_order(self):
        assert _parse_gene_list("Il6,Acta2,Il6") == ["Il6", "Acta2"]

    def test_strips_whitespace(self):
        assert _parse_gene_list(" Acta2 , Il6 ") == ["Acta2", "Il6"]

    def test_handles_nan_and_empty(self):
        assert _parse_gene_list(np.nan) == []
        assert _parse_gene_list("") == []


class TestBuildFcLookup:
    def test_uppercases_keys(self):
        de = pd.DataFrame({"gene": ["Acta2", "Il6"], "log2FC": [1.0, 2.0]})
        lookup = _build_fc_lookup(de)
        assert "ACTA2" in lookup
        assert "IL6" in lookup

    def test_keeps_max_abs_fc_for_duplicates(self):
        de = pd.DataFrame({"gene": ["Acta2", "Acta2"], "log2FC": [0.5, -2.0]})
        lookup = _build_fc_lookup(de)
        assert lookup["ACTA2"] == -2.0  # |-2.0| > |0.5|


# ---------------------------------------------------------------------------
# compute_gene_concordance — the core formula
# ---------------------------------------------------------------------------

class TestComputeGeneConcordance:
    def test_gcs_formula(self, gcs_pathway_data, gcs_de_data):
        result = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        # Acta2: X=2.0, Y=1.8 -> GCS = (2.0 * 1.8) / (1 + |2.0 - 1.8|) = 3.6 / 1.2 = 3.0
        acta = result[result["gene"].str.upper() == "ACTA2"].iloc[0]
        assert math.isclose(acta["gcs"], 3.0, rel_tol=1e-9)

    def test_concordant_when_same_direction(self, gcs_pathway_data, gcs_de_data):
        result = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        acta = result[result["gene"].str.upper() == "ACTA2"].iloc[0]
        assert acta["concordance_type"] == "concordant"  # both positive FC

    def test_discordant_when_opposite_direction(self, gcs_pathway_data, gcs_de_data):
        result = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        # Il6: X=1.5, Y=-2.0 -> opposite signs -> discordant
        il6 = result[result["gene"].str.upper() == "IL6"].iloc[0]
        assert il6["concordance_type"] == "discordant"
        assert il6["gcs"] < 0

    def test_unique_when_one_group_missing(self, gcs_pathway_data, gcs_de_data):
        result = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        # Tnf is in X only (X gene list), Cxcl10 is in Y only
        tnf = result[result["gene"].str.upper() == "TNF"].iloc[0]
        cxcl = result[result["gene"].str.upper() == "CXCL10"].iloc[0]
        assert tnf["concordance_type"] == "unique"
        assert cxcl["concordance_type"] == "unique"
        # The missing-group FC should be 0
        assert tnf["fc_g2"] == 0.0
        assert cxcl["fc_g1"] == 0.0
        # GCS = 0 when one factor is 0
        assert tnf["gcs"] == 0.0
        assert cxcl["gcs"] == 0.0

    def test_is_weak_threshold(self, gcs_pathway_data, gcs_de_data):
        result = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        # GCS=0 (unique genes) is < 0.1 in absolute value
        unique = result[result["concordance_type"] == "unique"]
        assert unique["is_weak"].all()

    def test_returns_empty_for_no_shared_pathway(self, gcs_de_data):
        data = pd.DataFrame([
            {"pathway": "P1", "super_pathway": "S", "sub_pathway": "s",
             "group": "X", "all_DE_genes": "Acta2"},
            {"pathway": "P2", "super_pathway": "S", "sub_pathway": "s",
             "group": "Y", "all_DE_genes": "Il6"},
        ])
        result = compute_gene_concordance(data, gcs_de_data, "X", "Y")
        assert result.empty

    def test_returns_empty_when_de_data_missing(self, gcs_pathway_data):
        result = compute_gene_concordance(gcs_pathway_data, {"X": pd.DataFrame()}, "X", "Y")
        assert result.empty


# ---------------------------------------------------------------------------
# Aggregations
# ---------------------------------------------------------------------------

class TestAggregateGeneConcordance:
    def test_pgcs_excludes_unique_genes(self, gcs_pathway_data, gcs_de_data):
        # Union of pathway gene strings: {Acta2, Il6, Tnf, Cd44, Cxcl10} = 5
        # Shared (FC nonzero in both groups): Acta2, Il6 = 2
        # Unique (FC zero in one): Tnf (X only), Cd44 (X only), Cxcl10 (Y only) = 3
        gc = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        agg = aggregate_gene_concordance(gc)
        assert len(agg) == 1
        row = agg.iloc[0]
        assert row["n_union"] == 5
        assert row["n_unique"] == 3
        assert row["n_shared_genes"] == 2

    def test_gene_overlap_calculation(self, gcs_pathway_data, gcs_de_data):
        gc = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        agg = aggregate_gene_concordance(gc)
        row = agg.iloc[0]
        # 5 union, 2 shared -> 0.4 overlap
        assert math.isclose(row["gene_overlap"], 0.4)

    def test_pct_concordant(self, gcs_pathway_data, gcs_de_data):
        gc = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        agg = aggregate_gene_concordance(gc)
        row = agg.iloc[0]
        # 1 concordant (Acta2) of 2 shared -> 0.5
        assert math.isclose(row["pct_concordant"], 0.5)

    def test_empty_input_returns_empty(self):
        agg = aggregate_gene_concordance(pd.DataFrame())
        assert agg.empty


class TestAggregateSpConcordance:
    def test_sp_pgcs_is_mean_of_pathway_pgcs(self, gcs_pathway_data, gcs_de_data):
        gc = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        sp = aggregate_sp_concordance(gc)
        # Only one super-pathway here ("Immune"), one pathway ("Innate Immune")
        assert len(sp) == 1
        # Pathway-level pgcs_mean should equal sp_pgcs_mean (single pathway per SP)
        assert math.isclose(sp.iloc[0]["sp_pgcs_mean"], gc[gc["concordance_type"] != "unique"]["gcs"].mean())

    def test_empty_input_returns_empty(self):
        sp = aggregate_sp_concordance(pd.DataFrame())
        assert sp.empty


# ---------------------------------------------------------------------------
# Detail + exports
# ---------------------------------------------------------------------------

class TestGetGeneConcordanceDetail:
    def test_filters_and_sorts(self, gcs_pathway_data, gcs_de_data):
        gc = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        detail = get_gene_concordance_detail(gc, "Innate Immune")
        # Sorted by gcs descending
        gcs = detail["gcs"].to_numpy()
        assert all(gcs[i] >= gcs[i + 1] for i in range(len(gcs) - 1))


class TestExports:
    def test_concordance_export_renames_columns(self, gcs_pathway_data, gcs_de_data):
        gc = compute_gene_concordance(gcs_pathway_data, gcs_de_data, "X", "Y")
        export = format_concordance_export(gc, "X", "Y")
        assert "log2FC_X" in export.columns
        assert "log2FC_Y" in export.columns
        assert "GCS" in export.columns
        assert "Pathway" in export.columns

    def test_comparison_export_appends_correlation_rows(self, shared_pathway_data):
        ct = build_comparison_table(shared_pathway_data, "X", "Y", "afc")
        cor = compute_correlations(ct)
        export = format_comparison_export(ct, cor, "X", "Y", "AFC")
        # Has data rows + separator + at least one correlation row
        assert len(export) > len(ct)
        # Separator row marker
        assert (export.iloc[:, 0] == "--- Correlation Summary ---").any()
        # Renamed columns
        assert "AFC_X" in export.columns
        assert "AFC_Y" in export.columns
