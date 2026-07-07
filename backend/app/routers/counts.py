"""Count-matrix endpoints: run DESeq2 on a user-uploaded raw count matrix.

For private / pre-publication data (which NCBI has not recomputed counts for), the
user uploads a genes x samples matrix via the existing ``POST /analysis/upload``,
then:
  POST /counts/preview {filename}          -> sample columns + detected id type
  POST /counts/run     {filename, groups}  -> DESeq2 -> standard run_pipeline

Reuses the AnalysisJob machinery, so the result behaves like any other analysis.
"""

import asyncio
import logging
import os
from datetime import datetime, timezone
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.database import async_session, get_db
from app.dependencies import get_current_user
from app.job_progress import set_progress
from app.models.analysis_job import AnalysisJob
from app.models.user import User
from app.pipeline import count_matrix, geo_de, geo_loader
from app.pipeline.runner import run_pipeline
from app.schemas import (
    AnalysisStatusOut,
    CountPreviewRequest,
    CountPreviewResponse,
    CountRunRequest,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/counts", tags=["counts"])


def _uploaded_path(user: User, filename: str) -> Path:
    """Resolve the per-user upload path saved by POST /analysis/upload."""
    safe_name = f"{user.id}_{Path(filename).name}"
    path = Path(settings.upload_dir) / safe_name
    if not path.exists():
        raise HTTPException(status_code=404, detail=f"Uploaded file not found: {filename}")
    return path


@router.post("/preview", response_model=CountPreviewResponse)
async def counts_preview(
    req: CountPreviewRequest,
    user: User = Depends(get_current_user),
):
    """Parse an uploaded count matrix's header to list sample columns for grouping."""
    path = _uploaded_path(user, req.filename)
    try:
        info = await asyncio.to_thread(
            count_matrix.preview_count_matrix, str(path), req.gene_col
        )
    except count_matrix.CountMatrixError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    return CountPreviewResponse(filename=req.filename, **info)


@router.post("/run", response_model=AnalysisStatusOut)
async def counts_run(
    req: CountRunRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Kick off a count-matrix analysis (DESeq2 -> pipeline) as a background job."""
    path = _uploaded_path(user, req.filename)

    overlap = set(req.case_samples) & set(req.control_samples)
    if overlap:
        raise HTTPException(
            status_code=400,
            detail=f"Samples cannot be in both groups: {sorted(overlap)}",
        )

    job = AnalysisJob(
        user_id=user.id,
        filename=f"{Path(req.filename).name} (counts)",
        species=req.species,
        reactome_ver=req.reactome_ver,
        padj_thresh=req.padj_thresh,
        status="running",
        progress_pct=0,
    )
    db.add(job)
    await db.commit()
    await db.refresh(job)

    asyncio.create_task(_run_counts_job(job.id, str(path), req))
    return AnalysisStatusOut.model_validate(job)


async def _run_counts_job(job_id: int, file_path: str, req: CountRunRequest):
    """Background task: parse matrix -> DESeq2 -> run_pipeline -> persist.

    Progress milestones: 20 (parsing) -> 40 (DESeq2) -> 85 (enrichment) -> 100.
    """
    try:
        await set_progress(job_id, 20)
        counts, symbol_map = await asyncio.to_thread(_counts_prepare_sync, file_path, req)

        await set_progress(job_id, 40)
        de = await asyncio.to_thread(_counts_de_sync, counts, symbol_map, req)

        await set_progress(job_id, 85)
        result = await asyncio.to_thread(_counts_finish_sync, de, req)

        async with async_session() as db:
            job = (await db.execute(
                select(AnalysisJob).where(AnalysisJob.id == job_id)
            )).scalar_one()
            job.status = "complete"
            job.progress_pct = 100
            job.result_json = result
            job.completed_at = datetime.now(timezone.utc)
            await db.commit()
    except Exception as exc:  # noqa: BLE001 - surface any failure on the job record
        logger.exception("Count-matrix analysis job %d failed", job_id)
        async with async_session() as db:
            job = (await db.execute(
                select(AnalysisJob).where(AnalysisJob.id == job_id)
            )).scalar_one()
            job.status = "error"
            job.error = str(exc)
            job.completed_at = datetime.now(timezone.utc)
            await db.commit()
    finally:
        try:
            os.unlink(file_path)
        except OSError:
            pass


def _counts_prepare_sync(file_path: str, req: CountRunRequest):
    """Stage 1: load the matrix and build the id->symbol map if needed."""
    sample_cols = list(dict.fromkeys([*req.case_samples, *req.control_samples]))
    counts, id_type = count_matrix.load_count_matrix(file_path, req.gene_col, sample_cols)

    # Map non-symbol identifiers to gene symbols; symbols pass straight through.
    symbol_map = None
    if id_type in ("entrez", "ensembl"):
        symbol_map = geo_loader.load_symbol_map(
            req.species, id_type, cache_dir=settings.geo_cache_dir
        )
    return counts, symbol_map


def _counts_de_sync(counts, symbol_map, req: CountRunRequest):
    """Stage 2 (CPU): run the DESeq2 comparison."""
    de = geo_de.run_deseq2_matrix(
        counts, req.case_samples, req.control_samples, symbol_map=symbol_map, n_cpus=1
    )
    if de.empty:
        raise geo_de.DEComputationError(
            "DESeq2 produced no genes with usable symbols. Check the gene-id column "
            "and species."
        )
    return de


def _counts_finish_sync(de, req: CountRunRequest) -> dict:
    """Stage 3: write the DE table to a temp CSV and run the standard pipeline."""
    group_name = req.group_name or Path(req.filename).stem
    upload_dir = Path(settings.upload_dir)
    upload_dir.mkdir(parents=True, exist_ok=True)
    csv_path = upload_dir / f"counts_de_{os.getpid()}_{Path(req.filename).stem}.csv"
    de.to_csv(csv_path, index=False)

    try:
        return run_pipeline(
            file_path=str(csv_path),
            species=req.species,
            reactome_ver=req.reactome_ver,
            padj_thresh=req.padj_thresh,
            group_name=group_name,
        )
    finally:
        try:
            os.unlink(csv_path)
        except OSError:
            pass
