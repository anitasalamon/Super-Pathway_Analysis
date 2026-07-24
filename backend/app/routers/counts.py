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
import uuid
from datetime import datetime, timezone
from functools import lru_cache
from pathlib import Path

import pandas as pd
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
    GeneExpressionRequest,
    GeneExpressionResponse,
    GenesRequest,
    GenesResponse,
    SampleInfoPreviewRequest,
    SampleInfoPreviewResponse,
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


@router.post("/sample-info/preview", response_model=SampleInfoPreviewResponse)
async def sample_info_preview(
    req: SampleInfoPreviewRequest,
    user: User = Depends(get_current_user),
):
    """Parse an uploaded sample-info table for the multi-variable group builder."""
    path = _uploaded_path(user, req.filename)
    try:
        info = await asyncio.to_thread(
            count_matrix.preview_sample_info, str(path), req.sample_id_col
        )
    except count_matrix.CountMatrixError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    return SampleInfoPreviewResponse(filename=req.filename, **info)


@lru_cache(maxsize=4)
def _normalized_counts(counts_path: str, gene_col: str, mtime: float) -> pd.DataFrame:
    """DESeq2-normalized counts for a file, cached (mtime keys cache invalidation)."""
    preview = count_matrix.preview_count_matrix(counts_path, gene_col)
    counts, _ = count_matrix.load_count_matrix(
        counts_path, preview["gene_col"], preview["sample_columns"]
    )
    return geo_de.deseq2_normalized_counts(counts)


def _gene_expression_sync(counts_path: str, si_path: str, req: GeneExpressionRequest) -> dict:
    normed = _normalized_counts(counts_path, req.gene_col, os.path.getmtime(counts_path))

    sample_info = count_matrix.load_sample_info(si_path, id_col=req.sample_id_col)
    if req.group_col not in sample_info.columns:
        raise count_matrix.CountMatrixError(
            f"Group column '{req.group_col}' not in the sample-info table."
        )

    # Samples present in both the matrix and the sample-info, in sample-info order.
    matched = [s for s in sample_info.index if s in normed.columns]
    if not matched:
        raise count_matrix.CountMatrixError(
            "No samples matched between the count matrix and the sample-info table."
        )
    group_of = {s: str(sample_info.loc[s, req.group_col]) for s in matched}
    seen, groups = set(), []
    for s in matched:
        if group_of[s] not in seen:
            seen.add(group_of[s])
            groups.append(group_of[s])

    # Case-insensitive gene lookup; collect found series + missing genes.
    lower = {g.lower(): g for g in normed.index}
    series, not_found = [], []
    for raw in req.genes:
        match = lower.get(raw.strip().lower())
        if match is None:
            not_found.append(raw)
            continue
        row = normed.loc[match]
        points = [
            {"sample_id": s, "group": group_of[s], "value": float(row[s])} for s in matched
        ]
        series.append({"gene": match, "points": points})

    if not series:
        hits = []
        for raw in req.genes:
            hits += [g for g in normed.index if g.lower().startswith(raw.strip().lower())][:4]
        raise count_matrix.CountMatrixError(
            f"None of the requested genes were found: {', '.join(req.genes)}."
            + (f" Did you mean: {', '.join(sorted(set(hits))[:8])}?" if hits else "")
        )
    return {
        "group_col": req.group_col,
        "groups": groups,
        "series": series,
        "not_found": not_found,
    }


@router.post("/genes", response_model=GenesResponse)
async def list_genes(
    req: GenesRequest,
    user: User = Depends(get_current_user),
):
    """All gene identifiers in a count matrix, for the gene-expression autocomplete."""
    counts_path = str(_uploaded_path(user, req.counts_filename))
    normed = await asyncio.to_thread(
        _normalized_counts, counts_path, req.gene_col, os.path.getmtime(counts_path)
    )
    return GenesResponse(genes=sorted(normed.index.astype(str).tolist()))


@router.post("/gene-expression", response_model=GeneExpressionResponse)
async def gene_expression(
    req: GeneExpressionRequest,
    user: User = Depends(get_current_user),
):
    """One gene's DESeq2-normalized counts across a sample-info grouping, for plotting."""
    counts_path = str(_uploaded_path(user, req.counts_filename))
    si_path = str(_uploaded_path(user, req.sample_info_filename))
    try:
        result = await asyncio.to_thread(_gene_expression_sync, counts_path, si_path, req)
    except count_matrix.CountMatrixError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    return GeneExpressionResponse(**result)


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

    sample_info_path = None
    if req.covariates and not req.sample_info_filename:
        raise HTTPException(
            status_code=400,
            detail="Covariates require an uploaded sample-info table.",
        )
    if req.sample_info_filename:
        sample_info_path = str(_uploaded_path(user, req.sample_info_filename))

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

    asyncio.create_task(_run_counts_job(job.id, str(path), sample_info_path, req))
    return AnalysisStatusOut.model_validate(job)


async def _run_counts_job(
    job_id: int, file_path: str, sample_info_path: str | None, req: CountRunRequest
):
    """Background task: parse matrix -> DESeq2 -> run_pipeline -> persist.

    Progress milestones: 20 (parsing) -> 40 (DESeq2) -> 85 (enrichment) -> 100.
    """
    try:
        await set_progress(job_id, 20)
        counts, symbol_map, covariates = await asyncio.to_thread(
            _counts_prepare_sync, file_path, sample_info_path, req
        )

        await set_progress(job_id, 40)
        de = await asyncio.to_thread(_counts_de_sync, counts, symbol_map, covariates, req)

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
    # Note: the uploaded counts + sample-info files are intentionally kept so the
    # user can run additional contrasts and plot gene expression on the same
    # loaded dataset without re-uploading. Only the transient DE CSV is removed.


def _counts_prepare_sync(file_path: str, sample_info_path: str | None, req: CountRunRequest):
    """Stage 1: load the matrix, build the id->symbol map, and covariate table."""
    sample_cols = list(dict.fromkeys([*req.case_samples, *req.control_samples]))
    counts, id_type = count_matrix.load_count_matrix(file_path, req.gene_col, sample_cols)

    # Map non-symbol identifiers to gene symbols; symbols pass straight through.
    symbol_map = None
    if id_type in ("entrez", "ensembl"):
        symbol_map = geo_loader.load_symbol_map(
            req.species, id_type, cache_dir=settings.geo_cache_dir
        )

    # Covariate values come from the sample-info table (subset to selected columns).
    covariates = None
    if req.covariates:
        if not sample_info_path:
            raise geo_de.DEComputationError("Covariates require a sample-info table.")
        sample_info = count_matrix.load_sample_info(sample_info_path, id_col=req.sample_id_col)
        missing = [c for c in req.covariates if c not in sample_info.columns]
        if missing:
            raise geo_de.DEComputationError(
                f"Covariate column(s) not in the sample-info table: {missing}"
            )
        covariates = sample_info[req.covariates]
    return counts, symbol_map, covariates


def _counts_de_sync(counts, symbol_map, covariates, req: CountRunRequest):
    """Stage 2 (CPU): run the DESeq2 comparison."""
    de = geo_de.run_deseq2_matrix(
        counts, req.case_samples, req.control_samples,
        symbol_map=symbol_map, covariates=covariates, n_cpus=1,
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
    # Unique per invocation: two concurrent contrasts on the SAME staged file
    # (e.g. "run another contrast on this dataset", or two quick runs) would
    # otherwise share a path keyed only by pid+filename and clobber each other's
    # DE table, silently giving one job the other's results.
    csv_path = upload_dir / f"counts_de_{uuid.uuid4().hex}.csv"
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
