"""Tests for GEO import: loader parsing + DESeq2 DE engine.

Network is not exercised here — HTTP fetches are monkeypatched with static
gzipped fixtures. A live integration test against NCBI lives behind the
``geo_live`` marker (run explicitly with ``-m geo_live``).
"""

import gzip

import numpy as np
import pandas as pd
import pytest

from app.pipeline import geo_loader
from app.pipeline.geo_de import DEComputationError, run_deseq2


# ---------------------------------------------------------------------------
# geo_loader — pure helpers
# ---------------------------------------------------------------------------

@pytest.mark.parametrize("raw,expected", [
    (" gse164471 ", "GSE164471"),
    ("GSE1", "GSE1"),
    ("gse123456", "GSE123456"),
])
def test_normalize_accession_ok(raw, expected):
    assert geo_loader.normalize_accession(raw) == expected


@pytest.mark.parametrize("bad", ["", "GDS123", "GSM5011616", "164471", "GSEabc"])
def test_normalize_accession_rejects(bad):
    with pytest.raises(geo_loader.GeoFetchError):
        geo_loader.normalize_accession(bad)


@pytest.mark.parametrize("acc,bucket", [
    ("GSE164471", "GSE164nnn"),
    ("GSE1234", "GSE1nnn"),
    ("GSE999", "GSEnnn"),
    ("GSE12", "GSEnnn"),
])
def test_series_matrix_url_bucketing(acc, bucket):
    url = geo_loader._series_matrix_url(acc)
    assert f"/{bucket}/{acc}/matrix/{acc}_series_matrix.txt.gz" in url


# ---------------------------------------------------------------------------
# geo_loader.fetch_sample_metadata — series-matrix parsing
# ---------------------------------------------------------------------------

_FAKE_SERIES_MATRIX = (
    "!Series_title\t\"Demo\"\n"
    "!Sample_title\t\"Ctrl_1\"\t\"Ctrl_2\"\t\"Treat_1\"\t\"Treat_2\"\n"
    "!Sample_geo_accession\t\"GSM01\"\t\"GSM02\"\t\"GSM03\"\t\"GSM04\"\n"
    "!Sample_source_name_ch1\t\"Liver\"\t\"Liver\"\t\"Liver\"\t\"Liver\"\n"
    "!Sample_characteristics_ch1\t\"genotype: WT\"\t\"genotype: WT\"\t\"genotype: KO\"\t\"genotype: KO\"\n"
    "!Sample_characteristics_ch1\t\"sex: F\"\t\"sex: M\"\t\"sex: F\"\t\"sex: M\"\n"
    "!series_matrix_table_begin\n"
    "ID_REF\tGSM01\tGSM02\tGSM03\tGSM04\n"
    "!series_matrix_table_end\n"
)


def test_fetch_sample_metadata_parses_characteristics(monkeypatch):
    blob = gzip.compress(_FAKE_SERIES_MATRIX.encode())
    monkeypatch.setattr(geo_loader, "_get_bytes", lambda url, *, client: blob)

    df = geo_loader.fetch_sample_metadata("GSE164471")

    assert list(df["gsm"]) == ["GSM01", "GSM02", "GSM03", "GSM04"]
    assert list(df["title"]) == ["Ctrl_1", "Ctrl_2", "Treat_1", "Treat_2"]
    assert list(df["source_name"]) == ["Liver"] * 4
    # "key: value" characteristics become their own columns keyed by the label
    assert list(df["genotype"]) == ["WT", "WT", "KO", "KO"]
    assert list(df["sex"]) == ["F", "M", "F", "M"]


def test_fetch_sample_metadata_requires_samples(monkeypatch):
    blob = gzip.compress(b"!Series_title\t\"Empty\"\n")
    monkeypatch.setattr(geo_loader, "_get_bytes", lambda url, *, client: blob)
    with pytest.raises(geo_loader.GeoFetchError):
        geo_loader.fetch_sample_metadata("GSE1")


# ---------------------------------------------------------------------------
# geo_loader.fetch_counts — matrix parsing
# ---------------------------------------------------------------------------

def test_fetch_counts_parses_matrix(monkeypatch):
    tsv = "GeneID\tGSM01\tGSM02\n100\t5\t7\n200\t0\t3\n"
    blob = gzip.compress(tsv.encode())
    monkeypatch.setattr(geo_loader, "_get_bytes", lambda url, *, client: blob)

    counts = geo_loader.fetch_counts("GSE1", "human")

    assert list(counts.columns) == ["GSM01", "GSM02"]
    assert list(counts.index) == ["100", "200"]  # GeneID coerced to str
    assert counts.loc["100", "GSM02"] == 7
    assert counts.dtypes.eq("int64").all()


def test_fetch_counts_missing_raises_not_available(monkeypatch):
    def boom(url, *, client):
        raise geo_loader.GeoNotAvailableError(url)
    monkeypatch.setattr(geo_loader, "_get_bytes", boom)
    with pytest.raises(geo_loader.GeoNotAvailableError):
        geo_loader.fetch_counts("GSE1", "human")


# ---------------------------------------------------------------------------
# geo_de.run_deseq2 — synthetic DE with known signal
# ---------------------------------------------------------------------------

def _synthetic_counts(seed=0, n_genes=200):
    rng = np.random.default_rng(seed)
    genes = [str(1000 + i) for i in range(n_genes)]
    case = [f"GSM_c{i}" for i in range(4)]
    ctrl = [f"GSM_k{i}" for i in range(4)]
    samples = case + ctrl
    base = rng.integers(50, 500, size=n_genes)
    mat = np.zeros((n_genes, len(samples)), dtype=int)
    for j in range(len(samples)):
        mat[:, j] = rng.poisson(base.astype(float) * rng.uniform(0.9, 1.1))
    for j in range(len(case)):
        mat[:15, j] = rng.poisson(base[:15] * 4)     # UP in case
        mat[15:30, j] = rng.poisson(base[15:30] * 0.25)  # DOWN in case
    counts = pd.DataFrame(mat, index=pd.Index(genes, name="GeneID"), columns=samples)
    annot = pd.DataFrame({"Symbol": [f"GENE{i}" for i in range(n_genes)]}, index=genes)
    return counts, case, ctrl, annot


def test_run_deseq2_recovers_signal():
    pytest.importorskip("pydeseq2")
    counts, case, ctrl, annot = _synthetic_counts()

    de = run_deseq2(counts, case, ctrl, annot, n_cpus=1)

    assert list(de.columns) == ["gene", "log2FC", "padj"]
    assert de["gene"].is_unique  # symbol-collapsed
    sig = de[de["padj"].fillna(1.0) < 0.05]
    up = set(sig[sig["log2FC"] > 1]["gene"])
    down = set(sig[sig["log2FC"] < -1]["gene"])
    # All 15 injected up + 15 injected down should be recovered in the right direction
    assert {f"GENE{i}" for i in range(15)} <= up
    assert {f"GENE{i}" for i in range(15, 30)} <= down


def test_run_deseq2_rejects_tiny_groups():
    pytest.importorskip("pydeseq2")
    counts, case, ctrl, annot = _synthetic_counts()
    with pytest.raises(DEComputationError):
        run_deseq2(counts, case[:1], ctrl, annot)


def test_run_deseq2_rejects_overlapping_groups():
    pytest.importorskip("pydeseq2")
    counts, case, ctrl, annot = _synthetic_counts()
    with pytest.raises(DEComputationError):
        run_deseq2(counts, case, case, annot)


# ---------------------------------------------------------------------------
# Live integration (network) — opt in with: pytest -m geo_live
# ---------------------------------------------------------------------------

@pytest.mark.geo_live
def test_live_fetch_metadata_and_counts_available():
    acc = "GSE164471"
    assert geo_loader.counts_available(acc, "human") is True
    meta = geo_loader.fetch_sample_metadata(acc)
    assert len(meta) > 10
    assert "gsm" in meta.columns


# ---------------------------------------------------------------------------
# Join point: a DESeq2 DE table must re-parse cleanly through parse_de_file,
# which is how a GEO/counts run rejoins the standard pipeline.
# ---------------------------------------------------------------------------

def test_deseq2_output_feeds_parse_de_file(tmp_path):
    pytest.importorskip("pydeseq2")
    from app.pipeline.de_parser import parse_de_file
    from app.pipeline.geo_de import run_deseq2_matrix

    counts, case, ctrl, annot = _synthetic_counts()
    de = run_deseq2_matrix(counts, case, ctrl, symbol_map=None, n_cpus=1)
    csv = tmp_path / "de.csv"
    de.to_csv(csv, index=False)

    # padj_thresh=1.0 keeps every gene so we can compare the full set.
    parsed = parse_de_file(csv, padj_thresh=1.0, group_name="grp")
    assert set(parsed.columns) >= {"gene", "log2FC", "padj", "group"}
    assert (parsed["group"] == "grp").all()
    assert set(parsed["gene"]) == set(de["gene"])
