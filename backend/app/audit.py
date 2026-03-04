from sqlalchemy.ext.asyncio import AsyncSession

from app.models.audit_log import AuditLog
from app.models.user import User


async def log_audit(
    db: AsyncSession,
    event: str,
    actor: User | None = None,
    ip: str | None = None,
    target: User | None = None,
    detail: str | None = None,
) -> None:
    entry = AuditLog(
        event=event,
        actor_id=actor.id if actor else None,
        actor_email=actor.email if actor else None,
        target_id=target.id if target else None,
        target_email=target.email if target else None,
        detail=detail,
        ip_address=ip,
    )
    db.add(entry)
