import os
import re
from typing import Optional
from pydantic import BaseModel, ConfigDict, Field, field_validator
from app.core.config import settings
from app.models.submission import AssetStatus

ALLOWED_VIDEO_MIME_TYPES = {
    "video/mp4",
    "video/quicktime",
    "video/webm",
    "video/x-matroska",
    "video/avi",
}


class UploadSessionCreate(BaseModel):
    file_name: str = Field(..., min_length=1, max_length=255)
    file_size_bytes: int = Field(..., gt=0, le=settings.MAX_UPLOAD_SIZE_BYTES)
    mime_type: str = Field(default="video/mp4", max_length=100)
    checksum_sha256: Optional[str] = Field(
        default=None,
        min_length=64,
        max_length=64,
        pattern=r"^[a-fA-F0-9]{64}$",
    )

    @field_validator("file_name")
    @classmethod
    def sanitize_filename(cls, v: str) -> str:
        base = os.path.basename(v.replace("\\", "/")).strip()
        if not base or base in (".", ".."):
            raise ValueError("Invalid file_name")
        return re.sub(r"[^A-Za-z0-9._-]", "_", base)

    @field_validator("mime_type")
    @classmethod
    def validate_mime_type(cls, v: str) -> str:
        normalized = v.strip().lower()
        if normalized not in ALLOWED_VIDEO_MIME_TYPES:
            raise ValueError(f"Unsupported mime_type '{v}'. Allowed: {sorted(ALLOWED_VIDEO_MIME_TYPES)}")
        return normalized


class UploadSessionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    upload_id: str
    submission_id: str
    upload_url: str
    s3_bucket: str
    s3_key: str
    expires_in_seconds: int


class UploadCompleteRequest(BaseModel):
    checksum_sha256: Optional[str] = Field(
        default=None,
        min_length=64,
        max_length=64,
        pattern=r"^[a-fA-F0-9]{64}$",
    )
    actual_file_size: Optional[int] = Field(default=None, gt=0)


class UploadStatusResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    upload_id: str
    submission_id: str
    status: AssetStatus
    file_size_bytes: int
    s3_key: str
