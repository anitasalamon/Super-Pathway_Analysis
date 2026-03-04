from datetime import datetime

from pydantic import BaseModel, EmailStr, Field


class UserOut(BaseModel):
    id: int
    email: str
    display_name: str | None
    role: str
    is_active: bool
    last_login: datetime | None
    created_at: datetime

    model_config = {"from_attributes": True}


class UserWithScans(UserOut):
    scan_count: int = 0


class UpdateProfileRequest(BaseModel):
    display_name: str = Field(max_length=255)


class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: str = Field(min_length=8)


class RoleUpdate(BaseModel):
    role: str = Field(pattern=r"^(user|admin)$")


class ActiveUpdate(BaseModel):
    is_active: bool


class AdminPasswordResetRequest(BaseModel):
    new_password: str = Field(min_length=8)
