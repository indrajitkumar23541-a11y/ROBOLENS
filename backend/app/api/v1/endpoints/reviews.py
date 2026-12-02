from typing import Any, List
from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy import func
from sqlalchemy.orm import Session, joinedload

from app.core.database import get_db
from app.core.metrics import metrics_registry
from app.models.submission import Submission, SubmissionStatus
from app.models.annotation import Annotation, AnnotationSource
from app.models.review import QualityReview, ReviewDecision
from app.models.user import User, UserRole
from app.schemas.review import (
    AnnotationCreate,
    ReviewSubmitRequest,
    ReviewQueueItem
)
from app.schemas.submission import AnnotationResponse, QualityReviewResponse
from app.schemas.common import ApiResponse
from app.services.audit_service import record_audit_event
from app.api.deps import get_current_active_user, require_role

router = APIRouter()


@router.get("/queue", response_model=ApiResponse[List[ReviewQueueItem]])
def get_review_queue(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=100),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.REVIEWER, UserRole.ADMIN))
) -> Any:
    """Fetch submissions pending human quality verification (Status: IN_REVIEW or PROCESSING)."""
    submissions = (
        db.query(Submission)
        .options(joinedload(Submission.task))
        .filter(Submission.status.in_([SubmissionStatus.IN_REVIEW, SubmissionStatus.PROCESSING]))
        .order_by(Submission.created_at.asc())
        .offset(skip)
        .limit(limit)
        .all()
    )

    sub_ids = [s.id for s in submissions]
    anno_counts = {}
    if sub_ids:
        rows = (
            db.query(Annotation.submission_id, func.count(Annotation.id))
            .filter(Annotation.submission_id.in_(sub_ids))
            .group_by(Annotation.submission_id)
            .all()
        )
        anno_counts = {sub_id: count for sub_id, count in rows}

    items = [
        ReviewQueueItem(
            submission_id=s.id,
            episode_id=s.episode_id,
            task_id=s.task_id,
            task_title=s.task.title if s.task else "Unknown Task",
            category=s.task.category if s.task else "general",
            status=s.status.value,
            created_at=s.created_at,
            annotation_count=anno_counts.get(s.id, 0)
        )
        for s in submissions
    ]
    return ApiResponse(data=items)


@router.get("/submissions/{submission_id}/annotations", response_model=ApiResponse[List[AnnotationResponse]])
def get_submission_annotations(
    submission_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
) -> Any:
    """View all AI and human-verified annotations for a submission (owner, reviewer, or admin only)."""
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")

    if submission.user_id != current_user.id and current_user.role not in [UserRole.REVIEWER, UserRole.ADMIN]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    annotations = db.query(Annotation).filter(
        Annotation.submission_id == submission_id
    ).order_by(Annotation.start_time_ms.asc()).all()

    return ApiResponse(data=annotations)


@router.post("/submissions/{submission_id}/annotations", response_model=ApiResponse[AnnotationResponse], status_code=status.HTTP_201_CREATED)
def add_human_verified_annotation(
    submission_id: str,
    anno_in: AnnotationCreate,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.REVIEWER, UserRole.ADMIN))
) -> Any:
    """
    Add or correct an action annotation during review.
    Guarantees source is marked as HUMAN_VERIFIED with reviewer attribution.
    """
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")
    if anno_in.start_time_ms >= anno_in.end_time_ms:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="start_time_ms must be strictly less than end_time_ms"
        )

    latest_anno = db.query(Annotation).filter(
        Annotation.submission_id == submission_id
    ).order_by(Annotation.revision.desc()).first()
    next_rev = (latest_anno.revision + 1) if latest_anno else 1

    annotation = Annotation(
        submission_id=submission.id,
        label=anno_in.label,
        start_time_ms=anno_in.start_time_ms,
        end_time_ms=anno_in.end_time_ms,
        confidence=1.0,
        source=AnnotationSource.HUMAN_VERIFIED,
        model_name=f"reviewer:{current_user.id[:8]}",
        model_version="manual-correction",
        revision=next_rev
    )
    db.add(annotation)
    db.flush()
    record_audit_event(
        db,
        action="ANNOTATION_VERIFIED",
        resource_type="annotation",
        resource_id=annotation.id,
        user_id=current_user.id,
        details={"submission_id": submission.id, "label": annotation.label, "revision": next_rev},
        request=request
    )
    db.commit()
    db.refresh(annotation)
    return ApiResponse(data=annotation)


@router.post("/submissions/{submission_id}/reviews", response_model=ApiResponse[QualityReviewResponse])
def submit_quality_decision(
    submission_id: str,
    review_in: ReviewSubmitRequest,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_role(UserRole.REVIEWER, UserRole.ADMIN))
) -> Any:
    """
    Submit final quality decision (APPROVED or REJECTED) on a submission.
    Enforces valid state transitions and records audit trail.
    """
    submission = db.query(Submission).filter(Submission.id == submission_id).first()
    if not submission:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Submission not found")

    if submission.status not in [SubmissionStatus.IN_REVIEW, SubmissionStatus.PROCESSING]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Cannot submit human review decision for submission in status {submission.status.value}"
        )

    if review_in.decision not in [ReviewDecision.APPROVED, ReviewDecision.REJECTED]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Human review decision must be APPROVED or REJECTED"
        )

    review = QualityReview(
        submission_id=submission.id,
        reviewer_id=current_user.id,
        decision=review_in.decision,
        rejection_reason=review_in.rejection_reason,
        feedback_notes=review_in.feedback_notes
    )
    db.add(review)

    if review_in.decision == ReviewDecision.APPROVED:
        submission.status = SubmissionStatus.APPROVED
        metrics_registry.inc_event("reviews_approved")
    else:
        submission.status = SubmissionStatus.REJECTED
        submission.rejection_reason = review_in.rejection_reason
        metrics_registry.inc_event("reviews_rejected")

    db.flush()
    record_audit_event(
        db,
        action=f"SUBMISSION_{review_in.decision.value}",
        resource_type="submission",
        resource_id=submission.id,
        user_id=current_user.id,
        details={"review_id": review.id, "rejection_reason": review_in.rejection_reason},
        request=request
    )
    db.commit()
    db.refresh(review)
    return ApiResponse(data=review)


@router.get("/submissions/{submission_id}/reviews", response_model=ApiResponse[List[QualityReviewResponse]])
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
