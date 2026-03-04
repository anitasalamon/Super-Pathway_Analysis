import secrets
from datetime import datetime, timezone, timedelta

import bcrypt
from sqlalchemy.orm import Session

from db_models import LoginAttempt

RATE_LIMIT_WINDOW = timedelta(minutes=15)
MAX_ATTEMPTS = 5


def hash_password(password: str) -> str:
    return bcrypt.hashpw(password.encode(), bcrypt.gensalt()).decode()


def verify_password(password: str, password_hash: str) -> bool:
    return bcrypt.checkpw(password.encode(), password_hash.encode())


def generate_token() -> str:
    return secrets.token_hex(32)


def is_rate_limited(db: Session, email: str, ip_address: str | None) -> bool:
    cutoff = datetime.now(timezone.utc) - RATE_LIMIT_WINDOW

    email_count = (
        db.query(LoginAttempt)
        .filter(
            LoginAttempt.email == email,
            LoginAttempt.success.is_(False),
            LoginAttempt.attempted_at >= cutoff,
        )
        .count()
    )
    if email_count >= MAX_ATTEMPTS:
        return True

    if ip_address:
        ip_count = (
            db.query(LoginAttempt)
            .filter(
                LoginAttempt.ip_address == ip_address,
                LoginAttempt.success.is_(False),
                LoginAttempt.attempted_at >= cutoff,
            )
            .count()
        )
        if ip_count >= MAX_ATTEMPTS:
            return True

    return False


def log_login_attempt(
    db: Session, email: str, ip_address: str | None, success: bool
):
    attempt = LoginAttempt(
        email=email, ip_address=ip_address, success=success
    )
    db.add(attempt)
    db.commit()
