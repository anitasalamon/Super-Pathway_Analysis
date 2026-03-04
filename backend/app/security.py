import secrets
from datetime import datetime, timedelta, timezone

import bcrypt
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.login_attempt import LoginAttempt

RATE_LIMIT_WINDOW = timedelta(minutes=15)
RATE_LIMIT_MAX_ATTEMPTS = 5
SESSION_EXPIRY = timedelta(days=7)


def hash_password(password: str) -> str:
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt()).decode("utf-8")


def verify_password(password: str, password_hash: str) -> bool:
    return bcrypt.checkpw(password.encode("utf-8"), password_hash.encode("utf-8"))


def generate_token() -> str:
    return secrets.token_hex(32)


async def is_rate_limited(db: AsyncSession, email: str, ip: str | None) -> bool:
    cutoff = datetime.now(timezone.utc) - RATE_LIMIT_WINDOW

    # Check by email
    email_count = await db.scalar(
        select(func.count(LoginAttempt.id)).where(
            LoginAttempt.email == email,
            LoginAttempt.success == False,  # noqa: E712
            LoginAttempt.attempted_at >= cutoff,
        )
    )
    if email_count and email_count >= RATE_LIMIT_MAX_ATTEMPTS:
        return True

    # Check by IP
    if ip:
        ip_count = await db.scalar(
            select(func.count(LoginAttempt.id)).where(
                LoginAttempt.ip_address == ip,
                LoginAttempt.success == False,  # noqa: E712
                LoginAttempt.attempted_at >= cutoff,
            )
        )
        if ip_count and ip_count >= RATE_LIMIT_MAX_ATTEMPTS:
            return True

    return False


async def log_login_attempt(
    db: AsyncSession, email: str, ip: str | None, success: bool
) -> None:
    attempt = LoginAttempt(email=email, ip_address=ip, success=success)
    db.add(attempt)
    await db.commit()
