import enum
import uuid
from datetime import datetime, timezone
from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    Enum as SQLEnum,
    Float,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.orm import relationship
from app.core.database import Base


class MotionCaptureStatus(str, enum.Enum):
    PENDING = "PENDING"
    EXTRACTED = "EXTRACTED"
    FAILED = "FAILED"


class UserSocialProfile(Base):
    __tablename__ = "user_profiles"

    user_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    username = Column(String(64), unique=True, index=True, nullable=False)
    bio = Column(String(300), default="", nullable=False)
    avatar_url = Column(String(500), nullable=True)
    followers_count = Column(Integer, default=0, nullable=False)
    following_count = Column(Integer, default=0, nullable=False)
    likes_received_count = Column(Integer, default=0, nullable=False)
    updated_at = Column(
        DateTime,
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    user = relationship("User")


class Reel(Base):
    __tablename__ = "reels"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    creator_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    submission_id = Column(String(36), ForeignKey("submissions.id", ondelete="SET NULL"), nullable=True)
    caption = Column(Text, default="", nullable=False)
    hashtags = Column(String(500), default="", nullable=False)
    music_title = Column(String(160), default="Original Sound · ROBOLENS", nullable=False)
    motion_category = Column(String(100), default="human_manipulation", nullable=False, index=True)
    capture_motion_for_robots = Column(Boolean, default=True, nullable=False)

    video_path = Column(String(500), nullable=True)
    video_url = Column(String(500), nullable=False)
    thumbnail_path = Column(String(500), nullable=True)
    thumbnail_url = Column(String(500), nullable=True)
    duration_ms = Column(Integer, default=0, nullable=False)
    fps = Column(Float, default=30.0, nullable=False)
    width = Column(Integer, default=720, nullable=False)
    height = Column(Integer, default=1280, nullable=False)

    views_count = Column(Integer, default=0, nullable=False)
    likes_count = Column(Integer, default=0, nullable=False)
    comments_count = Column(Integer, default=0, nullable=False)
    shares_count = Column(Integer, default=0, nullable=False)
    saves_count = Column(Integer, default=0, nullable=False)

    motion_status = Column(
        SQLEnum(MotionCaptureStatus),
        default=MotionCaptureStatus.PENDING,
        nullable=False,
        index=True,
    )
    trajectory_path = Column(String(500), nullable=True)
    trajectory_url = Column(String(500), nullable=True)
    motion_summary_json = Column(Text, nullable=True)
    motion_frames_count = Column(Integer, default=0, nullable=False)
    robot_readiness_score = Column(Float, default=0.0, nullable=False)

    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc), nullable=False, index=True)
    updated_at = Column(
        DateTime,
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    creator = relationship("User")
    likes = relationship("ReelLike", back_populates="reel", cascade="all, delete-orphan")
    comments = relationship("ReelComment", back_populates="reel", cascade="all, delete-orphan")
    saves = relationship("ReelSave", back_populates="reel", cascade="all, delete-orphan")
    shares = relationship("ReelShare", back_populates="reel", cascade="all, delete-orphan")


class ReelLike(Base):
    __tablename__ = "reel_likes"
    __table_args__ = (UniqueConstraint("reel_id", "user_id", name="uq_reel_like"),)

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    reel_id = Column(String(36), ForeignKey("reels.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc), nullable=False)

    reel = relationship("Reel", back_populates="likes")


class ReelComment(Base):
    __tablename__ = "reel_comments"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    reel_id = Column(String(36), ForeignKey("reels.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    parent_comment_id = Column(String(36), ForeignKey("reel_comments.id", ondelete="CASCADE"), nullable=True)
    body = Column(Text, nullable=False)
    likes_count = Column(Integer, default=0, nullable=False)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc), nullable=False, index=True)

    reel = relationship("Reel", back_populates="comments")
    author = relationship("User")


class ReelSave(Base):
    __tablename__ = "reel_saves"
    __table_args__ = (UniqueConstraint("reel_id", "user_id", name="uq_reel_save"),)

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    reel_id = Column(String(36), ForeignKey("reels.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc), nullable=False)

    reel = relationship("Reel", back_populates="saves")


class ReelShare(Base):
    __tablename__ = "reel_shares"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    reel_id = Column(String(36), ForeignKey("reels.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id = Column(String(36), ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    channel = Column(String(50), default="copy_link", nullable=False)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc), nullable=False)

    reel = relationship("Reel", back_populates="shares")


class UserFollow(Base):
    __tablename__ = "user_follows"
    __table_args__ = (UniqueConstraint("follower_id", "following_id", name="uq_user_follow"),)

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    follower_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    following_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc), nullable=False)


class Notification(Base):
    __tablename__ = "notifications"

    id = Column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    user_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    actor_id = Column(String(36), ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    type = Column(String(32), nullable=False)  # LIKE, COMMENT, FOLLOW, MOTION_READY
    reel_id = Column(String(36), ForeignKey("reels.id", ondelete="CASCADE"), nullable=True)
    message = Column(String(300), nullable=False)
    is_read = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc), nullable=False, index=True)
