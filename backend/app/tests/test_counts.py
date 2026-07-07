"""Tests for the uploaded-count-matrix path: flexible parsing + DESeq2."""

import numpy as np
import pandas as pd
import pytest

from app.pipeline.count_matrix import (
    CountMatrixError,
    detect_id_type,
    load_count_matrix,
    load_sample_info,
    preview_count_matrix,
    preview_sample_info,
)
from app.pipeline.geo_de import deseq2_normalized_counts, run_deseq2_matrix


# ---------------------------------------------------------------------------
# Gene-id type detection
# ---------------------------------------------------------------------------

@pytest.mark.parametrize("ids,expected", [
    (["ACTA2", "IL6", "TP53", "MYH11"], "symbol"),
    (["7846", "3569", "7157", "4629"], "entrez"),
    (["ENSG00000107796", "ENSG00000136244"], "ensembl"),
    (["ENSG00000107796.5", "ENSG00000136244.2"], "ensembl"),
    (["ENSMUSG00000035783", "ENSMUSG00000025017"], "ensembl"),
    ([], "symbol"),
])
def test_detect_id_type(ids, expected):
    assert detect_id_type(ids) == expected


# ---------------------------------------------------------------------------
# Preview / column classification
# ---------------------------------------------------------------------------

def _write_csv(tmp_path, header, rows, name="counts.csv"):
    p = tmp_path / name
    lines = [",".join(map(str, header))] + [",".join(str(c) for c in r) for r in rows]
    p.write_text("\n".join(lines) + "\n")
    return p


def test_preview_basic(tmp_path):
    p = _write_csv(
        tmp_path,
        ["gene", "S1", "S2", "S3", "S4"],
        [["ACTA2", 10, 12, 3, 4], ["IL6", 0, 1, 20, 25]],
    )
    info = preview_count_matrix(p)
    assert info["gene_col"] == "gene"
    assert info["sample_columns"] == ["S1", "S2", "S3", "S4"]
    assert info["annotation_columns"] == []
    assert info["id_type"] == "symbol"
    assert info["n_genes"] == 2


def test_preview_ignores_text_annotation_column(tmp_path):
    # A real GEO supplementary matrix with a description column between id + samples.
    p = _write_csv(
        tmp_path,
        ["gene_id", "biotype", "S1", "S2", "S3"],
        [["ACTA2", "protein_coding", 10, 12, 3], ["IL6", "protein_coding", 0, 1, 20]],
    )
    info = preview_count_matrix(p)
    assert info["gene_col"] == "gene_id"
    assert "biotype" in info["annotation_columns"]
    assert info["sample_columns"] == ["S1", "S2", "S3"]


def test_preview_gene_col_override(tmp_path):
    p = _write_csv(
        tmp_path,
        ["entrez", "symbol", "S1", "S2", "S3"],
        [["7846", "ACTA2", 10, 12, 3], ["3569", "IL6", 0, 1, 20]],
    )
    # Entrez ids are all-numeric, so the smart default falls to the first
    # non-numeric column (symbol); every column is still offered as a candidate.
    base = preview_count_matrix(p)
    assert base["gene_col"] == "symbol"
    assert set(base["gene_col_candidates"]) >= {"entrez", "symbol"}
    # Override to use the Entrez column explicitly.
    info = preview_count_matrix(p, gene_col="entrez")
    assert info["gene_col"] == "entrez"
    assert info["id_type"] == "entrez"
    assert "symbol" in info["annotation_columns"]


def test_preview_rejects_too_few_columns(tmp_path):
    p = _write_csv(tmp_path, ["gene", "S1"], [["ACTA2", 10]])
    with pytest.raises(CountMatrixError):
        preview_count_matrix(p)


# ---------------------------------------------------------------------------
# Loading the matrix from confirmed columns
# ---------------------------------------------------------------------------

def test_load_selects_only_requested_samples(tmp_path):
    p = _write_csv(
        tmp_path,
        ["gene", "length", "S1", "S2"],
        [["ACTA2", 1200, 10, 20], ["IL6", 800, 5, 6]],
    )
    counts, id_type = load_count_matrix(p, "gene", ["S1", "S2"])
    assert list(counts.columns) == ["S1", "S2"]  # 'length' ignored
    assert list(counts.index) == ["ACTA2", "IL6"]
    assert counts.dtypes.eq("int64").all()


def test_load_strips_ensembl_version_and_collapses_dups(tmp_path):
    p = _write_csv(
        tmp_path,
        ["gene", "S1", "S2"],
        [["ENSG00000107796.5", 5, 6], ["ENSG00000107796.5", 5, 4], ["ENSG00000136244.2", 1, 2]],
    )
    counts, id_type = load_count_matrix(p, "gene", ["S1", "S2"])
    assert id_type == "ensembl"
    assert list(counts.index) == ["ENSG00000107796", "ENSG00000136244"]
    assert counts.loc["ENSG00000107796", "S1"] == 10  # summed


def test_load_rejects_nonnumeric_sample_column(tmp_path):
    p = _write_csv(
        tmp_path,
        ["gene", "S1", "note"],
        [["ACTA2", 10, "hi"], ["IL6", 3, "yo"]],
    )
    with pytest.raises(CountMatrixError):
        load_count_matrix(p, "gene", ["S1", "note"])


# ---------------------------------------------------------------------------
# DESeq2 on a symbol-indexed matrix (no annotation mapping) + covariates
# ---------------------------------------------------------------------------

def _synthetic(seed=1, n=200, n_case=4, n_ctrl=4):
    rng = np.random.default_rng(seed)
    genes = [f"GENE{i}" for i in range(n)]
    case = [f"c{i}" for i in range(n_case)]
    ctrl = [f"k{i}" for i in range(n_ctrl)]
    samples = case + ctrl
    base = rng.integers(50, 500, size=n)
    mat = np.zeros((n, len(samples)), dtype=int)
    for j in range(len(samples)):
        mat[:, j] = rng.poisson(base.astype(float) * rng.uniform(0.9, 1.1))
    for j in range(len(case)):
        mat[:15, j] = rng.poisson(base[:15] * 4)
    counts = pd.DataFrame(mat, index=pd.Index(genes, name="gene_id"), columns=samples)
    return counts, case, ctrl


def test_run_deseq2_matrix_symbols_recovers_signal():
    pytest.importorskip("pydeseq2")
    counts, case, ctrl = _synthetic()
    de = run_deseq2_matrix(counts, case, ctrl, symbol_map=None, n_cpus=1)
    assert list(de.columns) == ["gene", "log2FC", "padj"]
    sig_up = set(de[(de["padj"].fillna(1) < 0.05) & (de["log2FC"] > 1)]["gene"])
    assert {f"GENE{i}" for i in range(15)} <= sig_up


def test_run_deseq2_with_balanced_covariate():
    pytest.importorskip("pydeseq2")
    counts, case, ctrl = _synthetic()
    # batch balanced across condition (A,B within each group) — estimable.
    batch = pd.Series(
        {"c0": "A", "c1": "A", "c2": "B", "c3": "B", "k0": "A", "k1": "A", "k2": "B", "k3": "B"}
    )
    cov = pd.DataFrame({"batch": batch})
    de = run_deseq2_matrix(counts, case, ctrl, symbol_map=None, covariates=cov, n_cpus=1)
    sig_up = set(de[(de["padj"].fillna(1) < 0.05) & (de["log2FC"] > 1)]["gene"])
    assert {f"GENE{i}" for i in range(15)} <= sig_up


def test_run_deseq2_rejects_confounded_covariate():
    pytest.importorskip("pydeseq2")
    from app.pipeline.geo_de import DEComputationError
    counts, case, ctrl = _synthetic()
    # batch perfectly aliased with condition (all case=A, all control=B).
    batch = pd.Series({s: ("A" if s in case else "B") for s in case + ctrl})
    cov = pd.DataFrame({"batch": batch})
    with pytest.raises(DEComputationError):
        run_deseq2_matrix(counts, case, ctrl, symbol_map=None, covariates=cov, n_cpus=1)


def test_run_deseq2_skips_constant_covariate():
    pytest.importorskip("pydeseq2")
    counts, case, ctrl = _synthetic()
    # constant covariate is uninformative -> dropped, fit still succeeds.
    cov = pd.DataFrame({"batch": pd.Series({s: "X" for s in case + ctrl})})
    de = run_deseq2_matrix(counts, case, ctrl, symbol_map=None, covariates=cov, n_cpus=1)
    assert not de.empty


# ---------------------------------------------------------------------------
# Sample-info table (multi-condition datasets)
# ---------------------------------------------------------------------------

def test_load_sample_info(tmp_path):
    p = _write_csv(
        tmp_path,
        ["sample", "treatment", "time", "gln"],
        [["S1", "PDGF_TGF", "24h", "plus"],
         ["S2", "PDGF_TGF", "24h", "minus"],
         ["S3", "control", "24h", "plus"]],
        name="si.csv",
    )
    si = load_sample_info(p)
    assert si.index.tolist() == ["S1", "S2", "S3"]
    assert list(si.columns) == ["treatment", "time", "gln"]
    assert si.loc["S2", "gln"] == "minus"


def test_load_sample_info_rejects_dupes(tmp_path):
    p = _write_csv(tmp_path, ["sample", "time"], [["S1", "24h"], ["S1", "48h"]], name="si.csv")
    with pytest.raises(CountMatrixError):
        load_sample_info(p)


def test_preview_sample_info(tmp_path):
    p = _write_csv(
        tmp_path,
        ["sample", "treatment", "time"],
        [["S1", "PDGF", "24h"], ["S2", "PDGF", "48h"], ["S3", "control", "24h"]],
        name="si.csv",
    )
    info = preview_sample_info(p)
    assert info["id_col"] == "sample"
    assert info["id_col_candidates"] == ["sample", "treatment", "time"]
    assert info["columns"] == ["treatment", "time"]
    assert info["values"]["treatment"] == ["PDGF", "control"]
    assert info["values"]["time"] == ["24h", "48h"]
    assert len(info["rows"]) == 3
    assert info["rows"][0] == {"sample_id": "S1", "treatment": "PDGF", "time": "24h"}


def test_sample_info_id_col_override(tmp_path):
    # The join key isn't the first column (a common real-world case: E081 data).
    p = _write_csv(
        tmp_path,
        ["label", "alias", "condition"],
        [["A1.E081", "A1", "vehicle"], ["B1.E081", "B1", "PDGF_TGF"]],
        name="si.csv",
    )
    # Default id column is 'label'; override to the 'alias' column.
    si = load_sample_info(p, id_col="alias")
    assert si.index.tolist() == ["A1", "B1"]
    assert "label" in si.columns  # the original first column becomes a variable
    info = preview_sample_info(p, id_col="alias")
    assert info["id_col"] == "alias"
    assert info["rows"][0]["sample_id"] == "A1"


def test_deseq2_normalized_counts_corrects_depth():
    genes = [f"g{i}" for i in range(50)]
    base = np.arange(10, 60)
    # S2 sequenced 2x deeper, S3 3x — normalization should equalize the columns.
    raw = pd.DataFrame({"S1": base, "S2": base * 2, "S3": base * 3},
                       index=pd.Index(genes, name="gene_id"))
    normed = deseq2_normalized_counts(raw)
    col_means = normed.mean(axis=0)
    assert col_means.max() / col_means.min() < 1.05
    # Per-gene relative pattern is preserved (values monotonic in the base signal).
    assert normed["S1"].corr(pd.Series(base, index=genes)) > 0.99


def test_covariates_from_sample_info_run():
    """End-to-end: covariate values sourced from a sample-info table drive DESeq2."""
    pytest.importorskip("pydeseq2")
    counts, case, ctrl = _synthetic()
    # sample-info with a balanced batch covariate across the two groups
    rows = {}
    for i, s in enumerate(case + ctrl):
        rows[s] = {"batch": "A" if i % 2 == 0 else "B"}
    sample_info = pd.DataFrame.from_dict(rows, orient="index")
    de = run_deseq2_matrix(
        counts, case, ctrl, symbol_map=None, covariates=sample_info[["batch"]], n_cpus=1
    )
    assert not de.empty
