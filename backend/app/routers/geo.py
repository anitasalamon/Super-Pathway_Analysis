"""GEO import endpoints: look up a public series, then run DESeq2 -> pipeline.

Flow:
  POST /geo/fetch  {accession, species}
      -> counts availability + parsed sample table (for group assignment)
  POST /geo/run    {accession, species, reactome_ver, padj_thresh, groups...}
      -> DESeq2 between the two groups -> DE table -> standard run_pipeline

The run reuses the AnalysisJob machinery, so a GEO-derived analysis appears in
My Analyses and works with cross-compare exactly like an uploaded file.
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
from app.pipeline import geo_de, geo_loader
from app.pipeline.runner import run_pipeline
from app.schemas import (
    AnalysisStatusOut,
    GeoFetchRequest,
    GeoFetchResponse,
    GeoRunRequest,
    GeoSample,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/geo", tags=["geo"])


@router.post("/fetch", response_model=GeoFetchResponse)
async def geo_fetch(
    req: GeoFetchRequest,
    user: User = Depends(get_current_user),
):
    """Resolve a GEO series to its sample table and report counts availability.

    Network work runs in a thread so the event loop stays responsive.
    """
    try:
        accession = geo_loader.normalize_accession(req.accession)
    except geo_loader.GeoFetchError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    try:
        available, meta = await asyncio.to_thread(
            _fetch_sync, accession, req.species
        )
    except geo_loader.GeoFetchError as exc:
        raise HTTPException(status_code=502, detail=str(exc)) from exc

    samples = [
        GeoSample(
            gsm=row["gsm"],
            title=row.get("title", ""),
            source_name=row.get("source_name", ""),
            characteristics={k: row[k] for k in meta["char_keys"] if row.get(k)},
        )
        for row in meta["rows"]
    ]
    return GeoFetchResponse(
        accession=accession,
        species=req.species,
        counts_available=available,
        n_samples=len(samples),
        characteristic_keys=meta["char_keys"],
        samples=samples,
    )


def _fetch_sync(accession: str, species: str):
    """Blocking half of /fetch: availability probe + series-matrix parse."""
    with geo_loader._new_client() as client:
        available = geo_loader.counts_available(accession, species, client=client)
        meta_df = geo_loader.fetch_sample_metadata(accession, client=client)
    char_keys = [c for c in meta_df.columns if c not in ("gsm", "title", "source_name")]
    return available, {"rows": meta_df.to_dict(orient="records"), "char_keys": char_keys}


@router.post("/run", response_model=AnalysisStatusOut)
async def geo_run(
    req: GeoRunRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Kick off a GEO-based analysis (DESeq2 -> pipeline) as a background job."""
    try:
        accession = geo_loader.normalize_accession(req.accession)
    except geo_loader.GeoFetchError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    overlap = set(req.case_samples) & set(req.control_samples)
    if overlap:
        raise HTTPException(
            status_code=400,
            detail=f"Samples cannot be in both groups: {sorted(overlap)}",
        )

    job = AnalysisJob(
        user_id=user.id,
        filename=f"{accession} (GEO)",
        species=req.species,
        reactome_ver=req.reactome_ver,
        padj_thresh=req.padj_thresh,
        status="running",
        progress_pct=0,
    )
    db.add(job)
    await db.commit()
    await db.refresh(job)

    asyncio.create_task(_run_geo_job(job.id, accession, req))
    return AnalysisStatusOut.model_validate(job)


async def _run_geo_job(job_id: int, accession: str, req: GeoRunRequest):
    """Background task: fetch counts -> DESeq2 -> run_pipeline -> persist.

    Progress milestones: 10 (fetching) -> 35 (DESeq2) -> 80 (enrichment) -> 100.
    """
    try:
        await set_progress(job_id, 10)
        counts, annotation, covariates = await asyncio.to_thread(_geo_fetch_sync, accession, req)

        await set_progress(job_id, 35)
        de = await asyncio.to_thread(_geo_de_sync, counts, annotation, covariates, req)

        await set_progress(job_id, 80)
        result = await asyncio.to_thread(_geo_finish_sync, de, accession, req)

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
        logger.exception("GEO analysis job %d failed", job_id)
        async with async_session() as db:
            job = (await db.execute(
                select(AnalysisJob).where(AnalysisJob.id == job_id)
            )).scalar_one()
            job.status = "error"
            job.error = str(exc)
            job.completed_at = datetime.now(timezone.utc)
            await db.commit()


def _geo_fetch_sync(accession: str, req: GeoRunRequest):
    """Stage 1 (network): fetch counts, annotation, and any covariate values."""
    with geo_loader._new_client() as client:
        counts = geo_loader.fetch_counts(accession, req.species, client=client)
        annotation = geo_loader.fetch_annotation(
            req.species, cache_dir=settings.geo_cache_dir, client=client
        )
        covariates = None
        if req.covariates:
            meta = geo_loader.fetch_sample_metadata(accession, client=client)
            missing = [c for c in req.covariates if c not in meta.columns]
            if missing:
                raise geo_de.DEComputationError(
                    f"Requested covariate(s) not found in {accession} metadata: {missing}"
                )
            covariates = meta.set_index("gsm")[req.covariates]
    return counts, annotation, covariates


def _geo_de_sync(counts, annotation, covariates, req: GeoRunRequest):
    """Stage 2 (CPU): run the DESeq2 comparison."""
    de = geo_de.run_deseq2(
        counts, req.case_samples, req.control_samples, annotation,
        covariates=covariates, n_cpus=1,
    )
    if de.empty:
        raise geo_de.DEComputationError(
            "DESeq2 produced no genes with mappable symbols for these groups."
        )
    return de


def _geo_finish_sync(de, accession: str, req: GeoRunRequest) -> dict:
    """Stage 3: write the DE table to a temp CSV and run the standard pipeline."""
    group_name = req.group_name or accession
    upload_dir = Path(settings.upload_dir)
    upload_dir.mkdir(parents=True, exist_ok=True)
    csv_path = upload_dir / f"geo_{accession}_{os.getpid()}.csv"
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
