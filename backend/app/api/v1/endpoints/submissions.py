import uuid
from typing import Any, List
from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Query, Request, status
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.metrics import metrics_registry
from app.models.task import Task, TaskStatus
from app.models.submission import Submission, SubmissionStatus, MediaAsset, AssetType, AssetStatus
from app.models.consent import Consent
from app.models.user import User, UserRole
from app.models.annotation import Annotation
from app.models.review import QualityReview
from app.schemas.submission import (
    SubmissionCreate,
    SubmissionResponse,
    SubmissionList,
    SubmissionProcessingStatus,
    AnnotationResponse,
    QualityReviewResponse
)
from app.schemas.upload import (
    UploadSessionCreate,
    UploadSessionResponse,
    UploadCompleteRequest,
    UploadStatusResponse
)
from app.schemas.common import ApiResponse
from app.services.s3_service import s3_service
from app.services.audit_service import record_audit_event
from app.services.pipeline_dispatcher import dispatch_submission_pipeline
from app.api.deps import get_current_active_user

router = APIRouter()
uploads_router = APIRouter()


@router.post("", response_model=ApiResponse[SubmissionResponse], status_code=status.HTTP_201_CREATED)
def create_submission(
    submission_in: SubmissionCreate,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """Create a new recording submission episode for a task with quota & consent enforcement."""
    task = db.query(Task).filter(Task.id == submission_in.task_id).first()
    if not task:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Task not found")
    if task.status != TaskStatus.ACTIVE:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Task is not currently active")

    if not submission_in.consent_agreed:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Explicit consent agreement is required to submit recordings."
        )

    # Enforce submission quota before accepting new episode
    active_sub_count = db.query(Submission).filter(
        Submission.task_id == task.id,
        Submission.status != SubmissionStatus.CANCELLED
    ).count()
    if active_sub_count >= task.max_submissions:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Task has reached its maximum submission quota."
        )

    submission = Submission(
        task_id=task.id,
        user_id=current_user.id,
        episode_id=str(uuid.uuid4()),
        status=SubmissionStatus.DRAFT,
        task_version=task.version
    )
    db.add(submission)
    db.flush()

    consent = Consent(
        user_id=current_user.id,
        submission_id=submission.id,
        consent_type="DATA_COLLECTION_AND_TRAINING",
        agreed=True,
        policy_version=submission_in.policy_version
    )
    db.add(consent)
    record_audit_event(
        db,
        action="SUBMISSION_CREATED",
        resource_type="submission",
        resource_id=submission.id,
        user_id=current_user.id,
        details={"task_id": task.id, "policy_version": submission_in.policy_version},
        request=request
    )
    db.commit()
    db.refresh(submission)
    metrics_registry.inc_event("submissions_created")

    return ApiResponse(data=submission)


@router.get("", response_model=ApiResponse[SubmissionList])
def list_my_submissions(
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """List authenticated user's submitted recordings."""
    query = db.query(Submission).filter(Submission.user_id == current_user.id)
    total = query.count()
    items = query.order_by(Submission.created_at.desc()).offset(skip).limit(limit).all()

    return ApiResponse(
        data=SubmissionList(
            items=items,
            total=total,
            page=(skip // limit) + 1,
            size=limit
        )
    )


@router.get("/{submission_id}", response_model=ApiResponse[SubmissionResponse])
def get_submission(
    submission_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """Get submission details by ID."""
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")

    if submission.user_id != current_user.id and current_user.role not in [UserRole.REVIEWER, UserRole.ADMIN]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    return ApiResponse(data=submission)


@router.post("/{submission_id}/uploads", response_model=ApiResponse[UploadSessionResponse])
def create_upload_session(
    submission_id: str,
    upload_in: UploadSessionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """
    Create a direct-to-S3 upload session with a short-lived presigned PUT URL.
    """
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")
    if submission.user_id != current_user.id and current_user.role != UserRole.ADMIN:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    if submission.status not in [SubmissionStatus.DRAFT, SubmissionStatus.UPLOADING, SubmissionStatus.FAILED]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Cannot upload video in current status: {submission.status}"
        )

    upload_session_id = str(uuid.uuid4())
    s3_key = f"raw/{submission.task_id}/{submission.episode_id}/{upload_session_id}_{upload_in.file_name}"

    try:
        presigned_url = s3_service.generate_presigned_upload_url(
            bucket=settings.S3_BUCKET_RAW,
            key=s3_key,
            expires_in=settings.S3_PRESIGNED_URL_EXPIRE_SECONDS,
            content_type=upload_in.mime_type
        )
    except Exception:
        if settings.S3_STRICT_VERIFY or settings.is_production:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Object storage unavailable for upload session creation"
            )
        presigned_url = f"http://localhost:9000/{settings.S3_BUCKET_RAW}/{s3_key}?presigned=mock"

    media_asset = MediaAsset(
        submission_id=submission.id,
        asset_type=AssetType.RAW_VIDEO,
        s3_bucket=settings.S3_BUCKET_RAW,
        s3_key=s3_key,
        file_size_bytes=upload_in.file_size_bytes,
        mime_type=upload_in.mime_type,
        checksum_sha256=upload_in.checksum_sha256,
        status=AssetStatus.PENDING_UPLOAD,
        upload_session_id=upload_session_id
    )
    submission.status = SubmissionStatus.UPLOADING
    db.add(media_asset)
    db.commit()

    return ApiResponse(
        data=UploadSessionResponse(
            upload_id=upload_session_id,
            submission_id=submission.id,
            upload_url=presigned_url,
            s3_bucket=settings.S3_BUCKET_RAW,
            s3_key=s3_key,
            expires_in_seconds=settings.S3_PRESIGNED_URL_EXPIRE_SECONDS
        )
    )


@router.post("/uploads/{upload_id}/complete", response_model=ApiResponse[SubmissionResponse])
@uploads_router.post("/{upload_id}/complete", response_model=ApiResponse[SubmissionResponse])
def complete_upload(
    upload_id: str,
    complete_in: UploadCompleteRequest,
    background_tasks: BackgroundTasks,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """
    Finalize an upload session:
    1. Verify file exists in object storage (strict in production).
    2. Transition submission status to PROCESSING.
    3. Dispatch asynchronous Temporal or background processing pipeline.
    """
    media_asset = db.query(MediaAsset).filter(MediaAsset.upload_session_id == upload_id).first()
    if not media_asset:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Upload session not found")

    submission = db.query(Submission).filter(Submission.id == media_asset.submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Associated submission not found")

    if submission.user_id != current_user.id and current_user.role != UserRole.ADMIN:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    if submission.status not in [SubmissionStatus.UPLOADING, SubmissionStatus.DRAFT, SubmissionStatus.FAILED]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Upload already completed or invalid submission state: {submission.status}"
        )

    strict_s3 = settings.S3_STRICT_VERIFY or settings.is_production
    try:
        obj_info = s3_service.verify_object_exists(media_asset.s3_bucket, media_asset.s3_key)
        if obj_info:
            if obj_info["content_length"] <= 0:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Uploaded video object is empty (0 bytes)."
                )
            media_asset.file_size_bytes = obj_info["content_length"]
            media_asset.status = AssetStatus.VERIFIED
        elif strict_s3:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Uploaded video object was not found in object storage."
            )
        else:
            media_asset.status = AssetStatus.UPLOADED
    except HTTPException:
        raise
    except Exception:
        if strict_s3:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Could not verify upload in object storage."
            )
        media_asset.status = AssetStatus.UPLOADED

    if complete_in.actual_file_size:
        media_asset.file_size_bytes = complete_in.actual_file_size
    if complete_in.checksum_sha256:
        if media_asset.checksum_sha256 and media_asset.checksum_sha256.lower() != complete_in.checksum_sha256.lower():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Upload SHA-256 checksum mismatch."
            )
        media_asset.checksum_sha256 = complete_in.checksum_sha256.lower()

    submission.status = SubmissionStatus.PROCESSING
    record_audit_event(
        db,
        action="UPLOAD_COMPLETED",
        resource_type="submission",
        resource_id=submission.id,
        user_id=current_user.id,
        details={"upload_id": upload_id, "s3_key": media_asset.s3_key},
        request=request
    )
    db.commit()
    db.refresh(submission)
    metrics_registry.inc_event("uploads_completed")

    background_tasks.add_task(
        dispatch_submission_pipeline,
        submission.id,
        media_asset.s3_bucket,
        media_asset.s3_key,
    )

    return ApiResponse(data=submission)


@router.post("/{submission_id}/cancel", response_model=ApiResponse[SubmissionResponse])
def cancel_submission(
    submission_id: str,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """Cancel an in-progress or draft submission."""
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")
    if submission.user_id != current_user.id and current_user.role != UserRole.ADMIN:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    if submission.status in [SubmissionStatus.APPROVED, SubmissionStatus.CANCELLED]:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot cancel submission in current state")

    submission.status = SubmissionStatus.CANCELLED
    record_audit_event(
        db,
        action="SUBMISSION_CANCELLED",
        resource_type="submission",
        resource_id=submission.id,
        user_id=current_user.id,
        request=request
    )
    db.commit()
    db.refresh(submission)
    return ApiResponse(data=submission)


@router.get("/uploads/{upload_id}", response_model=ApiResponse[UploadStatusResponse])
@uploads_router.get("/{upload_id}", response_model=ApiResponse[UploadStatusResponse])
def get_upload_status(
    upload_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """Check status, verified size, and storage key of an upload session."""
    media_asset = db.query(MediaAsset).filter(MediaAsset.upload_session_id == upload_id).first()
    if not media_asset:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Upload session not found")

    submission = db.query(Submission).filter(Submission.id == media_asset.submission_id).first()
    if submission and submission.user_id != current_user.id and current_user.role != UserRole.ADMIN:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    return ApiResponse(
        data=UploadStatusResponse(
            upload_id=upload_id,
            submission_id=media_asset.submission_id,
            status=media_asset.status,
            file_size_bytes=media_asset.file_size_bytes,
            s3_key=media_asset.s3_key
        )
    )


@router.get("/{submission_id}/processing", response_model=ApiResponse[SubmissionProcessingStatus])
def get_submission_processing_status(
    submission_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """Get durable asynchronous processing state, stage, and annotation counts."""
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")

    if submission.user_id != current_user.id and current_user.role not in [UserRole.REVIEWER, UserRole.ADMIN]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    stage_map = {
        SubmissionStatus.DRAFT: "RECEIVE_VERIFY",
        SubmissionStatus.UPLOADING: "RECEIVE_VERIFY",
        SubmissionStatus.PROCESSING: "AI_ANALYSIS",
        SubmissionStatus.IN_REVIEW: "HUMAN_REVIEW",
        SubmissionStatus.APPROVED: "BUILD_DATASET",
        SubmissionStatus.REJECTED: "HUMAN_REVIEW",
        SubmissionStatus.FAILED: "VALIDATION_FAILED",
        SubmissionStatus.CANCELLED: "CANCELLED"
    }
    current_stage = stage_map.get(submission.status, "PREPROCESS")
    annotations_count = db.query(Annotation).filter(Annotation.submission_id == submission.id).count()

    return ApiResponse(
        data=SubmissionProcessingStatus(
            submission_id=submission.id,
            episode_id=submission.episode_id,
            status=submission.status,
            current_stage=current_stage,
            annotations_count=annotations_count,
            quality_checks_passed=(submission.status in [SubmissionStatus.IN_REVIEW, SubmissionStatus.APPROVED]),
            rejection_reason=submission.rejection_reason,
            updated_at=submission.updated_at
        )
    )


@router.get("/{submission_id}/reviews", response_model=ApiResponse[List[QualityReviewResponse]])
def get_submission_reviews(
    submission_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """View permitted review decisions and feedback notes for a submission."""
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")

    if submission.user_id != current_user.id and current_user.role not in [UserRole.REVIEWER, UserRole.ADMIN]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    reviews = db.query(QualityReview).filter(QualityReview.submission_id == submission_id).all()
    return ApiResponse(data=reviews)


@router.get("/{submission_id}/annotations", response_model=ApiResponse[List[AnnotationResponse]])
def get_submission_annotations(
    submission_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """View all AI and human-verified annotations for a submission."""
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")

    if submission.user_id != current_user.id and current_user.role not in [UserRole.REVIEWER, UserRole.ADMIN]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    annotations = db.query(Annotation).filter(
        Annotation.submission_id == submission_id
    ).order_by(Annotation.start_time_ms.asc()).all()
    return ApiResponse(data=annotations)
