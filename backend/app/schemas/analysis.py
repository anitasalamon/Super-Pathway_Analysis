from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, Field


class AnalysisParams(BaseModel):
    species: str = Field(pattern=r"^(human|mouse)$")
    reactome_ver: str = Field(pattern=r"^V\d+$")
    padj_thresh: float = Field(default=0.05, gt=0, le=1)
    group_name: str | None = None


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
