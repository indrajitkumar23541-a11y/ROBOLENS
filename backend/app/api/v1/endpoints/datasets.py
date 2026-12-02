import uuid
from datetime import datetime, timezone
from typing import Any, List
from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy.orm import Session, joinedload

from app.core.config import settings
from app.core.database import get_db
from app.core.metrics import metrics_registry
from app.models.dataset import Dataset, DatasetVersion, DatasetVersionStatus, DatasetExport, ExportStatus
from app.models.user import User, UserRole
from app.schemas.dataset import (
    DatasetResponse,
    DatasetVersionResponse,
    DatasetExportRequest,
    DatasetExportResponse
)
from app.schemas.common import ApiResponse
from app.services.s3_service import s3_service
from app.services.dataset_export_service import dataset_export_service
from app.services.audit_service import record_audit_event
from app.api.deps import require_role

router = APIRouter()
exports_router = APIRouter()


@router.get("", response_model=ApiResponse[List[DatasetResponse]])
def list_datasets(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.ENTERPRISE, UserRole.ADMIN))
) -> Any:
    """List datasets accessible to authorized research/enterprise organizations."""
    datasets = db.query(Dataset).order_by(Dataset.created_at.desc()).offset(skip).limit(limit).all()
    return ApiResponse(data=datasets)


@router.get("/{dataset_id}", response_model=ApiResponse[DatasetResponse])
def get_dataset(
    dataset_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.ENTERPRISE, UserRole.ADMIN))
) -> Any:
    """Get metadata for a specific dataset."""
    dataset = db.query(Dataset).filter(Dataset.id == dataset_id).first()
    if not dataset:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Dataset not found")
    return ApiResponse(data=dataset)


@router.get("/{dataset_id}/versions", response_model=ApiResponse[List[DatasetVersionResponse]])
def list_dataset_versions(
    dataset_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.ENTERPRISE, UserRole.ADMIN))
) -> Any:
    """List published and available versions of a dataset."""
    versions = db.query(DatasetVersion).filter(DatasetVersion.dataset_id == dataset_id).all()
    return ApiResponse(data=versions)


def _presigned_url_for_export(bucket: str, key: str) -> str:
    try:
        return s3_service.generate_presigned_download_url(bucket=bucket, key=key, expires_in=3600)
    except Exception:
        if settings.S3_STRICT_VERIFY or settings.is_production:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Object storage unavailable for download signing"
            )
        return f"http://localhost:9000/{bucket}/{key}?presigned=mock"


@router.post("/{dataset_id}/exports", response_model=ApiResponse[DatasetExportResponse])
def request_dataset_export(
    dataset_id: str,
    export_in: DatasetExportRequest,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.ENTERPRISE, UserRole.ADMIN))
) -> Any:
    """
    Request an authorized export of an approved dataset version.
    Builds reproducible archive, persists DatasetExport record, and returns signed download link.
    """
    dataset = db.query(Dataset).filter(Dataset.id == dataset_id).first()
    if not dataset:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Dataset not found")

    latest_version = db.query(DatasetVersion).filter(
        DatasetVersion.dataset_id == dataset_id,
        DatasetVersion.status == DatasetVersionStatus.PUBLISHED
    ).order_by(DatasetVersion.created_at.desc()).first()

    if not latest_version:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="No published version available for this dataset")

    export_id = str(uuid.uuid4())
    package = dataset_export_service.build_export_package(
        db=db,
        dataset=dataset,
        version=latest_version,
        format_type=export_in.format,
        export_id=export_id
    )

    export_record = DatasetExport(
        id=export_id,
        dataset_id=dataset.id,
        dataset_version_id=latest_version.id,
        requested_by=current_user.id,
        format=export_in.format,
        status=ExportStatus.READY,
        s3_bucket=package.s3_bucket,
        s3_key=package.s3_key,
        checksum_sha256=package.checksum_sha256,
        file_size_bytes=package.file_size_bytes,
        total_episodes=package.total_episodes,
        completed_at=datetime.now(timezone.utc)
    )
    db.add(export_record)
    record_audit_event(
        db,
        action="DATASET_EXPORT_CREATED",
        resource_type="dataset_export",
        resource_id=export_id,
        user_id=current_user.id,
        details={
            "dataset_id": dataset.id,
            "version_tag": latest_version.version_tag,
            "format": export_in.format,
            "total_episodes": package.total_episodes,
            "checksum_sha256": package.checksum_sha256
        },
        request=request
    )
    db.commit()
    db.refresh(export_record)
    metrics_registry.inc_event("dataset_exports_created")

    download_url = _presigned_url_for_export(export_record.s3_bucket, export_record.s3_key)

    return ApiResponse(
        data=DatasetExportResponse(
            export_id=export_record.id,
            dataset_id=dataset.id,
            version_tag=latest_version.version_tag,
            format=export_record.format,
            status=export_record.status.value,
            download_url=download_url,
            expires_in_seconds=3600,
            checksum_sha256=export_record.checksum_sha256,
            file_size_bytes=export_record.file_size_bytes,
            total_episodes=export_record.total_episodes,
            created_at=export_record.created_at
        )
    )


@router.get("/{dataset_id}/versions/{version_tag}", response_model=ApiResponse[DatasetVersionResponse])
def get_dataset_version(
    dataset_id: str,
    version_tag: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.ENTERPRISE, UserRole.ADMIN))
) -> Any:
    """Get metadata for a specific dataset version release."""
    version = db.query(DatasetVersion).filter(
        DatasetVersion.dataset_id == dataset_id,
        DatasetVersion.version_tag == version_tag
    ).first()
    if not version:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Dataset version not found")
    return ApiResponse(data=version)


@router.get("/exports/{export_id}", response_model=ApiResponse[DatasetExportResponse])
@exports_router.get("/{export_id}", response_model=ApiResponse[DatasetExportResponse])
def get_export_status(
    export_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.ENTERPRISE, UserRole.ADMIN))
) -> Any:
    """Fetch persisted dataset export status, provenance checksum, and signed download URL."""
    export_record = (
        db.query(DatasetExport)
        .options(joinedload(DatasetExport.dataset_version))
        .filter(DatasetExport.id == export_id)
        .first()
    )
    if not export_record:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Dataset export not found")

    download_url = None
    if export_record.status == ExportStatus.READY:
        download_url = _presigned_url_for_export(export_record.s3_bucket, export_record.s3_key)

    return ApiResponse(
        data=DatasetExportResponse(
            export_id=export_record.id,
            dataset_id=export_record.dataset_id,
            version_tag=export_record.dataset_version.version_tag if export_record.dataset_version else "unknown",
            format=export_record.format,
            status=export_record.status.value,
            download_url=download_url,
            expires_in_seconds=3600 if download_url else None,
            checksum_sha256=export_record.checksum_sha256,
            file_size_bytes=export_record.file_size_bytes,
            total_episodes=export_record.total_episodes,
            created_at=export_record.created_at
        )
    )
