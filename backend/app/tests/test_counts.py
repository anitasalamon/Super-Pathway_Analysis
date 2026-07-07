"""Tests for the uploaded-count-matrix path: flexible parsing + DESeq2."""

import numpy as np
import pandas as pd
import pytest

from app.pipeline.count_matrix import (
    CountMatrixError,
    detect_id_type,
    load_count_matrix,
    preview_count_matrix,
)
from app.pipeline.geo_de import run_deseq2_matrix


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
