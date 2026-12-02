from typing import Optional, List
from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field, model_validator
from app.models.task import TaskStatus


class TaskBase(BaseModel):
    title: str = Field(..., min_length=1, max_length=255)
    description: str = Field(..., min_length=1)
    instructions_md: str = Field(..., min_length=1)
    category: str = Field(..., min_length=1, max_length=100)
    expected_duration_min: int = Field(..., gt=0)
    expected_duration_max: int = Field(..., gt=0)
    reward_amount: float = Field(..., ge=0)
    max_submissions: int = Field(default=1000, gt=0)

    @model_validator(mode="after")
    def validate_duration_range(self):
        if self.expected_duration_max < self.expected_duration_min:
            raise ValueError("expected_duration_max must be >= expected_duration_min")
        return self


class TaskCreate(TaskBase):
    pass


class TaskResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    title: str
    description: str
    category: str
    expected_duration_min: int
    expected_duration_max: int
    reward_amount: float
    status: TaskStatus
    version: int
    created_at: datetime


class TaskDetail(TaskResponse):
    instructions_md: str
    max_submissions: int


class TaskEligibility(BaseModel):
    task_id: str
    eligible: bool
    reason: Optional[str] = None
    remaining_submissions: int
