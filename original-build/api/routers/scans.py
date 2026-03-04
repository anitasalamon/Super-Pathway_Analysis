from datetime import datetime, timezone, timedelta

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, cast, Date
from sqlalchemy.orm import Session

from database import get_db
from db_models import User, ScanLog, Session as SessionModel
from dependencies import get_current_user, require_admin
from models import MetricsOut, MessageResponse, ScanCreateRequest, ScanOut, ScanUpdateRequest

router = APIRouter(prefix="/scans", tags=["scans"])


@router.post("", response_model=ScanOut, status_code=201)
def create_scan(
    body: ScanCreateRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scan = ScanLog(
        user_id=user.id,
        filename=body.filename,
        species=body.species,
        reactome_ver=body.reactome_ver,
        padj_thresh=body.padj_thresh,
    )
    db.add(scan)
    db.commit()
    db.refresh(scan)
    return ScanOut.model_validate(scan)


@router.put("/{scan_id}", response_model=ScanOut)
def update_scan(
    scan_id: int,
    body: ScanUpdateRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scan = db.query(ScanLog).filter(ScanLog.id == scan_id, ScanLog.user_id == user.id).first()
    if not scan:
        raise HTTPException(status_code=404, detail="Scan not found")

    scan.status = body.status
    if body.pathway_count is not None:
        scan.pathway_count = body.pathway_count
    if body.de_gene_count is not None:
        scan.de_gene_count = body.de_gene_count
    if body.error_message is not None:
        scan.error_message = body.error_message
    if body.status in ("complete", "error"):
        scan.completed_at = datetime.now(timezone.utc)

    db.commit()
    db.refresh(scan)
    return ScanOut.model_validate(scan)


@router.get("/me", response_model=list[ScanOut])
def get_my_scans(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scans = (
        db.query(ScanLog)
        .filter(ScanLog.user_id == user.id)
        .order_by(ScanLog.created_at.desc())
        .all()
    )
    return [ScanOut.model_validate(s) for s in scans]


@router.get("/metrics", response_model=MetricsOut)
def get_metrics(
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    total_users = db.query(User).count()
    total_scans = db.query(ScanLog).count()
    active_sessions = (
        db.query(SessionModel)
        .filter(SessionModel.expires_at > datetime.now(timezone.utc))
        .count()
    )
    today_start = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)
    scans_today = db.query(ScanLog).filter(ScanLog.created_at >= today_start).count()

    # Daily scans for the last 30 days
    thirty_days_ago = datetime.now(timezone.utc) - timedelta(days=30)
    daily_rows = (
        db.query(
            cast(ScanLog.created_at, Date).label("date"),
            func.count(ScanLog.id).label("count"),
        )
        .filter(ScanLog.created_at >= thirty_days_ago)
        .group_by(cast(ScanLog.created_at, Date))
        .order_by(cast(ScanLog.created_at, Date))
        .all()
    )
    daily_scans = [{"date": str(row.date), "count": row.count} for row in daily_rows]

    # Top users by scan count
    top_rows = (
        db.query(User.email, func.count(ScanLog.id).label("count"))
        .join(ScanLog, ScanLog.user_id == User.id)
        .group_by(User.email)
        .order_by(func.count(ScanLog.id).desc())
        .limit(10)
        .all()
    )
    top_users = [{"email": row.email, "count": row.count} for row in top_rows]

    return MetricsOut(
        total_users=total_users,
        total_scans=total_scans,
        active_sessions=active_sessions,
        scans_today=scans_today,
        daily_scans=daily_scans,
        top_users=top_users,
    )


@router.get("", response_model=list[ScanOut])
def get_all_scans(
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    scans = db.query(ScanLog).order_by(ScanLog.created_at.desc()).limit(500).all()
    return [ScanOut.model_validate(s) for s in scans]
