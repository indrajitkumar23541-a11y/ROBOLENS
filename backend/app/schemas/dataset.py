from typing import Optional, Literal
from datetime import datetime
from pydantic import BaseModel, ConfigDict
from app.models.dataset import DatasetVersionStatus


class DatasetResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    name: str
    slug: str
    description: str
    license: str
    created_at: datetime


class DatasetVersionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    dataset_id: str
    version_tag: str
    status: DatasetVersionStatus
    total_episodes: int
    created_at: datetime


class DatasetExportRequest(BaseModel):
    format: Literal["LEROBOT", "RLDS", "JSON_MANIFEST"] = "LEROBOT"


class DatasetExportResponse(BaseModel):
    export_id: str
    dataset_id: str
    version_tag: str
    format: str
    status: str
    download_url: Optional[str] = None
    expires_in_seconds: Optional[int] = None
    checksum_sha256: Optional[str] = None
    file_size_bytes: Optional[int] = None
    total_episodes: Optional[int] = None
    created_at: Optional[datetime] = None
