"""Analysis endpoints: upload, run, status, results, cross-compare, gene concordance."""

import asyncio
import io
import logging
import os
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd
from fastapi import APIRouter, Depends, HTTPException, Query, UploadFile
from fastapi.responses import StreamingResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.database import async_session, get_db
from app.dependencies import get_current_user
from app.models.analysis_job import AnalysisJob
from app.models.user import User
from app.pipeline.cross_compare import (
    aggregate_gene_concordance,
    aggregate_sp_concordance,
    build_comparison_table,
    compute_correlations,
    compute_gene_concordance,
    compute_membership_concordance,
    compute_top_differences,
    format_comparison_export,
    format_concordance_export,
)
from app.pipeline.reactome_loader import super_pathway_membership
from app.pipeline.runner import ProgressCallback, run_pipeline
from app.schemas import (
    AnalysisListItem,
    AnalysisParams,
    AnalysisRenameRequest,
    AnalysisResultsOut,
    AnalysisStatusOut,
    CrossCompareRequest,
    CrossCompareResponse,
    GeneConcordanceRequest,
    GeneConcordanceResponse,
    MembershipConcordanceResponse,
    MessageResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/analysis", tags=["analysis"])


@router.get("/me", response_model=list[AnalysisListItem])
async def list_my_analyses(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Slim metadata for every analysis the current user owns, newest first.

    Used by the My Analyses page and the on-boot store hydration. Excludes
    the heavy ``result_json`` payload; clients fetch full results lazily via
    ``GET /analysis/{id}/results`` when the user actually opens an analysis.
    """
    result = await db.execute(
        select(AnalysisJob)
        .where(AnalysisJob.user_id == user.id)
        .order_by(AnalysisJob.id.desc())
    )
    jobs = result.scalars().all()

    items: list[AnalysisListItem] = []
    for job in jobs:
        rj = job.result_json or {}
        summary = rj.get("summary") or {}
        items.append(AnalysisListItem(
            id=job.id,
            filename=job.filename,
            label=job.label,
            group_name=_extract_group_name(job),
            species=job.species,
            reactome_ver=job.reactome_ver,
            padj_thresh=job.padj_thresh,
            status=job.status,
            n_pathways_quality_gate=summary.get("n_pathways_quality_gate"),
            n_pathways_stage2=summary.get("n_pathways_stage2"),
            n_input_genes_total=summary.get("n_input_genes_total"),
            has_de_genes=bool(rj.get("de_genes")),
            created_at=job.created_at,
            completed_at=job.completed_at,
        ))
    return items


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


@router.patch("/{job_id}", response_model=AnalysisListItem)
async def rename_analysis(
    job_id: int,
    req: AnalysisRenameRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Set (or clear, with null/empty) a job's user-facing label."""
    result = await db.execute(
        select(AnalysisJob).where(
            AnalysisJob.id == job_id, AnalysisJob.user_id == user.id
        )
    )
    job = result.scalar_one_or_none()
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")

    label = (req.label or "").strip()
    job.label = label or None
    await db.commit()
    await db.refresh(job)

    rj = job.result_json or {}
    summary = rj.get("summary") or {}
    return AnalysisListItem(
        id=job.id,
        filename=job.filename,
        label=job.label,
        group_name=_extract_group_name(job),
        species=job.species,
        reactome_ver=job.reactome_ver,
        padj_thresh=job.padj_thresh,
        status=job.status,
        n_pathways_quality_gate=summary.get("n_pathways_quality_gate"),
        n_pathways_stage2=summary.get("n_pathways_stage2"),
        n_input_genes_total=summary.get("n_input_genes_total"),
        has_de_genes=bool(rj.get("de_genes")),
        created_at=job.created_at,
        completed_at=job.completed_at,
    )


@router.delete("/{job_id}", response_model=MessageResponse)
async def delete_analysis(
    job_id: int,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Permanently delete one of the user's analysis jobs."""
    result = await db.execute(
        select(AnalysisJob).where(
            AnalysisJob.id == job_id, AnalysisJob.user_id == user.id
        )
    )
    job = result.scalar_one_or_none()
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")

    await db.delete(job)
    await db.commit()
    return MessageResponse(message=f"Deleted analysis {job_id}")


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


# ---------------------------------------------------------------------------
# Cross-compare + Gene concordance endpoints
# ---------------------------------------------------------------------------

async def _load_completed_job(
    job_id: int, user: User, db: AsyncSession
) -> AnalysisJob:
    """Fetch a job belonging to the user and verify it's complete with results."""
    result = await db.execute(
        select(AnalysisJob).where(
            AnalysisJob.id == job_id,
            AnalysisJob.user_id == user.id,
        )
    )
    job = result.scalar_one_or_none()
    if not job:
        raise HTTPException(status_code=404, detail=f"Job {job_id} not found")
    if job.status != "complete":
        raise HTTPException(
            status_code=400,
            detail=f"Job {job_id} is not complete (status: {job.status})",
        )
    if not job.result_json:
        raise HTTPException(
            status_code=400,
            detail=f"Job {job_id} has no results stored",
        )
    return job


def _extract_group_name(job: AnalysisJob) -> str:
    """Job's group name as it appears in summary rows; falls back to filename stem.

    result_json is None for running/errored jobs, so guard before indexing.
    """
    rows = (job.result_json or {}).get("summary_filtered") or []
    if rows and "group" in rows[0]:
        return rows[0]["group"]
    return Path(job.filename).stem


def _build_pair_inputs(
    job_x: AnalysisJob, job_y: AnalysisJob
) -> tuple[str, str, pd.DataFrame, dict[str, pd.DataFrame]]:
    """Combine two completed jobs into the (group_x, group_y, pathway_data, de_data_std)
    quadruple expected by cross_compare functions.

    pathway_data uses summary_stage2: the pipeline's prioritized output (Stage 2).
    Cross-compare math operates on pathways significant in at least one of the groups.
    """
    group_x = _extract_group_name(job_x)
    group_y = _extract_group_name(job_y)
    if group_x == group_y:
        raise HTTPException(
            status_code=400,
            detail="Cannot cross-compare a group against itself",
        )

    rows_x = job_x.result_json.get("summary_stage2") or []
    rows_y = job_y.result_json.get("summary_stage2") or []
    pathway_data = pd.DataFrame(rows_x + rows_y)
    if pathway_data.empty:
        raise HTTPException(
            status_code=400,
            detail="Neither job has any prioritized pathways (summary_stage2 is empty)",
        )

    de_x_rows = job_x.result_json.get("de_genes")
    de_y_rows = job_y.result_json.get("de_genes")
    if de_x_rows is None or de_y_rows is None:
        raise HTTPException(
            status_code=409,
            detail=(
                "One or both jobs were run before de_genes were persisted. "
                "Re-run the analysis to enable cross-compare."
            ),
        )

    de_data_std = {
        group_x: pd.DataFrame(de_x_rows),
        group_y: pd.DataFrame(de_y_rows),
    }
    return group_x, group_y, pathway_data, de_data_std


def _df_to_records(df: pd.DataFrame) -> list[dict]:
    """JSON-safe records: replace NaN/inf with None."""
    return df.replace({np.nan: None, np.inf: None, -np.inf: None}).to_dict(orient="records")


@router.post("/cross-compare", response_model=CrossCompareResponse)
async def cross_compare(
    req: CrossCompareRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Pathway-level pairwise comparison: pivot, correlations, top differences."""
    job_x = await _load_completed_job(req.job_x_id, user, db)
    job_y = await _load_completed_job(req.job_y_id, user, db)
    group_x, group_y, pathway_data, _ = _build_pair_inputs(job_x, job_y)

    comparison = build_comparison_table(pathway_data, group_x, group_y, req.metric)
    correlations = compute_correlations(comparison)
    top_diff = compute_top_differences(comparison, n_top=req.n_top)

    return CrossCompareResponse(
        group_x=group_x,
        group_y=group_y,
        metric=req.metric,
        comparison_table=_df_to_records(comparison),
        correlations=_df_to_records(correlations),
        top_differences=_df_to_records(top_diff),
    )


@router.post("/gene-concordance", response_model=GeneConcordanceResponse)
async def gene_concordance(
    req: GeneConcordanceRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Gene-level GCS for two completed jobs, with pathway- and SP-level rollups."""
    job_x = await _load_completed_job(req.job_x_id, user, db)
    job_y = await _load_completed_job(req.job_y_id, user, db)
    group_x, group_y, pathway_data, de_data_std = _build_pair_inputs(job_x, job_y)

    gene_gcs = compute_gene_concordance(pathway_data, de_data_std, group_x, group_y)
    pw_agg = aggregate_gene_concordance(gene_gcs)
    sp_agg = aggregate_sp_concordance(gene_gcs)
    n_shared = int(gene_gcs["pathway"].nunique()) if not gene_gcs.empty else 0

    return GeneConcordanceResponse(
        group_x=group_x,
        group_y=group_y,
        n_shared_pathways=n_shared,
        gene_concordance=_df_to_records(gene_gcs),
        pathway_aggregate=_df_to_records(pw_agg),
        sp_aggregate=_df_to_records(sp_agg),
    )


@router.post("/gene-concordance/membership", response_model=MembershipConcordanceResponse)
async def gene_concordance_membership(
    req: GeneConcordanceRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Cross-dataset gene concordance by Reactome super-pathway membership.

    Compares the two jobs' DE tables against super-pathway gene membership,
    independent of either pipeline's prioritized pathways; so two comparisons
    from different datasets (or species, matched by gene symbol) still compare.
    """
    job_x = await _load_completed_job(req.job_x_id, user, db)
    job_y = await _load_completed_job(req.job_y_id, user, db)

    de_x_rows = (job_x.result_json or {}).get("de_genes")
    de_y_rows = (job_y.result_json or {}).get("de_genes")
    if not de_x_rows or not de_y_rows:
        raise HTTPException(
            status_code=409,
            detail="One or both jobs were run before per-gene DE was persisted. Re-run to compare.",
        )
    de_x = pd.DataFrame(de_x_rows)
    de_y = pd.DataFrame(de_y_rows)

    # Reference Reactome = job X's; genes match case-insensitively across species.
    membership = await asyncio.to_thread(
        super_pathway_membership, job_x.species, job_x.reactome_ver
    )
    gene_rows, sp_summary, overall = await asyncio.to_thread(
        compute_membership_concordance, de_x, de_y, membership
    )

    group_x, group_y = _extract_group_name(job_x), _extract_group_name(job_y)
    return MembershipConcordanceResponse(
        group_x=group_x,
        group_y=group_y,
        reference_species=job_x.species,
        reference_version=job_x.reactome_ver,
        cross_species=job_x.species != job_y.species,
        cross_version=job_x.reactome_ver != job_y.reactome_ver,
        overall=overall,
        super_pathways=sp_summary,
        genes=gene_rows,
    )


def _csv_response(df: pd.DataFrame, filename: str) -> StreamingResponse:
    buf = io.StringIO()
    df.to_csv(buf, index=False)
    buf.seek(0)
    return StreamingResponse(
        iter([buf.getvalue()]),
        media_type="text/csv",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


@router.get("/cross-compare/export.csv")
async def cross_compare_export(
    job_x_id: int = Query(...),
    job_y_id: int = Query(...),
    metric: str = Query("afc", pattern=r"^(afc|agr|gene_ratio)$"),
    metric_label: str = Query("AFC"),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """CSV: pathway comparison table with trailing correlation summary rows."""
    job_x = await _load_completed_job(job_x_id, user, db)
    job_y = await _load_completed_job(job_y_id, user, db)
    group_x, group_y, pathway_data, _ = _build_pair_inputs(job_x, job_y)

    comparison = build_comparison_table(pathway_data, group_x, group_y, metric)
    correlations = compute_correlations(comparison)
    export_df = format_comparison_export(comparison, correlations, group_x, group_y, metric_label)
    safe_x = group_x.replace("/", "_")
    safe_y = group_y.replace("/", "_")
    return _csv_response(
        export_df, f"cross_compare_{safe_x}_vs_{safe_y}_{metric}.csv"
    )


@router.get("/gene-concordance/export.csv")
async def gene_concordance_export(
    job_x_id: int = Query(...),
    job_y_id: int = Query(...),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """CSV: gene-level concordance scores, sortable in Excel."""
    job_x = await _load_completed_job(job_x_id, user, db)
    job_y = await _load_completed_job(job_y_id, user, db)
    group_x, group_y, pathway_data, de_data_std = _build_pair_inputs(job_x, job_y)

    gene_gcs = compute_gene_concordance(pathway_data, de_data_std, group_x, group_y)
    export_df = format_concordance_export(gene_gcs, group_x, group_y)
    safe_x = group_x.replace("/", "_")
    safe_y = group_y.replace("/", "_")
    return _csv_response(
        export_df, f"gene_concordance_{safe_x}_vs_{safe_y}.csv"
    )
