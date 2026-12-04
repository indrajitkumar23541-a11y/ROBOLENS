import json
import os
import re
import sys
import uuid
from typing import Any, Dict, List, Optional

_REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "..", ".."))
if _REPO_ROOT not in sys.path:
    sys.path.insert(0, _REPO_ROOT)

from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    HTTPException,
    Query,
    Request,
    Response,
    UploadFile,
    status,
)
from fastapi.responses import FileResponse, StreamingResponse
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from app.api.deps import get_current_active_user, get_optional_current_user
from app.core.config import settings
from app.core.database import get_db
from app.core.security import get_password_hash
from app.models.reel import (
    MotionCaptureStatus,
    Notification,
    Reel,
    ReelComment,
    ReelLike,
    ReelSave,
    ReelShare,
    UserFollow,
    UserSocialProfile,
)
from app.models.user import User, UserRole
from app.schemas.common import ApiResponse
from app.schemas.reel import (
    CreatorSummary,
    MotionPhaseItem,
    NotificationResponse,
    PublicProfileResponse,
    ReelCommentCreate,
    ReelCommentResponse,
    ReelMotionDetail,
    ReelResponse,
    ReelShareRequest,
    SocialProfileUpdate,
)
from workers.activities.motion_capture import (
    create_sample_robotics_reel_mp4,
    extract_reel_motion_capture,
)

router = APIRouter()

MEDIA_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "..", "media_store", "reels"))
os.makedirs(MEDIA_ROOT, exist_ok=True)

ALLOWED_VIDEO_EXTENSIONS = {".mp4", ".webm", ".mov", ".mkv"}


def _slugify_username(raw: str) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9_.]+", "_", raw.lower()).strip("_")
    return (cleaned or "robolens_user")[:36]


def ensure_social_profile(db: Session, user: User) -> UserSocialProfile:
    """Ensure a User has a corresponding social profile row with unique @username."""
    profile = db.query(UserSocialProfile).filter(UserSocialProfile.user_id == user.id).first()
    if profile:
        return profile

    base = _slugify_username((user.full_name or user.email.split("@")[0]))
    candidate = base
    suffix = 1
    while db.query(UserSocialProfile).filter(UserSocialProfile.username == candidate).first():
        candidate = f"{base[:28]}_{suffix}"
        suffix += 1

    profile = UserSocialProfile(
        user_id=user.id,
        username=candidate,
        bio="Physical AI Creator · Teaching robots through real-world motion.",
    )
    db.add(profile)
    db.commit()
    db.refresh(profile)
    return profile


def _serialize_reel(
    db: Session,
    reel: Reel,
    viewer: Optional[User],
) -> ReelResponse:
    creator = reel.creator or db.query(User).filter(User.id == reel.creator_id).first()
    profile = ensure_social_profile(db, creator) if creator else None

    is_liked = False
    is_saved = False
    is_following = False
    if viewer:
        is_liked = db.query(ReelLike.id).filter(
            ReelLike.reel_id == reel.id, ReelLike.user_id == viewer.id
        ).first() is not None
        is_saved = db.query(ReelSave.id).filter(
            ReelSave.reel_id == reel.id, ReelSave.user_id == viewer.id
        ).first() is not None
        is_following = db.query(UserFollow.id).filter(
            UserFollow.follower_id == viewer.id, UserFollow.following_id == reel.creator_id
        ).first() is not None

    phases: List[MotionPhaseItem] = []
    studio_meta: Dict[str, Any] = {}
    if reel.motion_summary_json:
        try:
            summary = json.loads(reel.motion_summary_json)
            studio_meta = summary.get("studio") if isinstance(summary.get("studio"), dict) else {}
            for p in summary.get("action_phases", []):
                phases.append(
                    MotionPhaseItem(
                        label=str(p.get("label", "action")),
                        start_time_ms=int(p.get("start_time_ms", 0)),
                        end_time_ms=int(p.get("end_time_ms", 1000)),
                        confidence=float(p.get("confidence", 0.85)),
                    )
                )
        except Exception:
            phases = []
            studio_meta = {}

    tags = [t.strip() for t in (reel.hashtags or "").split(",") if t.strip()]
    return ReelResponse(
        id=reel.id,
        creator=CreatorSummary(
            user_id=reel.creator_id,
            username=profile.username if profile else "robolens_creator",
            full_name=creator.full_name if creator else "ROBOLENS Creator",
            avatar_url=profile.avatar_url if profile else None,
            is_following=is_following,
        ),
        caption=reel.caption,
        hashtags=tags,
        music_title=reel.music_title,
        motion_category=reel.motion_category,
        capture_motion_for_robots=reel.capture_motion_for_robots,
        video_url=reel.video_url,
        thumbnail_url=reel.thumbnail_url,
        duration_ms=reel.duration_ms,
        fps=reel.fps,
        width=reel.width,
        height=reel.height,
        views_count=reel.views_count,
        likes_count=reel.likes_count,
        comments_count=reel.comments_count,
        shares_count=reel.shares_count,
        saves_count=reel.saves_count,
        is_liked=is_liked,
        is_saved=is_saved,
        motion_status=reel.motion_status.value if hasattr(reel.motion_status, "value") else str(reel.motion_status),
        trajectory_url=reel.trajectory_url,
        motion_frames_count=reel.motion_frames_count,
        robot_readiness_score=reel.robot_readiness_score,
        motion_phases=phases,
        filter_preset=str(studio_meta.get("filter_preset") or "original"),
        visibility=str(studio_meta.get("visibility") or "everyone"),
        allow_comments=bool(studio_meta.get("allow_comments", True)),
        speed=str(studio_meta.get("speed") or "1x"),
        created_at=reel.created_at,
    )


def _seed_initial_reels_if_empty(db: Session) -> None:
    """Seed 3 real playable robotics demonstration Reels with extracted motion capture."""
    if db.query(Reel.id).first() is not None:
        return

    demo_accounts = [
        ("robolens.lab@robolens.ai", "ROBOLENS Lab", "robolens_lab", "Official Physical AI & Dexterous Robotics Lab."),
        ("aria.motion@robolens.ai", "Aria Motion", "aria_motion", "Everyday household motion creator for robot learning."),
        ("dexter.bot@robolens.ai", "Dexter Robotics", "dexter_robotics", "Precision assembly & manipulation clips."),
    ]
    users: List[User] = []
    for email, full_name, uname, bio in demo_accounts:
        user = db.query(User).filter(User.email == email).first()
        if not user:
            user = User(
                email=email,
                hashed_password=get_password_hash("DemoReelPass123!"),
                full_name=full_name,
                role=UserRole.CONTRIBUTOR,
                is_active=True,
            )
            db.add(user)
            db.flush()
        prof = db.query(UserSocialProfile).filter(UserSocialProfile.user_id == user.id).first()
        if not prof:
            db.add(UserSocialProfile(user_id=user.id, username=uname, bio=bio))
            db.flush()
        users.append(user)

    samples = [
        {
            "id": "reel_demo_cup_pick_01",
            "creator": users[0],
            "caption": "Tabletop cup pick & place arc — clean top-down wrist trajectory for robot imitation!",
            "hashtags": "robotics,manipulation,pickandplace,physicalai",
            "music_title": "RoboBeats · Servo Pulse",
            "motion_category": "tabletop_manipulation",
            "views": 1840,
            "likes": 248,
        },
        {
            "id": "reel_demo_drawer_pull_02",
            "creator": users[1],
            "caption": "Smooth cabinet handle pull + item placement motion demo #kitchenbot #household",
            "hashtags": "kitchenbot,household,motioncapture,lerobot",
            "music_title": "Original Sound · @aria_motion",
            "motion_category": "household_manipulation",
            "views": 1290,
            "likes": 176,
        },
        {
            "id": "reel_demo_peg_align_03",
            "creator": users[2],
            "caption": "Precision vertical peg-in-hole insertion with low-jitter hand motion",
            "hashtags": "precision,assembly,robottraining,cv",
            "music_title": "Synth Lab · Telemetry 120",
            "motion_category": "precision_assembly",
            "views": 960,
            "likes": 142,
        },
    ]

    for idx, item in enumerate(samples):
        reel_dir = os.path.join(MEDIA_ROOT, item["id"])
        os.makedirs(reel_dir, exist_ok=True)
        video_path = os.path.join(reel_dir, "video.webm")
        thumb_path = os.path.join(reel_dir, "thumb.jpg")
        traj_path = os.path.join(reel_dir, "trajectory.json")

        if not os.path.exists(video_path):
            create_sample_robotics_reel_mp4(video_path, variant=idx)

        cap_res = extract_reel_motion_capture(
            video_file_path=video_path,
            motion_category=item["motion_category"],
            thumbnail_output_path=thumb_path,
            trajectory_output_path=traj_path,
        )

        reel = Reel(
            id=item["id"],
            creator_id=item["creator"].id,
            caption=item["caption"],
            hashtags=item["hashtags"],
            music_title=item["music_title"],
            motion_category=item["motion_category"],
            capture_motion_for_robots=True,
            video_path=video_path,
            video_url=f"/api/v1/reels/{item['id']}/stream",
            thumbnail_path=thumb_path,
            thumbnail_url=f"/api/v1/reels/{item['id']}/thumbnail",
            duration_ms=cap_res.get("duration_ms", 4000),
            fps=cap_res.get("fps", 24.0),
            width=cap_res.get("width", 540),
            height=cap_res.get("height", 960),
            views_count=item["views"],
            likes_count=item["likes"],
            motion_status=MotionCaptureStatus.EXTRACTED if cap_res.get("success") else MotionCaptureStatus.FAILED,
            trajectory_path=traj_path if cap_res.get("success") else None,
            trajectory_url=f"/api/v1/reels/{item['id']}/motion/download" if cap_res.get("success") else None,
            motion_summary_json=json.dumps(cap_res.get("summary", {})),
            motion_frames_count=cap_res.get("frames_count", 0),
            robot_readiness_score=cap_res.get("robot_readiness_score", 88.0),
        )
        db.add(reel)

    db.commit()


@router.get("/feed", response_model=ApiResponse[List[ReelResponse]])
def get_reels_feed(
    tab: str = Query("for_you", pattern="^(for_you|following)$"),
    category: Optional[str] = Query(None),
    q: Optional[str] = Query(None),
    skip: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=50),
    db: Session = Depends(get_db),
    viewer: Optional[User] = Depends(get_optional_current_user),
) -> Any:
    """TikTok-style For You & Following vertical Reels feed with motion telemetry."""
    _seed_initial_reels_if_empty(db)

    query = db.query(Reel)
    if tab == "following":
        if not viewer:
            return ApiResponse(data=[])
        following_ids = [
            row[0]
            for row in db.query(UserFollow.following_id).filter(UserFollow.follower_id == viewer.id).all()
        ]
        if not following_ids:
            return ApiResponse(data=[])
        query = query.filter(Reel.creator_id.in_(following_ids))

    if category and category.upper() != "ALL":
        query = query.filter(Reel.motion_category == category)

    if q and q.strip():
        like_term = f"%{q.strip()}%"
        query = query.filter(
            or_(
                Reel.caption.ilike(like_term),
                Reel.hashtags.ilike(like_term),
                Reel.motion_category.ilike(like_term),
            )
        )

    reels = query.order_by(Reel.created_at.desc()).offset(skip).limit(limit).all()
    serialized = [_serialize_reel(db, r, viewer) for r in reels]
    visible: List[ReelResponse] = []
    for item in serialized:
        if item.visibility == "only_me" and (not viewer or item.creator.user_id != viewer.id):
            continue
        if item.visibility == "followers" and (not viewer or (item.creator.user_id != viewer.id and not item.creator.is_following)):
            continue
        visible.append(item)
    return ApiResponse(data=visible)


@router.post("/upload", response_model=ApiResponse[ReelResponse], status_code=status.HTTP_201_CREATED)
async def upload_reel(
    file: UploadFile = File(...),
    caption: str = Form(default=""),
    hashtags: str = Form(default="robotics,motion"),
    music_title: str = Form(default="Original Sound · ROBOLENS"),
    motion_category: str = Form(default="human_manipulation"),
    capture_motion_for_robots: bool = Form(default=True),
    filter_preset: str = Form(default="original"),
    visibility: str = Form(default="everyone"),
    allow_comments: bool = Form(default=True),
    speed: str = Form(default="1x"),
    cover_time_ms: int = Form(default=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
) -> Any:
    """
    Upload a vertical Reel (camera recording or gallery video), store locally/S3,
    extract cover thumbnail, and automatically run Robot Motion Capture pipeline.
    """
    ensure_social_profile(db, current_user)
    orig_name = file.filename or "reel.webm"
    ext = os.path.splitext(orig_name)[1].lower()
    if ext not in ALLOWED_VIDEO_EXTENSIONS:
        ext = ".webm" if "webm" in (file.content_type or "").lower() else ".mp4"

    reel_id = str(uuid.uuid4())
    reel_dir = os.path.join(MEDIA_ROOT, reel_id)
    os.makedirs(reel_dir, exist_ok=True)
    video_path = os.path.join(reel_dir, f"video{ext}")
    thumb_path = os.path.join(reel_dir, "thumb.jpg")
    traj_path = os.path.join(reel_dir, "trajectory.json")

    total_written = 0
    with open(video_path, "wb") as out:
        while True:
            chunk = await file.read(1024 * 1024)
            if not chunk:
                break
            total_written += len(chunk)
            if total_written > settings.MAX_UPLOAD_SIZE_BYTES:
                out.close()
                os.remove(video_path)
                raise HTTPException(status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, detail="Video exceeds size limit")
            out.write(chunk)

    if total_written == 0:
        os.remove(video_path)
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Uploaded video file is empty")

    duration_ms, fps, width, height = 4000, 30.0, 540, 960
    motion_status = MotionCaptureStatus.PENDING
    trajectory_url = None
    summary_json = None
    frames_count = 0
    readiness = 0.0

    if capture_motion_for_robots:
        cap_res = extract_reel_motion_capture(
            video_file_path=video_path,
            motion_category=motion_category,
            thumbnail_output_path=thumb_path,
            trajectory_output_path=traj_path,
        )
        if cap_res.get("success"):
            duration_ms = cap_res["duration_ms"]
            fps = cap_res["fps"]
            width = cap_res["width"]
            height = cap_res["height"]
            motion_status = MotionCaptureStatus.EXTRACTED
            trajectory_url = f"/api/v1/reels/{reel_id}/motion/download"
            summary_json = json.dumps(cap_res["summary"])
            frames_count = cap_res["frames_count"]
            readiness = cap_res["robot_readiness_score"]
        else:
            motion_status = MotionCaptureStatus.FAILED

    summary_payload: Dict[str, Any] = {}
    if summary_json:
        try:
            summary_payload = json.loads(summary_json)
        except Exception:
            summary_payload = {}
    summary_payload["studio"] = {
        "filter_preset": (filter_preset or "original").strip()[:32],
        "visibility": (visibility or "everyone").strip()[:24],
        "allow_comments": bool(allow_comments),
        "speed": (speed or "1x").strip()[:10],
        "cover_time_ms": max(0, int(cover_time_ms or 0)),
    }
    summary_json = json.dumps(summary_payload)

    clean_tags = ",".join(t.lstrip("#").strip() for t in re.split(r"[,\s]+", hashtags) if t.strip())
    reel = Reel(
        id=reel_id,
        creator_id=current_user.id,
        caption=caption.strip() or "Captured real-world motion demonstration",
        hashtags=clean_tags,
        music_title=music_title.strip() or "Original Sound · ROBOLENS",
        motion_category=motion_category.strip() or "human_manipulation",
        capture_motion_for_robots=capture_motion_for_robots,
        video_path=video_path,
        video_url=f"/api/v1/reels/{reel_id}/stream",
        thumbnail_path=thumb_path if os.path.exists(thumb_path) else None,
        thumbnail_url=f"/api/v1/reels/{reel_id}/thumbnail",
        duration_ms=duration_ms,
        fps=fps,
        width=width,
        height=height,
        motion_status=motion_status,
        trajectory_path=traj_path if trajectory_url else None,
        trajectory_url=trajectory_url,
        motion_summary_json=summary_json,
        motion_frames_count=frames_count,
        robot_readiness_score=readiness,
    )
    db.add(reel)

    if motion_status == MotionCaptureStatus.EXTRACTED:
        db.add(
            Notification(
                user_id=current_user.id,
                actor_id=current_user.id,
                type="MOTION_READY",
                reel_id=reel.id,
                message=f"Robot motion capture ready: {frames_count} trajectory frames ({readiness}% readiness).",
            )
        )

    db.commit()
    db.refresh(reel)
    return ApiResponse(data=_serialize_reel(db, reel, current_user))


def _guess_video_mime(path: str) -> str:
    ext = os.path.splitext(path)[1].lower()
    if ext == ".webm":
        return "video/webm"
    if ext == ".mov":
        return "video/quicktime"
    return "video/mp4"


@router.get("/{reel_id}/stream")
def stream_reel_video(reel_id: str, request: Request, db: Session = Depends(get_db)):
    """Stream reel video with HTTP 206 Byte-Range support for smooth mobile seeking & looping."""
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel or not reel.video_path or not os.path.exists(reel.video_path):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reel video not found")

    file_size = os.path.getsize(reel.video_path)
    media_type = _guess_video_mime(reel.video_path)
    range_header = request.headers.get("range")

    if range_header:
        m = re.match(r"bytes=(\d+)-(\d*)", range_header.strip())
        if m:
            start = int(m.group(1))
            end = int(m.group(2)) if m.group(2) else min(file_size - 1, start + (1024 * 1024) - 1)
            end = min(end, file_size - 1)
            if start <= end and start < file_size:
                length = end - start + 1

                def _iter_range():
                    with open(reel.video_path, "rb") as f:
                        f.seek(start)
                        remaining = length
                        while remaining > 0:
                            data = f.read(min(65536, remaining))
                            if not data:
                                break
                            remaining -= len(data)
                            yield data

                return StreamingResponse(
                    _iter_range(),
                    status_code=206,
                    media_type=media_type,
                    headers={
                        "Content-Range": f"bytes {start}-{end}/{file_size}",
                        "Accept-Ranges": "bytes",
                        "Content-Length": str(length),
                    },
                )

    return FileResponse(reel.video_path, media_type=media_type, headers={"Accept-Ranges": "bytes"})


@router.get("/{reel_id}/thumbnail")
def get_reel_thumbnail(reel_id: str, db: Session = Depends(get_db)):
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if reel and reel.thumbnail_path and os.path.exists(reel.thumbnail_path):
        return FileResponse(reel.thumbnail_path, media_type="image/jpeg")
    fallback = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "static", "robolens-logo.png"))
    if os.path.exists(fallback):
        return FileResponse(fallback, media_type="image/png")
    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Thumbnail not found")


@router.get("/motion/export")
def export_motion_training_bundle(
    category: Optional[str] = Query(None),
    db: Session = Depends(get_db),
):
    """Export all motion-captured Reels into a free LeRobot-ready JSON dataset manifest."""
    query = db.query(Reel).filter(Reel.motion_status == MotionCaptureStatus.EXTRACTED)
    if category and category.upper() != "ALL":
        query = query.filter(Reel.motion_category == category)
    reels = query.order_by(Reel.created_at.desc()).limit(100).all()

    episodes: List[Dict[str, Any]] = []
    for r in reels:
        summary = {}
        if r.motion_summary_json:
            try:
                summary = json.loads(r.motion_summary_json)
            except Exception:
                summary = {}
        episodes.append(
            {
                "episode_id": r.id,
                "creator_id": r.creator_id,
                "motion_category": r.motion_category,
                "fps": r.fps,
                "duration_ms": r.duration_ms,
                "robot_readiness_score": r.robot_readiness_score,
                "motion_frames_count": r.motion_frames_count,
                "video_url": r.video_url,
                "trajectory_url": r.trajectory_url,
                "summary": summary,
            }
        )

    payload = json.dumps(
        {
            "format": "robolens-motion-lerobot-v1",
            "total_episodes": len(episodes),
            "episodes": episodes,
        },
        indent=2,
    )
    return Response(
        content=payload,
        media_type="application/json",
        headers={"Content-Disposition": 'attachment; filename="robolens_motion_dataset.json"'},
    )


@router.get("/{reel_id}/motion", response_model=ApiResponse[ReelMotionDetail])
def get_reel_motion_detail(reel_id: str, db: Session = Depends(get_db)) -> Any:
    """Return extracted robot movement telemetry, action phases, and trajectory preview."""
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reel not found")

    summary: Dict[str, Any] = {}
    sample_traj: List[Dict[str, Any]] = []
    if reel.trajectory_path and os.path.exists(reel.trajectory_path):
        try:
            with open(reel.trajectory_path, "r", encoding="utf-8") as f:
                raw = json.load(f)
                summary = raw.get("summary", {})
                sample_traj = raw.get("trajectory", [])[:40]
        except Exception:
            pass
    elif reel.motion_summary_json:
        try:
            summary = json.loads(reel.motion_summary_json)
        except Exception:
            summary = {}

    return ApiResponse(
        data=ReelMotionDetail(
            reel_id=reel.id,
            motion_status=reel.motion_status.value if hasattr(reel.motion_status, "value") else str(reel.motion_status),
            motion_category=reel.motion_category,
            robot_readiness_score=reel.robot_readiness_score,
            motion_frames_count=reel.motion_frames_count,
            fps=reel.fps,
            duration_ms=reel.duration_ms,
            trajectory_url=reel.trajectory_url,
            summary=summary,
            sample_trajectory=sample_traj,
        )
    )


@router.get("/{reel_id}/motion/download")
def download_reel_trajectory(reel_id: str, db: Session = Depends(get_db)):
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel or not reel.trajectory_path or not os.path.exists(reel.trajectory_path):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Trajectory file not found")
    return FileResponse(
        reel.trajectory_path,
        media_type="application/json",
        filename=f"robolens_motion_{reel_id}.json",
    )


@router.post("/{reel_id}/view")
def record_reel_view(reel_id: str, db: Session = Depends(get_db)) -> Any:
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reel not found")
    reel.views_count += 1
    db.commit()
    return ApiResponse(data={"reel_id": reel.id, "views_count": reel.views_count})


@router.post("/{reel_id}/like")
def toggle_reel_like(
    reel_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
) -> Any:
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reel not found")

    creator = db.query(User).filter(User.id == reel.creator_id).first()
    creator_profile = ensure_social_profile(db, creator) if creator else None
    actor_profile = ensure_social_profile(db, current_user)

    existing = db.query(ReelLike).filter(
        ReelLike.reel_id == reel.id, ReelLike.user_id == current_user.id
    ).first()
    if existing:
        db.delete(existing)
        reel.likes_count = max(0, reel.likes_count - 1)
        if creator_profile:
            creator_profile.likes_received_count = max(0, creator_profile.likes_received_count - 1)
        liked = False
    else:
        db.add(ReelLike(reel_id=reel.id, user_id=current_user.id))
        reel.likes_count += 1
        if creator_profile:
            creator_profile.likes_received_count += 1
        liked = True
        if reel.creator_id != current_user.id:
            db.add(
                Notification(
                    user_id=reel.creator_id,
                    actor_id=current_user.id,
                    type="LIKE",
                    reel_id=reel.id,
                    message=f"@{actor_profile.username} liked your reel.",
                )
            )

    db.commit()
    return ApiResponse(data={"reel_id": reel.id, "is_liked": liked, "likes_count": reel.likes_count})


@router.post("/{reel_id}/save")
def toggle_reel_save(
    reel_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
) -> Any:
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reel not found")

    existing = db.query(ReelSave).filter(
        ReelSave.reel_id == reel.id, ReelSave.user_id == current_user.id
    ).first()
    if existing:
        db.delete(existing)
        reel.saves_count = max(0, reel.saves_count - 1)
        saved = False
    else:
        db.add(ReelSave(reel_id=reel.id, user_id=current_user.id))
        reel.saves_count += 1
        saved = True

    db.commit()
    return ApiResponse(data={"reel_id": reel.id, "is_saved": saved, "saves_count": reel.saves_count})


@router.post("/{reel_id}/share")
def share_reel(
    reel_id: str,
    req: ReelShareRequest,
    request: Request,
    db: Session = Depends(get_db),
    viewer: Optional[User] = Depends(get_optional_current_user),
) -> Any:
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reel not found")

    db.add(ReelShare(reel_id=reel.id, user_id=viewer.id if viewer else None, channel=req.channel))
    reel.shares_count += 1
    db.commit()
    base = str(request.base_url).rstrip("/")
    return ApiResponse(
        data={
            "reel_id": reel.id,
            "shares_count": reel.shares_count,
            "share_url": f"{base}/?reel={reel.id}",
        }
    )


@router.get("/{reel_id}/comments", response_model=ApiResponse[List[ReelCommentResponse]])
def list_reel_comments(reel_id: str, db: Session = Depends(get_db)) -> Any:
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reel not found")

    rows = (
        db.query(ReelComment)
        .filter(ReelComment.reel_id == reel_id)
        .order_by(ReelComment.created_at.desc())
        .limit(100)
        .all()
    )
    res: List[ReelCommentResponse] = []
    for c in rows:
        author = c.author or db.query(User).filter(User.id == c.user_id).first()
        prof = ensure_social_profile(db, author) if author else None
        res.append(
            ReelCommentResponse(
                id=c.id,
                reel_id=c.reel_id,
                user_id=c.user_id,
                username=prof.username if prof else "user",
                full_name=author.full_name if author else "Contributor",
                avatar_url=prof.avatar_url if prof else None,
                parent_comment_id=c.parent_comment_id,
                body=c.body,
                likes_count=c.likes_count,
                created_at=c.created_at,
            )
        )
    return ApiResponse(data=res)


@router.post("/{reel_id}/comments", response_model=ApiResponse[ReelCommentResponse], status_code=status.HTTP_201_CREATED)
def add_reel_comment(
    reel_id: str,
    comment_in: ReelCommentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
) -> Any:
    reel = db.query(Reel).filter(Reel.id == reel_id).first()
    if not reel:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Reel not found")

    prof = ensure_social_profile(db, current_user)
    comment = ReelComment(
        reel_id=reel.id,
        user_id=current_user.id,
        parent_comment_id=comment_in.parent_comment_id,
        body=comment_in.body.strip(),
    )
    db.add(comment)
    reel.comments_count += 1
    if reel.creator_id != current_user.id:
        db.add(
            Notification(
                user_id=reel.creator_id,
                actor_id=current_user.id,
                type="COMMENT",
                reel_id=reel.id,
                message=f"@{prof.username} commented: {comment.body[:70]}",
            )
        )
    db.commit()
    db.refresh(comment)
    return ApiResponse(
        data=ReelCommentResponse(
            id=comment.id,
            reel_id=comment.reel_id,
            user_id=current_user.id,
            username=prof.username,
            full_name=current_user.full_name,
            avatar_url=prof.avatar_url,
            parent_comment_id=comment.parent_comment_id,
            body=comment.body,
            likes_count=0,
            created_at=comment.created_at,
        )
    )


@router.get("/users/{user_id}/profile", response_model=ApiResponse[PublicProfileResponse])
def get_creator_profile(
    user_id: str,
    db: Session = Depends(get_db),
    viewer: Optional[User] = Depends(get_optional_current_user),
) -> Any:
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    prof = ensure_social_profile(db, user)
    reels_count = db.query(func.count(Reel.id)).filter(Reel.creator_id == user.id).scalar() or 0
    is_following = False
    if viewer and viewer.id != user.id:
        is_following = db.query(UserFollow.id).filter(
            UserFollow.follower_id == viewer.id, UserFollow.following_id == user.id
        ).first() is not None

    return ApiResponse(
        data=PublicProfileResponse(
            user_id=user.id,
            username=prof.username,
            full_name=user.full_name,
            bio=prof.bio,
            avatar_url=prof.avatar_url,
            role=user.role.value,
            followers_count=prof.followers_count,
            following_count=prof.following_count,
            likes_received_count=prof.likes_received_count,
            reels_count=reels_count,
            is_following=is_following,
        )
    )


@router.get("/users/{user_id}/videos", response_model=ApiResponse[List[ReelResponse]])
def list_user_reels(
    user_id: str,
    tab: str = Query("posts", pattern="^(posts|saved|liked)$"),
    db: Session = Depends(get_db),
    viewer: Optional[User] = Depends(get_optional_current_user),
) -> Any:
    if tab == "posts":
        reels = db.query(Reel).filter(Reel.creator_id == user_id).order_by(Reel.created_at.desc()).all()
    elif tab == "saved":
        saved_ids = [r[0] for r in db.query(ReelSave.reel_id).filter(ReelSave.user_id == user_id).all()]
        reels = db.query(Reel).filter(Reel.id.in_(saved_ids)).order_by(Reel.created_at.desc()).all() if saved_ids else []
    else:
        liked_ids = [r[0] for r in db.query(ReelLike.reel_id).filter(ReelLike.user_id == user_id).all()]
        reels = db.query(Reel).filter(Reel.id.in_(liked_ids)).order_by(Reel.created_at.desc()).all() if liked_ids else []

    return ApiResponse(data=[_serialize_reel(db, r, viewer) for r in reels])


@router.post("/users/{user_id}/follow")
def toggle_follow_user(
    user_id: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
) -> Any:
    if user_id == current_user.id:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot follow yourself")
    target = db.query(User).filter(User.id == user_id).first()
    if not target:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Creator not found")

    me_prof = ensure_social_profile(db, current_user)
    target_prof = ensure_social_profile(db, target)

    existing = db.query(UserFollow).filter(
        UserFollow.follower_id == current_user.id, UserFollow.following_id == target.id
    ).first()
    if existing:
        db.delete(existing)
        me_prof.following_count = max(0, me_prof.following_count - 1)
        target_prof.followers_count = max(0, target_prof.followers_count - 1)
        following = False
    else:
        db.add(UserFollow(follower_id=current_user.id, following_id=target.id))
        me_prof.following_count += 1
        target_prof.followers_count += 1
        following = True
        db.add(
            Notification(
                user_id=target.id,
                actor_id=current_user.id,
                type="FOLLOW",
                message=f"@{me_prof.username} started following you.",
            )
        )

    db.commit()
    return ApiResponse(
        data={
            "target_user_id": target.id,
            "is_following": following,
            "followers_count": target_prof.followers_count,
        }
    )


@router.put("/me/profile", response_model=ApiResponse[PublicProfileResponse])
def update_my_social_profile(
    update: SocialProfileUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
) -> Any:
    prof = ensure_social_profile(db, current_user)
    if update.full_name is not None:
        current_user.full_name = update.full_name.strip()
    if update.username is not None:
        new_uname = update.username.strip().lower()
        clash = db.query(UserSocialProfile).filter(
            UserSocialProfile.username == new_uname,
            UserSocialProfile.user_id != current_user.id,
        ).first()
        if clash:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Username is already taken")
        prof.username = new_uname
    if update.bio is not None:
        prof.bio = update.bio.strip()
    if update.avatar_url is not None:
        prof.avatar_url = update.avatar_url.strip()

    db.commit()
    return get_creator_profile(current_user.id, db, current_user)


@router.get("/notifications/list", response_model=ApiResponse[List[NotificationResponse]])
def list_my_notifications(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
) -> Any:
    rows = (
        db.query(Notification)
        .filter(Notification.user_id == current_user.id)
        .order_by(Notification.created_at.desc())
        .limit(50)
        .all()
    )
    out: List[NotificationResponse] = []
    for n in rows:
        actor_uname = None
        if n.actor_id:
            ap = db.query(UserSocialProfile).filter(UserSocialProfile.user_id == n.actor_id).first()
            actor_uname = ap.username if ap else None
        out.append(
            NotificationResponse(
                id=n.id,
                type=n.type,
                message=n.message,
                reel_id=n.reel_id,
                actor_username=actor_uname,
                is_read=n.is_read,
                created_at=n.created_at,
            )
        )
    return ApiResponse(data=out)


@router.post("/notifications/read")
def mark_notifications_read(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
) -> Any:
    db.query(Notification).filter(
        Notification.user_id == current_user.id,
        Notification.is_read == False,
    ).update({"is_read": True})
    db.commit()
    return ApiResponse(data={"marked_read": True})
