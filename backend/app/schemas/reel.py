from datetime import datetime
from typing import Any, Dict, List, Optional
from pydantic import BaseModel, Field


class CreatorSummary(BaseModel):
    user_id: str
    username: str
    full_name: Optional[str] = None
    avatar_url: Optional[str] = None
    is_following: bool = False


class MotionPhaseItem(BaseModel):
    label: str
    start_time_ms: int
    end_time_ms: int
    confidence: float


class ReelResponse(BaseModel):
    id: str
    creator: CreatorSummary
    caption: str
    hashtags: List[str] = []
    music_title: str
    motion_category: str
    capture_motion_for_robots: bool
    video_url: str
    thumbnail_url: Optional[str] = None
    duration_ms: int
    fps: float
    width: int
    height: int
    views_count: int
    likes_count: int
    comments_count: int
    shares_count: int
    saves_count: int
    is_liked: bool = False
    is_saved: bool = False
    motion_status: str
    trajectory_url: Optional[str] = None
    motion_frames_count: int = 0
    robot_readiness_score: float = 0.0
    motion_phases: List[MotionPhaseItem] = []
    filter_preset: str = "original"
    visibility: str = "everyone"
    allow_comments: bool = True
    speed: str = "1x"
    created_at: datetime


class ReelCommentCreate(BaseModel):
    body: str = Field(..., min_length=1, max_length=500)
    parent_comment_id: Optional[str] = None


class ReelCommentResponse(BaseModel):
    id: str
    reel_id: str
    user_id: str
    username: str
    full_name: Optional[str] = None
    avatar_url: Optional[str] = None
    parent_comment_id: Optional[str] = None
    body: str
    likes_count: int = 0
    created_at: datetime


class ReelShareRequest(BaseModel):
    channel: str = Field(default="copy_link", min_length=1, max_length=50)


class PublicProfileResponse(BaseModel):
    user_id: str
    username: str
    full_name: Optional[str] = None
    bio: str = ""
    avatar_url: Optional[str] = None
    role: str
    followers_count: int = 0
    following_count: int = 0
    likes_received_count: int = 0
    reels_count: int = 0
    is_following: bool = False


class SocialProfileUpdate(BaseModel):
    full_name: Optional[str] = Field(default=None, max_length=255)
    username: Optional[str] = Field(default=None, min_length=3, max_length=40, pattern=r"^[a-zA-Z0-9_.]+$")
    bio: Optional[str] = Field(default=None, max_length=300)
    avatar_url: Optional[str] = Field(default=None, max_length=500)


class NotificationResponse(BaseModel):
    id: str
    type: str
    message: str
    reel_id: Optional[str] = None
    actor_username: Optional[str] = None
    is_read: bool
    created_at: datetime


class ReelMotionDetail(BaseModel):
    reel_id: str
    motion_status: str
    motion_category: str
    robot_readiness_score: float
    motion_frames_count: int
    fps: float
    duration_ms: int
    trajectory_url: Optional[str] = None
    summary: Dict[str, Any] = {}
    sample_trajectory: List[Dict[str, Any]] = []
