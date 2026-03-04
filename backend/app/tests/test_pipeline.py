"""Tests for the analysis pipeline."""

import numpy as np
import pandas as pd
import pytest

from app.pipeline.de_parser import detect_species, parse_de_file
from app.pipeline.enrichment import calculate_pathway_enrichment
from app.pipeline.filters import quality_gate, stage2_filter, stage3_filter
from app.pipeline.summary import create_pathway_summary


@pytest.fixture
def sample_de_genes():
    return pd.DataFrame({
        "gene": ["GENE1", "GENE2", "GENE3", "GENE4", "GENE5",
                 "GENE6", "GENE7", "GENE8", "GENE9", "GENE10"],
        "log2FC": [2.5, -1.3, 0.8, -2.1, 1.5, -0.6, 3.0, -1.0, 0.5, -0.3],
        "group": ["test"] * 10,
    })


@pytest.fixture
def sample_gmt():
    return {
        "Pathway A": ["GENE1", "GENE2", "GENE3", "GENE4", "GENE5",
                       "GENE11", "GENE12", "GENE13", "GENE14", "GENE15"],
        "Pathway B": ["GENE6", "GENE7", "GENE8", "GENE9", "GENE10",
                       "GENE16", "GENE17", "GENE18", "GENE19", "GENE20"],
        "Pathway C": ["GENE1", "GENE7", "GENE11", "GENE12", "GENE13",
                       "GENE14", "GENE15", "GENE16", "GENE17", "GENE18"],
    }


@pytest.fixture
def sample_hierarchy():
    return pd.DataFrame({
        "P1.Name": ["METABOLISM", "METABOLISM", "SIGNAL TRANSDUCTION"],
        "C1.Name": ["AMINO ACID METABOLISM", "AMINO ACID METABOLISM", "GPCR SIGNALING"],
        "CAll.Name": ["Pathway A", "Pathway B", "Pathway C"],
    })


class TestDetectSpecies:
    def test_human_genes_uppercase(self):
        assert detect_species(["ACTA2", "IL6", "JAK2", "STAT3"]) == "human"

    def test_mouse_genes_titlecase(self):
        assert detect_species(["Acta2", "Il6", "Jak2", "Stat3"]) == "mouse"

    def test_empty_defaults_to_human(self):
        assert detect_species([]) == "human"


class TestEnrichment:
    def test_basic_enrichment(self, sample_de_genes, sample_gmt, sample_hierarchy):
        result = calculate_pathway_enrichment(
            sample_de_genes, sample_gmt, sample_hierarchy
        )
        assert not result.empty
        assert "gene_ratio" in result.columns
        assert "direction" in result.columns
        assert set(result["direction"].unique()).issubset({"up", "down"})

    def test_gene_ratio_calculation(self, sample_de_genes, sample_gmt, sample_hierarchy):
        result = calculate_pathway_enrichment(
            sample_de_genes, sample_gmt, sample_hierarchy
        )
        # Pathway A has 10 genes, some of our DE genes should overlap
        pathway_a = result[result["pathway"] == "Pathway A"]
        for _, row in pathway_a.iterrows():
            assert row["gene_ratio"] == row["n_de_genes"] / row["n_pathway_genes"]

    def test_no_overlap_returns_empty(self, sample_hierarchy):
        de = pd.DataFrame({
            "gene": ["UNKNOWN1", "UNKNOWN2"],
            "log2FC": [1.0, -1.0],
            "group": ["test"] * 2,
        })
        gmt = {"Pathway X": ["OTHER1", "OTHER2"]}
        result = calculate_pathway_enrichment(de, gmt, sample_hierarchy)
        assert result.empty


class TestSummary:
    def test_creates_one_row_per_pathway(self, sample_de_genes, sample_gmt, sample_hierarchy):
        enrichment = calculate_pathway_enrichment(
            sample_de_genes, sample_gmt, sample_hierarchy
        )
        summary = create_pathway_summary(enrichment)
        # Each pathway should appear exactly once
        assert summary["pathway"].is_unique

    def test_agr_calculation(self, sample_de_genes, sample_gmt, sample_hierarchy):
        enrichment = calculate_pathway_enrichment(
            sample_de_genes, sample_gmt, sample_hierarchy
        )
        summary = create_pathway_summary(enrichment)
        for _, row in summary.iterrows():
            expected_agr = row["gene_ratio_up"] + abs(row["gene_ratio_down"])
            assert abs(row["agr"] - expected_agr) < 1e-10

    def test_pis_calculation(self, sample_de_genes, sample_gmt, sample_hierarchy):
        enrichment = calculate_pathway_enrichment(
            sample_de_genes, sample_gmt, sample_hierarchy
        )
        summary = create_pathway_summary(enrichment)
        for _, row in summary.iterrows():
            if not np.isnan(row["pis"]) and row["afc"] > 0:
                expected_pis = row["agr"] * row["afc"]
                assert abs(row["pis"] - expected_pis) < 1e-10


class TestFilters:
    def test_quality_gate(self):
        df = pd.DataFrame({
            "n_pathway_genes": [15, 5, 20, 10],
            "n_de_genes_total": [3, 3, 1, 2],
            "agr": [0.3, 0.4, 0.1, 0.2],
        })
        result = quality_gate(df)
        # Only rows with pathway_genes >= 10 AND de_genes >= 2
        assert len(result) == 2

    def test_stage2_filter(self):
        df = pd.DataFrame({
            "n_pathway_genes": [15, 20, 25],
            "n_de_genes_total": [3, 4, 5],
            "agr": [0.1, 0.3, 0.5],
            "afc": [0.3, 0.6, 1.0],
        })
        result = stage2_filter(df, agr_threshold=0.2, afc_threshold=0.5)
        assert len(result) == 2  # Only rows with agr>=0.2 AND afc>=0.5

    def test_stage3_percentile(self):
        df = pd.DataFrame({
            "pis": [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0],
        })
        result = stage3_filter(df, percentile=50.0, metric="pis")
        # 50th percentile of 1-10 is 5.5, so keep values >= 5.5
        assert len(result) == 5

    def test_empty_dataframe_passes_through(self):
        df = pd.DataFrame()
        assert quality_gate(df).empty
        assert stage2_filter(df).empty
        assert stage3_filter(df).empty
