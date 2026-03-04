from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Header, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.audit import log_audit
from app.database import get_db
from app.dependencies import get_current_user
from app.models.session import Session
from app.models.user import User
from app.schemas import (
    AuthResponse,
    LoginRequest,
    MessageResponse,
    RegisterRequest,
    UserOut,
)
from app.security import (
    SESSION_EXPIRY,
    generate_token,
    hash_password,
    is_rate_limited,
    log_login_attempt,
    verify_password,
)

router = APIRouter(prefix="/auth", tags=["auth"])


def _client_ip(request: Request) -> str | None:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else None


@router.post("/register", response_model=AuthResponse, status_code=201)
async def register(body: RegisterRequest, request: Request, db: AsyncSession = Depends(get_db)):
    existing = await db.execute(select(User).where(User.email == body.email))
    if existing.scalar_one_or_none():
        raise HTTPException(status_code=409, detail="Email already registered")

    user = User(
        email=body.email,
        password_hash=hash_password(body.password),
    )
    db.add(user)
    await db.flush()

    token = generate_token()
    session = Session(
        user_id=user.id,
        token=token,
        expires_at=datetime.now(timezone.utc) + SESSION_EXPIRY,
        ip_address=_client_ip(request),
        user_agent=request.headers.get("user-agent"),
    )
    db.add(session)
    await log_audit(db, "login", actor=user, ip=_client_ip(request), detail="New registration")
    await db.commit()
    await db.refresh(user)

    return AuthResponse(token=token, user=UserOut.model_validate(user))


@router.post("/login", response_model=AuthResponse)
async def login(body: LoginRequest, request: Request, db: AsyncSession = Depends(get_db)):
    ip = _client_ip(request)

    if await is_rate_limited(db, body.email, ip):
        raise HTTPException(status_code=429, detail="Too many login attempts. Try again later.")

    result = await db.execute(select(User).where(User.email == body.email))
    user = result.scalar_one_or_none()

    if not user or not verify_password(body.password, user.password_hash):
        await log_login_attempt(db, body.email, ip, success=False)
        raise HTTPException(status_code=401, detail="Invalid email or password")

    if not user.is_active:
        await log_login_attempt(db, body.email, ip, success=False)
        raise HTTPException(status_code=403, detail="Account is deactivated")

    await log_login_attempt(db, body.email, ip, success=True)

    user.last_login = datetime.now(timezone.utc)
    token = generate_token()
    session = Session(
        user_id=user.id,
        token=token,
        expires_at=datetime.now(timezone.utc) + SESSION_EXPIRY,
        ip_address=ip,
        user_agent=request.headers.get("user-agent"),
    )
    db.add(session)
    await log_audit(db, "login", actor=user, ip=ip)
    await db.commit()
    await db.refresh(user)

    return AuthResponse(token=token, user=UserOut.model_validate(user))


@router.post("/logout", response_model=MessageResponse)
async def logout(authorization: str = Header(...), db: AsyncSession = Depends(get_db)):
    token = authorization.removeprefix("Bearer ")
    result = await db.execute(
        select(Session).where(Session.token == token)
    )
    session = result.scalar_one_or_none()
    if session:
        # Resolve user before deleting session so we can log the actor
        user_result = await db.execute(select(User).where(User.id == session.user_id))
        user = user_result.scalar_one_or_none()
        await db.delete(session)
        if user:
            await log_audit(db, "logout", actor=user)
        await db.commit()
    return MessageResponse(message="Logged out successfully")


@router.get("/session", response_model=UserOut)
async def validate_session(user: User = Depends(get_current_user)):
    return UserOut.model_validate(user)
