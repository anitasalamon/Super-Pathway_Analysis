from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import Date, cast, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.audit import log_audit
from app.database import get_db
from app.dependencies import get_current_user, require_admin
from app.models.scan import ScanLog
from app.models.session import Session
from app.models.user import User
from app.schemas import (
    MessageResponse,
    MetricsOut,
    ScanCreateRequest,
    ScanOut,
    ScanUpdateRequest,
)
from app.schemas.scan import DailyScanCount, ScanStatusCount, TopUser

router = APIRouter(prefix="/scans", tags=["scans"])


@router.post("", response_model=ScanOut, status_code=201)
async def create_scan(
    body: ScanCreateRequest,
    request: Request,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    scan = ScanLog(
        user_id=user.id,
        filename=body.filename,
        species=body.species,
        reactome_ver=body.reactome_ver,
        padj_thresh=body.padj_thresh,
        status="running",
    )
    db.add(scan)
    await db.flush()

    forwarded = request.headers.get("x-forwarded-for")
    ip = forwarded.split(",")[0].strip() if forwarded else (request.client.host if request.client else None)
    await log_audit(db, "scan_started", actor=user, ip=ip, detail=body.filename)

    await db.commit()
    await db.refresh(scan)
    return ScanOut.model_validate(scan)


@router.put("/{scan_id}", response_model=ScanOut)
async def update_scan(
    scan_id: int,
    body: ScanUpdateRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(ScanLog).where(ScanLog.id == scan_id, ScanLog.user_id == user.id)
    )
    scan = result.scalar_one_or_none()
    if not scan:
        raise HTTPException(status_code=404, detail="Scan not found")

    if body.status is not None:
        scan.status = body.status
        if body.status in ("complete", "error"):
            scan.completed_at = datetime.now(timezone.utc)
            await log_audit(
                db, "scan_completed", actor=user,
                detail=f"{scan.filename} — {body.status}",
            )
    if body.pathway_count is not None:
        scan.pathway_count = body.pathway_count
    if body.de_gene_count is not None:
        scan.de_gene_count = body.de_gene_count
    if body.error_message is not None:
        scan.error_message = body.error_message

    await db.commit()
    await db.refresh(scan)
    return ScanOut.model_validate(scan)


@router.get("/me", response_model=list[ScanOut])
async def my_scans(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(ScanLog)
        .where(ScanLog.user_id == user.id)
        .order_by(ScanLog.created_at.desc())
    )
    return [ScanOut.model_validate(s) for s in result.scalars().all()]


@router.get("", response_model=list[ScanOut])
async def all_scans(
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(ScanLog).order_by(ScanLog.created_at.desc()).limit(500)
    )
    return [ScanOut.model_validate(s) for s in result.scalars().all()]


@router.get("/metrics", response_model=MetricsOut)
async def get_metrics(
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    today_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
    seven_days_ago = now - timedelta(days=7)
    thirty_days_ago = now - timedelta(days=30)

    total_users = await db.scalar(select(func.count(User.id))) or 0
    total_scans = await db.scalar(select(func.count(ScanLog.id))) or 0
    active_sessions = await db.scalar(
        select(func.count(Session.id)).where(Session.expires_at > now)
    ) or 0
    scans_today = await db.scalar(
        select(func.count(ScanLog.id)).where(ScanLog.created_at >= today_start)
    ) or 0

    # Signup counts
    signups_7d = await db.scalar(
        select(func.count(User.id)).where(User.created_at >= seven_days_ago)
    ) or 0
    signups_30d = await db.scalar(
        select(func.count(User.id)).where(User.created_at >= thirty_days_ago)
    ) or 0

    # Daily scan counts for last 30 days
    daily_result = await db.execute(
        select(
            cast(ScanLog.created_at, Date).label("date"),
            func.count(ScanLog.id).label("count"),
        )
        .where(ScanLog.created_at >= thirty_days_ago)
        .group_by(cast(ScanLog.created_at, Date))
        .order_by(cast(ScanLog.created_at, Date))
    )
    daily_counts = [
        DailyScanCount(date=str(row.date), count=row.count)
        for row in daily_result.all()
    ]

    # Daily signup trend for last 30 days
    signup_result = await db.execute(
        select(
            cast(User.created_at, Date).label("date"),
            func.count(User.id).label("count"),
        )
        .where(User.created_at >= thirty_days_ago)
        .group_by(cast(User.created_at, Date))
        .order_by(cast(User.created_at, Date))
    )
    daily_signups = [
        DailyScanCount(date=str(row.date), count=row.count)
        for row in signup_result.all()
    ]

    # Scan status breakdown
    status_result = await db.execute(
        select(ScanLog.status, func.count(ScanLog.id).label("count"))
        .group_by(ScanLog.status)
    )
    scan_status_counts = [
        ScanStatusCount(status=row.status, count=row.count)
        for row in status_result.all()
    ]

    # Top 10 users by scan count
    top_result = await db.execute(
        select(User.email, func.count(ScanLog.id).label("scan_count"))
        .join(ScanLog, User.id == ScanLog.user_id)
        .group_by(User.email)
        .order_by(func.count(ScanLog.id).desc())
        .limit(10)
    )
    top_users = [
        TopUser(email=row.email, scan_count=row.scan_count)
        for row in top_result.all()
    ]

    return MetricsOut(
        total_users=total_users,
        total_scans=total_scans,
        active_sessions=active_sessions,
        scans_today=scans_today,
        signups_7d=signups_7d,
        signups_30d=signups_30d,
        daily_counts=daily_counts,
        daily_signups=daily_signups,
        top_users=top_users,
        scan_status_counts=scan_status_counts,
    )
