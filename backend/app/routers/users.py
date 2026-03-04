from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.audit import log_audit
from app.database import get_db
from app.dependencies import get_current_user, require_admin
from app.models.scan import ScanLog
from app.models.user import User
from app.schemas import (
    ActiveUpdate,
    AdminPasswordResetRequest,
    ChangePasswordRequest,
    MessageResponse,
    RoleUpdate,
    UpdateProfileRequest,
    UserOut,
    UserWithScans,
)
from app.security import hash_password, verify_password

router = APIRouter(prefix="/users", tags=["users"])


def _client_ip(request: Request) -> str | None:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else None


@router.get("/me", response_model=UserOut)
async def get_profile(user: User = Depends(get_current_user)):
    return UserOut.model_validate(user)


@router.put("/me", response_model=UserOut)
async def update_profile(
    body: UpdateProfileRequest,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    user.display_name = body.display_name
    user.updated_at = datetime.now(timezone.utc)
    await db.commit()
    await db.refresh(user)
    return UserOut.model_validate(user)


@router.put("/me/password", response_model=MessageResponse)
async def change_password(
    body: ChangePasswordRequest,
    request: Request,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if not verify_password(body.current_password, user.password_hash):
        raise HTTPException(status_code=401, detail="Current password is incorrect")

    user.password_hash = hash_password(body.new_password)
    user.updated_at = datetime.now(timezone.utc)
    await log_audit(db, "password_change", actor=user, ip=_client_ip(request))
    await db.commit()
    return MessageResponse(message="Password updated successfully")


@router.get("", response_model=list[UserWithScans])
async def list_users(
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(User, func.count(ScanLog.id).label("scan_count"))
        .outerjoin(ScanLog, User.id == ScanLog.user_id)
        .group_by(User.id)
        .order_by(User.created_at.desc())
    )
    users = []
    for user, scan_count in result.all():
        user_data = UserWithScans.model_validate(user)
        user_data.scan_count = scan_count
        users.append(user_data)
    return users


@router.put("/{user_id}/role", response_model=UserOut)
async def update_role(
    user_id: int,
    body: RoleUpdate,
    request: Request,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    # Prevent demoting the last admin
    if user.role == "admin" and body.role == "user":
        admin_count = await db.scalar(
            select(func.count(User.id)).where(User.role == "admin")
        )
        if admin_count <= 1:
            raise HTTPException(status_code=400, detail="Cannot demote the last admin")

    old_role = user.role
    user.role = body.role
    user.updated_at = datetime.now(timezone.utc)

    event = "user_promoted" if body.role == "admin" else "user_demoted"
    await log_audit(
        db, event, actor=admin, ip=_client_ip(request),
        target=user, detail=f"{old_role} -> {body.role}",
    )
    await db.commit()
    await db.refresh(user)
    return UserOut.model_validate(user)


@router.put("/{user_id}/active", response_model=UserOut)
async def update_active(
    user_id: int,
    body: ActiveUpdate,
    request: Request,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    # Prevent admin self-deactivation
    if user.id == admin.id and not body.is_active:
        raise HTTPException(status_code=400, detail="Cannot deactivate your own account")

    user.is_active = body.is_active
    user.updated_at = datetime.now(timezone.utc)

    event = "user_activated" if body.is_active else "user_deactivated"
    await log_audit(db, event, actor=admin, ip=_client_ip(request), target=user)
    await db.commit()
    await db.refresh(user)
    return UserOut.model_validate(user)


@router.put("/{user_id}/reset-password", response_model=MessageResponse)
async def admin_reset_password(
    user_id: int,
    body: AdminPasswordResetRequest,
    request: Request,
    admin: User = Depends(require_admin),
    db: AsyncSession = Depends(get_db),
):
    if user_id == admin.id:
        raise HTTPException(status_code=400, detail="Cannot reset your own password via admin endpoint")

    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    user.password_hash = hash_password(body.new_password)
    user.updated_at = datetime.now(timezone.utc)
    await log_audit(
        db, "password_reset", actor=admin, ip=_client_ip(request),
        target=user, detail="Admin password reset",
    )
    await db.commit()
    return MessageResponse(message="Password reset successfully")
