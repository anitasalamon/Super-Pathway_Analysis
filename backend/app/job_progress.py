"""Persist coarse progress for long-running analysis jobs.

GEO / count-matrix runs do their heavy work (fetch, DESeq2 fit, enrichment) in
worker threads. Writing a progress_pct at each milestone lets the frontend show a
real bar instead of a fake 0→100 jump during the ~30–90s DESeq2 fit.
"""

from sqlalchemy import select

from app.database import async_session
from app.models.analysis_job import AnalysisJob


async def set_progress(job_id: int, pct: int) -> None:
    """Update a running job's progress_pct (best-effort; ignores missing jobs)."""
    async with async_session() as db:
        job = (
            await db.execute(select(AnalysisJob).where(AnalysisJob.id == job_id))
        ).scalar_one_or_none()
        if job is None:
            return
        job.progress_pct = pct
        await db.commit()
