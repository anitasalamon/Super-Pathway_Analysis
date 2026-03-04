from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Header, HTTPException, Request, status
from sqlalchemy.orm import Session

from database import get_db
from db_models import User, Session as SessionModel
from dependencies import get_current_user
from models import AuthResponse, LoginRequest, MessageResponse, RegisterRequest, UserOut
from security import (
    generate_token,
    hash_password,
    is_rate_limited,
    log_login_attempt,
    verify_password,
)

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/register", response_model=AuthResponse, status_code=201)
def register(body: RegisterRequest, request: Request, db: Session = Depends(get_db)):
    existing = db.query(User).filter(User.email == body.email).first()
    if existing:
        raise HTTPException(status_code=409, detail="Email already registered")

    user = User(
        email=body.email,
        password_hash=hash_password(body.password),
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    token = generate_token()
    session = SessionModel(
        user_id=user.id,
        token=token,
        ip_address=request.client.host if request.client else None,
        user_agent=request.headers.get("user-agent"),
    )
    db.add(session)
    db.commit()

    return AuthResponse(token=token, user=UserOut.model_validate(user))


@router.post("/login", response_model=AuthResponse)
def login(body: LoginRequest, request: Request, db: Session = Depends(get_db)):
    ip = request.client.host if request.client else None

    if is_rate_limited(db, body.email, ip):
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many login attempts. Try again in 15 minutes.",
        )

    user = db.query(User).filter(User.email == body.email).first()

    if user is None or not verify_password(body.password, user.password_hash):
        log_login_attempt(db, body.email, ip, success=False)
        raise HTTPException(status_code=401, detail="Invalid email or password")

    if not user.is_active:
        log_login_attempt(db, body.email, ip, success=False)
        raise HTTPException(status_code=403, detail="Account deactivated")

    log_login_attempt(db, body.email, ip, success=True)

    user.last_login = datetime.now(timezone.utc)
    db.commit()

    token = generate_token()
    session = SessionModel(
        user_id=user.id,
        token=token,
        ip_address=ip,
        user_agent=request.headers.get("user-agent"),
    )
    db.add(session)
    db.commit()

    return AuthResponse(token=token, user=UserOut.model_validate(user))


@router.post("/logout", response_model=MessageResponse)
def logout(authorization: str = Header(...), db: Session = Depends(get_db)):
    token = authorization.removeprefix("Bearer ").strip()
    db.query(SessionModel).filter(SessionModel.token == token).delete()
    db.commit()
    return MessageResponse(message="Logged out")


@router.get("/session", response_model=UserOut)
def validate_session(user: User = Depends(get_current_user)):
    return UserOut.model_validate(user)
