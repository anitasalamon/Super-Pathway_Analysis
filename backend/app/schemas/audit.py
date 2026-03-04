from datetime import datetime

from pydantic import BaseModel


class AuditLogOut(BaseModel):
    id: int
    event: str
    actor_id: int | None
    actor_email: str | None
    target_id: int | None
    target_email: str | None
    detail: str | None
    ip_address: str | None
    created_at: datetime

    model_config = {"from_attributes": True}
