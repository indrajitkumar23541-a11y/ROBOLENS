from typing import Optional, List
from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field, model_validator
from app.models.review import ReviewDecision
from app.models.annotation import AnnotationSource


class AnnotationCreate(BaseModel):
    label: str = Field(..., min_length=1, max_length=120)
    start_time_ms: int = Field(..., ge=0)
    end_time_ms: int = Field(..., gt=0)
    notes: Optional[str] = None

    @model_validator(mode="after")
    def validate_time_window(self):
        if self.end_time_ms <= self.start_time_ms:
            raise ValueError("end_time_ms must be strictly greater than start_time_ms")
        return self


class ReviewSubmitRequest(BaseModel):
    decision: ReviewDecision  # APPROVED or REJECTED
    rejection_reason: Optional[str] = None
    feedback_notes: Optional[str] = None


class ReviewQueueItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    submission_id: str
    episode_id: str
    task_id: str
    task_title: str
    category: str
    status: str
    created_at: datetime
    annotation_count: int
