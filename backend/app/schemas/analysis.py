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
    # 'symbol' | 'entrez' | 'ensembl': how the gene-id column was classified.
    id_type: str


class GeneExpressionRequest(BaseModel):
    """Plot one or more genes' DESeq2-normalized counts across a sample-info grouping."""

    counts_filename: str
    gene_col: str
    sample_info_filename: str
    sample_id_col: str | None = None
    group_col: str = Field(description="sample-info column defining the conditions/groups")
    genes: list[str] = Field(min_length=1, max_length=24, description="gene symbols to plot")


class GenesRequest(BaseModel):
    """List all gene identifiers in a count matrix (for autocomplete)."""

    counts_filename: str
    gene_col: str


class GenesResponse(BaseModel):
    genes: list[str]


class GeneExpressionPoint(BaseModel):
    sample_id: str
    group: str
    value: float


class GeneExpressionSeries(BaseModel):
    gene: str
    points: list[GeneExpressionPoint]


class GeneExpressionResponse(BaseModel):
    group_col: str
    groups: list[str]  # ordered group labels (e.g. condition values)
    series: list[GeneExpressionSeries]  # one per found gene
    not_found: list[str]  # requested genes absent from the matrix


class DemoDataset(BaseModel):
    """Metadata for a bundled demo dataset (files live in demo_data_dir)."""

    id: str
    name: str
    description: str = ""
    species: str = "human"
    reactome_ver: str = "V95"
    gene_col: str | None = None


class DemoListResponse(BaseModel):
    available: bool
    datasets: list[DemoDataset]


class DemoStageRequest(BaseModel):
    dataset_id: str


class DemoStageResponse(BaseModel):
    """Filenames staged into the user's upload area, ready for the counts flow."""

    dataset: DemoDataset
    counts_filename: str
    sample_info_filename: str


class SampleInfoPreviewRequest(BaseModel):
    """Preview an uploaded sample-info table (variables per sample)."""

    filename: str
    # Optionally override which column holds the sample ids.
    sample_id_col: str | None = None


class SampleInfoPreviewResponse(BaseModel):
    filename: str
    # column chosen as the sample id (must match count-matrix columns)
    id_col: str
    id_col_candidates: list[str]
    # variable columns (everything except the id column)
    columns: list[str]
    # column -> its distinct values, for the group-filter dropdowns
    values: dict[str, list[str]]
    # one dict per sample: {"sample_id": ..., <column>: <value>, ...}
    rows: list[dict[str, str]]


class CountRunRequest(BaseModel):
    """Run DESeq2 on an uploaded count matrix between two sample-column groups.

    For multi-condition datasets, the frontend resolves the two groups by
    filtering a sample-info table and sends the concrete sample lists here;
    ``sample_info_filename`` + ``covariates`` supply the DESeq2 covariate design.
    """

    filename: str
    gene_col: str
    species: str = Field(default="human", pattern=r"^(human|mouse)$")
    reactome_ver: str = Field(pattern=r"^V\d+$")
    padj_thresh: float = Field(default=0.05, gt=0, le=1)
    group_name: str | None = None
    case_samples: list[str] = Field(min_length=2, description="sample columns for the case group")
    control_samples: list[str] = Field(min_length=2, description="sample columns for the control group")
    sample_info_filename: str | None = Field(
        default=None, description="uploaded sample-info table, required if covariates are used"
    )
    sample_id_col: str | None = Field(
        default=None, description="which sample-info column holds ids matching count columns"
    )
    covariates: list[str] = Field(
        default_factory=list, description="sample-info columns to adjust for (~cov + condition)"
    )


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


class AnalysisRenameRequest(BaseModel):
    label: str | None = Field(default=None, max_length=500)


class AnalysisListItem(BaseModel):
    """Slim metadata for the My Analyses listing: no result_json blob."""

    id: int
    filename: str
    label: str | None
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
    metric: Literal["afc", "agr", "gene_ratio"] = "afc"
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


# ---------------------------------------------------------------------------
# Membership-based concordance (cross-dataset): compares two DE tables against
# Reactome super-pathway membership, independent of either pipeline's output.
# ---------------------------------------------------------------------------

class ConcordanceGene(BaseModel):
    super_pathway: str
    gene: str
    fc_g1: float
    fc_g2: float
    gcs: float
    concordance_type: str  # concordant | discordant | unique


class ConcordanceSuperPathway(BaseModel):
    super_pathway: str
    n_shared: int
    n_concordant: int
    n_discordant: int
    n_unique: int
    slope: float | None
    r2: float | None
    pct_concordant: float | None
    mean_gcs: float | None


class ConcordanceOverall(BaseModel):
    n_shared: int
    slope: float | None
    r2: float | None
    pct_concordant: float | None
    mean_gcs: float | None


class MembershipConcordanceResponse(BaseModel):
    group_x: str
    group_y: str
    reference_species: str
    reference_version: str
    cross_species: bool
    cross_version: bool
    overall: ConcordanceOverall
    super_pathways: list[ConcordanceSuperPathway]
    genes: list[ConcordanceGene]
