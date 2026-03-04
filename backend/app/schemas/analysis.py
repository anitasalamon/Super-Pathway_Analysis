from datetime import datetime
from typing import Any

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
