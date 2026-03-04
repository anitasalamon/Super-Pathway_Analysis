from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func
from sqlalchemy.orm import Session

from database import get_db
from db_models import User, ScanLog
from dependencies import get_current_user, require_admin
from models import (
    ActiveUpdate,
    ChangePasswordRequest,
    MessageResponse,
    RoleUpdate,
    UpdateProfileRequest,
    UserOut,
    UserWithScans,
)
from security import hash_password, verify_password

router = APIRouter(prefix="/users", tags=["users"])


@router.get("/me", response_model=UserOut)
def get_my_profile(user: User = Depends(get_current_user)):
    return UserOut.model_validate(user)


@router.put("/me", response_model=UserOut)
def update_my_profile(
    body: UpdateProfileRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    user.display_name = body.display_name
    user.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(user)
    return UserOut.model_validate(user)


@router.put("/me/password", response_model=MessageResponse)
def change_password(
    body: ChangePasswordRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not verify_password(body.current_password, user.password_hash):
        raise HTTPException(status_code=400, detail="Current password is incorrect")

    user.password_hash = hash_password(body.new_password)
    user.updated_at = datetime.now(timezone.utc)
    db.commit()
    return MessageResponse(message="Password updated")


@router.get("", response_model=list[UserWithScans])
def list_users(
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(User, func.count(ScanLog.id).label("scan_count"))
        .outerjoin(ScanLog, ScanLog.user_id == User.id)
        .group_by(User.id)
        .order_by(User.created_at.desc())
        .all()
    )
    result = []
    for user, scan_count in rows:
        out = UserWithScans.model_validate(user)
        out.scan_count = scan_count
        result.append(out)
    return result


@router.put("/{user_id}/role", response_model=UserOut)
def update_user_role(
    user_id: int,
    body: RoleUpdate,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    target = db.query(User).filter(User.id == user_id).first()
    if not target:
        raise HTTPException(status_code=404, detail="User not found")

    # Prevent last admin from demoting themselves
    if target.id == admin.id and body.role != "admin":
        admin_count = db.query(User).filter(User.role == "admin", User.is_active.is_(True)).count()
        if admin_count <= 1:
            raise HTTPException(status_code=400, detail="Cannot demote the last admin")

    target.role = body.role
    target.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(target)
    return UserOut.model_validate(target)


@router.put("/{user_id}/active", response_model=UserOut)
def update_user_active(
    user_id: int,
    body: ActiveUpdate,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    target = db.query(User).filter(User.id == user_id).first()
    if not target:
        raise HTTPException(status_code=404, detail="User not found")

    if target.id == admin.id and not body.is_active:
        raise HTTPException(status_code=400, detail="Cannot deactivate your own account")

    target.is_active = body.is_active
    target.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(target)
    return UserOut.model_validate(target)
