from datetime import datetime

from pydantic import BaseModel


class ScanCreateRequest(BaseModel):
    filename: str
    species: str | None = None
    reactome_ver: str | None = None
    padj_thresh: float | None = None


class ScanUpdateRequest(BaseModel):
    status: str | None = None
    pathway_count: int | None = None
    de_gene_count: int | None = None
    error_message: str | None = None


class ScanOut(BaseModel):
    id: int
    user_id: int
    filename: str
    species: str | None
    reactome_ver: str | None
    padj_thresh: float | None
    status: str
    pathway_count: int | None
    de_gene_count: int | None
    error_message: str | None
    created_at: datetime
    completed_at: datetime | None

    model_config = {"from_attributes": True}


class DailyScanCount(BaseModel):
    date: str
    count: int


class TopUser(BaseModel):
    email: str
    scan_count: int


class ScanStatusCount(BaseModel):
    status: str
    count: int


class MetricsOut(BaseModel):
    total_users: int
    total_scans: int
    active_sessions: int
    scans_today: int
    signups_7d: int
    signups_30d: int
    daily_counts: list[DailyScanCount]
    daily_signups: list[DailyScanCount]
    top_users: list[TopUser]
    scan_status_counts: list[ScanStatusCount]
