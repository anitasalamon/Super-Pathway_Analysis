from datetime import datetime
from pydantic import BaseModel, EmailStr, Field


# --- Auth ---

class RegisterRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class AuthResponse(BaseModel):
    token: str
    user: "UserOut"


class MessageResponse(BaseModel):
    message: str


# --- Users ---

class UserOut(BaseModel):
    id: int
    email: str
    display_name: str
    role: str
    is_active: bool
    created_at: datetime
    last_login: datetime | None = None

    model_config = {"from_attributes": True}


class UserWithScans(UserOut):
    scan_count: int = 0


class UpdateProfileRequest(BaseModel):
    display_name: str = Field(max_length=255)


class ChangePasswordRequest(BaseModel):
    current_password: str = Field(min_length=1)
    new_password: str = Field(min_length=8, max_length=128)


class RoleUpdate(BaseModel):
    role: str = Field(pattern=r"^(user|admin)$")


class ActiveUpdate(BaseModel):
    is_active: bool


# --- Scans ---

class ScanCreateRequest(BaseModel):
    filename: str = Field(max_length=500)
    species: str = Field(max_length=50)
    reactome_ver: str = Field(max_length=10)
    padj_thresh: float | None = None


class ScanUpdateRequest(BaseModel):
    status: str = Field(pattern=r"^(complete|error)$")
    pathway_count: int | None = None
    de_gene_count: int | None = None
    error_message: str | None = None


class ScanOut(BaseModel):
    id: int
    user_id: int
    filename: str
    species: str
    reactome_ver: str
    padj_thresh: float | None = None
    status: str
    pathway_count: int
    de_gene_count: int
    error_message: str | None = None
    created_at: datetime
    completed_at: datetime | None = None

    model_config = {"from_attributes": True}


class MetricsOut(BaseModel):
    total_users: int
    total_scans: int
    active_sessions: int
    scans_today: int
    daily_scans: list[dict]
    top_users: list[dict]
