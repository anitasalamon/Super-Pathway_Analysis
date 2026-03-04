"""Analysis endpoints: upload, run, status, results."""

import asyncio
import logging
import os
from datetime import datetime, timezone
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException, UploadFile
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.database import async_session, get_db
from app.dependencies import get_current_user
from app.models.analysis_job import AnalysisJob
from app.models.user import User
from app.pipeline.runner import ProgressCallback, run_pipeline
from app.schemas import AnalysisParams, AnalysisResultsOut, AnalysisStatusOut, MessageResponse

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/analysis", tags=["analysis"])


@router.post("/upload", response_model=MessageResponse)
async def upload_file(
    file: UploadFile,
    user: User = Depends(get_current_user),
):
    """Accept a CSV/TSV file upload and save to temp storage."""
    if not file.filename:
        raise HTTPException(status_code=400, detail="No file provided")

    upload_dir = Path(settings.upload_dir)
    upload_dir.mkdir(parents=True, exist_ok=True)

    # Save with user-specific prefix to avoid collisions
    safe_name = f"{user.id}_{file.filename}"
    dest = upload_dir / safe_name
    content = await file.read()

    with open(dest, "wb") as f:
        f.write(content)

    return MessageResponse(message=f"File uploaded: {file.filename}")


@router.post("/run", response_model=AnalysisStatusOut)
async def run_analysis(
    params: AnalysisParams,
    filename: str,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Start an analysis job. Dispatches to background thread."""
    # Verify uploaded file exists
    safe_name = f"{user.id}_{filename}"
    file_path = Path(settings.upload_dir) / safe_name
    if not file_path.exists():
        raise HTTPException(status_code=404, detail=f"File not found: {filename}")

    # Create job record
    job = AnalysisJob(
        user_id=user.id,
        filename=filename,
        species=params.species,
        reactome_ver=params.reactome_ver,
        padj_thresh=params.padj_thresh,
        status="running",
        progress_pct=0,
    )
    db.add(job)
    await db.commit()
    await db.refresh(job)

    # Dispatch to background
    asyncio.create_task(_run_job(job.id, str(file_path), params))

    return AnalysisStatusOut.model_validate(job)


@router.get("/{job_id}/status", response_model=AnalysisStatusOut)
async def get_status(
    job_id: int,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Get analysis job status and progress."""
    result = await db.execute(
        select(AnalysisJob).where(
            AnalysisJob.id == job_id,
            AnalysisJob.user_id == user.id,
        )
    )
    job = result.scalar_one_or_none()
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")

    return AnalysisStatusOut.model_validate(job)


@router.get("/{job_id}/results", response_model=AnalysisResultsOut)
async def get_results(
    job_id: int,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Get analysis results (only available when status=complete)."""
    result = await db.execute(
        select(AnalysisJob).where(
            AnalysisJob.id == job_id,
            AnalysisJob.user_id == user.id,
        )
    )
    job = result.scalar_one_or_none()
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")

    if job.status != "complete":
        raise HTTPException(
            status_code=400,
            detail=f"Job is not complete (status: {job.status})",
        )

    return AnalysisResultsOut(
        id=job.id,
        filename=job.filename,
        species=job.species,
        reactome_ver=job.reactome_ver,
        padj_thresh=job.padj_thresh,
        status=job.status,
        results=job.result_json,
        created_at=job.created_at,
        completed_at=job.completed_at,
    )


async def _run_job(job_id: int, file_path: str, params: AnalysisParams):
    """Background task: run the pipeline and update job record."""
    progress = ProgressCallback()

    try:
        result = await asyncio.to_thread(
            run_pipeline,
            file_path=file_path,
            species=params.species,
            reactome_ver=params.reactome_ver,
            padj_thresh=params.padj_thresh,
            group_name=params.group_name,
            progress=progress,
        )

        async with async_session() as db:
            res = await db.execute(
                select(AnalysisJob).where(AnalysisJob.id == job_id)
            )
            job = res.scalar_one()
            job.status = "complete"
            job.progress_pct = 100
            job.result_json = result
            job.completed_at = datetime.now(timezone.utc)
            await db.commit()

    except Exception as e:
        logger.exception("Analysis job %d failed", job_id)
        async with async_session() as db:
            res = await db.execute(
                select(AnalysisJob).where(AnalysisJob.id == job_id)
            )
            job = res.scalar_one()
            job.status = "error"
            job.error = str(e)
            job.completed_at = datetime.now(timezone.utc)
            await db.commit()

    finally:
        # Clean up uploaded file
        try:
            os.unlink(file_path)
        except OSError:
            pass
