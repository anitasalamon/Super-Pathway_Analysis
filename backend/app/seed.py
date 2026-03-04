import logging

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.models.user import User
from app.security import hash_password

logger = logging.getLogger(__name__)


async def seed_admin(db: AsyncSession) -> None:
    result = await db.execute(
        select(User).where(User.email == settings.admin_email)
    )
    if result.scalar_one_or_none():
        return

    admin = User(
        email=settings.admin_email,
        password_hash=hash_password(settings.admin_password),
        role="admin",
        is_active=True,
    )
    db.add(admin)
    await db.commit()
    logger.info("Admin user seeded: %s", settings.admin_email)

    # Seed second admin
    ADMIN2_EMAIL = "admin2@aol.com"
    result2 = await db.execute(
        select(User).where(User.email == ADMIN2_EMAIL)
    )
    if not result2.scalar_one_or_none():
        admin2 = User(
            email=ADMIN2_EMAIL,
            password_hash=hash_password("password"),
            role="admin",
            is_active=True,
        )
        db.add(admin2)
        await db.commit()
        logger.info("Admin user seeded: %s", ADMIN2_EMAIL)
