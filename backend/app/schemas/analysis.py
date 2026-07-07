from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, Field


class AnalysisParams(BaseModel):
    species: str = Field(pattern=r"^(human|mouse)$")
    reactome_ver: str = Field(pattern=r"^V\d+$")
    padj_thresh: float = Field(default=0.05, gt=0, le=1)
    group_name: str | None = None


# ---------------------------------------------------------------------------
# GEO import schemas
# ---------------------------------------------------------------------------

class GeoFetchRequest(BaseModel):
    """Look up a GEO series: check counts availability + list its samples."""

    accession: str = Field(description="GEO series accession, e.g. GSE164471")
    species: str = Field(default="human", pattern=r"^(human|mouse)$")


class GeoSample(BaseModel):
    gsm: str
    title: str = ""
    source_name: str = ""
    characteristics: dict[str, str] = Field(default_factory=dict)


class GeoFetchResponse(BaseModel):
    accession: str
    species: str
    counts_available: bool
    n_samples: int
    characteristic_keys: list[str]
    samples: list[GeoSample]


class GeoRunRequest(BaseModel):
    """Run DESeq2 on a GEO series between two user-defined sample groups,
    then feed the resulting DE table through the standard pipeline."""

    accession: str = Field(description="GEO series accession, e.g. GSE164471")
    species: str = Field(default="human", pattern=r"^(human|mouse)$")
    reactome_ver: str = Field(pattern=r"^V\d+$")
    padj_thresh: float = Field(default=0.05, gt=0, le=1)
    group_name: str | None = None
    case_samples: list[str] = Field(min_length=2, description="GSM ids for the case group")
    control_samples: list[str] = Field(min_length=2, description="GSM ids for the control group")
    covariates: list[str] = Field(
        default_factory=list,
        description="Characteristic keys to adjust for; design becomes ~cov + condition",
    )


# ---------------------------------------------------------------------------
# Raw count-matrix upload (private / non-GEO data)
# ---------------------------------------------------------------------------

class CountPreviewRequest(BaseModel):
    """Preview an already-uploaded count matrix; classify its columns."""

    filename: str
    # Optionally override which column holds the gene ids (re-classifies the rest).
    gene_col: str | None = None


class CountPreviewResponse(BaseModel):
    filename: str
    gene_col: str
    gene_col_candidates: list[str]
    sample_columns: list[str]
    annotation_columns: list[str]
    n_genes: int
    # 'symbol' | 'entrez' | 'ensembl' — how the gene-id column was classified.
    id_type: str


class CountRunRequest(BaseModel):
    """Run DESeq2 on an uploaded count matrix between two sample-column groups."""

    filename: str
    gene_col: str
    species: str = Field(default="human", pattern=r"^(human|mouse)$")
    reactome_ver: str = Field(pattern=r"^V\d+$")
    padj_thresh: float = Field(default=0.05, gt=0, le=1)
    group_name: str | None = None
    case_samples: list[str] = Field(min_length=2, description="sample columns for the case group")
    control_samples: list[str] = Field(min_length=2, description="sample columns for the control group")


class AnalysisStatusOut(BaseModel):
    id: int
    status: str
    progress_pct: int
    error: str | None
    created_at: datetime
    completed_at: datetime | None

    model_config = {"from_attributes": True}


class AnalysisResultsOut(BaseModel):
    id: int
    filename: str
    species: str
    reactome_ver: str
    padj_thresh: float
    status: str
    results: dict[str, Any] | None
    created_at: datetime
    completed_at: datetime | None


class AnalysisListItem(BaseModel):
    """Slim metadata for the My Analyses listing — no result_json blob."""

    id: int
    filename: str
    group_name: str
    species: str
    reactome_ver: str
    padj_thresh: float
    status: str
    n_pathways_quality_gate: int | None
    n_pathways_stage2: int | None
    n_input_genes_total: int | None
    has_de_genes: bool
    created_at: datetime
    completed_at: datetime | None


# ---------------------------------------------------------------------------
# Cross-compare schemas
# ---------------------------------------------------------------------------

class CrossCompareRequest(BaseModel):
    """Compare two completed jobs at the pathway level."""

    job_x_id: int
    job_y_id: int
    metric: Literal["afc", "agr", "pis", "gene_ratio"] = "afc"
    n_top: int = Field(default=15, ge=1, le=100)


class CrossCompareResponse(BaseModel):
    group_x: str
    group_y: str
    metric: str
    comparison_table: list[dict[str, Any]]
    correlations: list[dict[str, Any]]
    top_differences: list[dict[str, Any]]


class GeneConcordanceRequest(BaseModel):
    """Compute gene-level GCS between two completed jobs."""

    job_x_id: int
    job_y_id: int


class GeneConcordanceResponse(BaseModel):
    group_x: str
    group_y: str
    n_shared_pathways: int
    gene_concordance: list[dict[str, Any]]
    pathway_aggregate: list[dict[str, Any]]
    sp_aggregate: list[dict[str, Any]]
