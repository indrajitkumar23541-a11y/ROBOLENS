import os
import tempfile
import pytest
from fastapi.testclient import TestClient

from app.core.config import settings
from app.core.middleware import rate_limiter
from app.core.security import create_access_token
from app.models.audit import AuditLog
from app.models.dataset import Dataset, DatasetVersion, DatasetVersionStatus
from app.models.submission import Submission, SubmissionStatus
from app.models.task import Task, TaskStatus
from app.models.user import User, UserRole
from app.services.token_store import token_store
from workers.activities.quality_checks import run_automated_quality_checks
from workers.activities.video_validation import validate_video_file
from workers.workflows.video_processing_workflow import VideoProcessingPipeline


@pytest.fixture(autouse=True)
def reset_in_memory_stores():
    token_store.reset_in_memory()
    rate_limiter.reset_in_memory()
    yield
    token_store.reset_in_memory()
    rate_limiter.reset_in_memory()


def test_security_headers_and_request_id(client: TestClient):
    resp = client.get("/api/v1/health/live", headers={"X-Request-ID": "req_custom_trace_01"})
    assert resp.status_code == 200
    assert resp.headers.get("X-Request-ID") == "req_custom_trace_01"
    assert resp.headers.get("X-Content-Type-Options") == "nosniff"
    assert resp.headers.get("X-Frame-Options") == "DENY"


def test_liveness_readiness_and_prometheus_metrics(client: TestClient):
    live = client.get("/api/v1/health/live")
    assert live.status_code == 200
    assert live.json()["data"]["status"] == "ALIVE"

    ready = client.get("/api/v1/health/ready")
    assert ready.status_code == 200
    assert ready.json()["data"]["services"]["database"] == "UP"

    metrics = client.get("/metrics")
    assert metrics.status_code == 200
    assert "robolens_http_requests_total" in metrics.text
    assert "robolens_http_request_duration_seconds_bucket" in metrics.text


def test_weak_password_rejected_on_register(client: TestClient):
    resp = client.post("/api/v1/auth/register", json={
        "email": "weakpw@example.com",
        "password": "short",
        "full_name": "Weak"
    })
    assert resp.status_code == 422


def test_logout_revokes_access_token_and_refresh_rotation_detects_replay(client: TestClient):
    reg = client.post("/api/v1/auth/register", json={
        "email": "session_sec@example.com",
        "password": "StrongPassword123",
        "full_name": "Session User"
    })
    assert reg.status_code == 201

    login = client.post("/api/v1/auth/login", data={
        "username": "session_sec@example.com",
        "password": "StrongPassword123"
    })
    assert login.status_code == 200
    tokens = login.json()["data"]
    access_1 = tokens["access_token"]
    refresh_1 = tokens["refresh_token"]

    # Rotate refresh_1 -> refresh_2
    ref_resp = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh_1})
    assert ref_resp.status_code == 200
    tokens_2 = ref_resp.json()["data"]
    access_2 = tokens_2["access_token"]
    refresh_2 = tokens_2["refresh_token"]
    assert refresh_2 != refresh_1

    # Replay of refresh_1 must fail AND revoke the entire family (including refresh_2)
    replay_resp = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh_1})
    assert replay_resp.status_code == 401

    after_replay = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh_2})
    assert after_replay.status_code == 401

    # Logout with access_2 must revoke access_2 immediately
    logout_resp = client.post(
        "/api/v1/auth/logout",
        headers={"Authorization": f"Bearer {access_2}"}
    )
    assert logout_resp.status_code == 200

    me_after_logout = client.get(
        "/api/v1/auth/users/me",
        headers={"Authorization": f"Bearer {access_2}"}
    )
    assert me_after_logout.status_code == 401
    # access_1 still works unless logged out explicitly (separate jti)
    assert client.get("/api/v1/auth/users/me", headers={"Authorization": f"Bearer {access_1}"}).status_code == 200


def test_rate_limiter_enforces_429_on_burst(client: TestClient, monkeypatch):
    monkeypatch.setattr(settings, "RATE_LIMIT_AUTH_REQUESTS", 3)
    monkeypatch.setattr(settings, "RATE_LIMIT_AUTH_WINDOW_SECONDS", 60)
    rate_limiter.reset_in_memory()

    for _ in range(3):
        r = client.post("/api/v1/auth/login", data={"username": "nobody@example.com", "password": "x"})
        assert r.status_code == 401

    blocked = client.post("/api/v1/auth/login", data={"username": "nobody@example.com", "password": "x"})
    assert blocked.status_code == 429
    assert blocked.json()["error"]["code"] == "RATE_LIMIT_EXCEEDED"
    assert "Retry-After" in blocked.headers


def test_idor_blocked_on_review_annotations_and_quota_enforced(client: TestClient, db_session):
    owner = User(
        id="idor_owner_1",
        email="owner1@example.com",
        hashed_password="x",
        role=UserRole.CONTRIBUTOR,
        is_active=True
    )
    attacker = User(
        id="idor_attacker_2",
        email="attacker2@example.com",
        hashed_password="x",
        role=UserRole.CONTRIBUTOR,
        is_active=True
    )
    task = Task(
        id="quota_task_1",
        title="Limited Quota Task",
        description="Single-slot task",
        instructions_md="Follow instructions",
        category="pick_and_place",
        expected_duration_min=5,
        expected_duration_max=60,
        reward_amount=10.0,
        status=TaskStatus.ACTIVE,
        version=1,
        max_submissions=1
    )
    db_session.add_all([owner, attacker, task])
    db_session.commit()

    owner_headers = {"Authorization": f"Bearer {create_access_token(owner.id)}"}
    attacker_headers = {"Authorization": f"Bearer {create_access_token(attacker.id)}"}

    # Owner creates submission (fills quota=1)
    sub_res = client.post(
        "/api/v1/submissions",
        json={"task_id": task.id, "consent_agreed": True, "policy_version": "1.0"},
        headers=owner_headers
    )
    assert sub_res.status_code == 201
    sub_id = sub_res.json()["data"]["id"]

    # Quota reached -> next submission must fail with 409 Conflict
    quota_res = client.post(
        "/api/v1/submissions",
        json={"task_id": task.id, "consent_agreed": True, "policy_version": "1.0"},
        headers=attacker_headers
    )
    assert quota_res.status_code == 409

    # IDOR check: attacker cannot read owner's annotations via /reviews/submissions/{id}/annotations
    idor_res = client.get(f"/api/v1/reviews/submissions/{sub_id}/annotations", headers=attacker_headers)
    assert idor_res.status_code == 403


def test_dataset_export_persistence_and_audit_logs(client: TestClient, db_session):
    admin = User(
        id="admin_audit_1",
        email="admin_audit@example.com",
        hashed_password="x",
        role=UserRole.ADMIN,
        is_active=True
    )
    contrib = User(
        id="contrib_audit_1",
        email="contrib_audit@example.com",
        hashed_password="x",
        role=UserRole.CONTRIBUTOR,
        is_active=True
    )
    dataset = Dataset(
        id="ds_persist_1",
        name="Persisted Robotics Dataset",
        slug="persisted-robotics-v1",
        description="Industry export persistence verification",
        license="CC-BY-4.0"
    )
    db_session.add_all([admin, contrib, dataset])
    db_session.flush()

    version = DatasetVersion(
        id="dsv_persist_1",
        dataset_id=dataset.id,
        version_tag="v1.0.0",
        status=DatasetVersionStatus.PUBLISHED,
        total_episodes=0
    )
    db_session.add(version)
    db_session.commit()

    admin_headers = {"Authorization": f"Bearer {create_access_token(admin.id)}"}
    contrib_headers = {"Authorization": f"Bearer {create_access_token(contrib.id)}"}

    # Create export -> persisted in DB
    exp_resp = client.post(
        f"/api/v1/datasets/{dataset.id}/exports",
        json={"format": "LEROBOT"},
        headers=admin_headers
    )
    assert exp_resp.status_code == 200
    exp_data = exp_resp.json()["data"]
    export_id = exp_data["export_id"]
    assert exp_data["checksum_sha256"] and len(exp_data["checksum_sha256"]) == 64
    assert exp_data["file_size_bytes"] > 0

    # Fetch persisted export status
    get_exp = client.get(f"/api/v1/datasets/exports/{export_id}", headers=admin_headers)
    assert get_exp.status_code == 200
    assert get_exp.json()["data"]["export_id"] == export_id
    assert get_exp.json()["data"]["checksum_sha256"] == exp_data["checksum_sha256"]

    # Non-existent export returns 404 (no fake mock)
    missing_exp = client.get("/api/v1/datasets/exports/does-not-exist", headers=admin_headers)
    assert missing_exp.status_code == 404

    # Audit log endpoint accessible to Admin, forbidden to Contributor
    audit_forbidden = client.get("/api/v1/audit-logs", headers=contrib_headers)
    assert audit_forbidden.status_code == 403

    audit_ok = client.get("/api/v1/audit-logs?action=DATASET_EXPORT_CREATED", headers=admin_headers)
    assert audit_ok.status_code == 200
    assert len(audit_ok.json()["data"]) >= 1


def test_real_cv_validation_rejects_dark_and_low_res_videos():
    import cv2
    import numpy as np

    with tempfile.TemporaryDirectory() as tmp:
        # 1. Pitch-black static video (640x480, 30fps, 6s) -> NEEDS_REVIEW
        dark_path = os.path.join(tmp, "dark.mp4")
        out = cv2.VideoWriter(dark_path, cv2.VideoWriter_fourcc(*"mp4v"), 30, (640, 480))
        black = np.zeros((480, 640, 3), dtype=np.uint8)
        for _ in range(180):
            out.write(black)
        out.release()

        thumb_path = os.path.join(tmp, "thumb.jpg")
        val_dark = validate_video_file(dark_path, min_duration=5, max_duration=60, thumbnail_output_path=thumb_path)
        assert val_dark["valid"] is True
        assert val_dark["mean_brightness"] == 0.0
        assert os.path.exists(thumb_path)
        qc_dark = run_automated_quality_checks(val_dark, [{"label": "a", "start_time_ms": 0, "end_time_ms": 1000, "confidence": 0.9}])
        assert qc_dark["decision"] == "NEEDS_REVIEW"

        # 2. Low-res video (320x240) -> FAIL
        lowres_path = os.path.join(tmp, "lowres.mp4")
        out2 = cv2.VideoWriter(lowres_path, cv2.VideoWriter_fourcc(*"mp4v"), 30, (320, 240))
        bright = np.full((240, 320, 3), 128, dtype=np.uint8)
        for _ in range(180):
            out2.write(bright)
        out2.release()

        res = VideoProcessingPipeline.process_submission("sub_low", lowres_path, "pick_and_place")
        assert res["status"] == "FAILED"


def test_web_workbench_html_and_static_assets(client: TestClient):
    html_root = client.get("/", headers={"Accept": "text/html"})
    assert html_root.status_code == 200
    assert "ROBOLENS" in html_root.text
    assert "/static/app.css" in html_root.text
    assert "/static/app.js" in html_root.text

    workbench = client.get("/workbench")
    assert workbench.status_code == 200
    assert "screen-splash" in workbench.text
    assert "screen-onboarding" in workbench.text
    assert "screen-lets-in" in workbench.text
    assert "screen-interests" in workbench.text
    assert "screen-create-pin" in workbench.text
    assert "screen-forgot-otp" in workbench.text
    assert "sheet-comments" in workbench.text
    assert "screen-report" in workbench.text

    css_resp = client.get("/static/app.css")
    assert css_resp.status_code == 200
    assert "--bg-app: #181a20" in css_resp.text
    assert "--coral: #ff4d67" in css_resp.text
    assert ".app-viewport" in css_resp.text

    js_resp = client.get("/static/app.js")
    assert js_resp.status_code == 200
    assert "tryRefreshSession" in js_resp.text
    assert "executeUpload" in js_resp.text
    assert "initBirthdayWheel" in js_resp.text
    assert "buildKeypads" in js_resp.text


def test_forgot_password_otp_and_reset_flow(client: TestClient):
    reg = client.post("/api/v1/auth/register", json={
        "email": "recover_mobile@example.com",
        "password": "OldPassword123",
        "full_name": "Mobile User"
    })
    assert reg.status_code == 201

    fp = client.post("/api/v1/auth/forgot-password", json={
        "email": "recover_mobile@example.com",
        "channel": "email"
    })
    assert fp.status_code == 200
    otp = fp.json()["data"]["dev_otp"]
    assert len(otp) == 4

    # Wrong OTP rejected
    bad_otp = client.post("/api/v1/auth/verify-otp", json={
        "email": "recover_mobile@example.com",
        "otp": "9999" if otp != "9999" else "0000"
    })
    assert bad_otp.status_code == 400

    # Correct OTP issues reset token
    ok_otp = client.post("/api/v1/auth/verify-otp", json={
        "email": "recover_mobile@example.com",
        "otp": otp
    })
    assert ok_otp.status_code == 200
    reset_token = ok_otp.json()["data"]["reset_token"]

    # Reset password
    reset_resp = client.post("/api/v1/auth/reset-password", json={
        "email": "recover_mobile@example.com",
        "reset_token": reset_token,
        "new_password": "NewPassword456"
    })
    assert reset_resp.status_code == 200

    # Login with new password succeeds, old password fails
    assert client.post("/api/v1/auth/login", data={
        "username": "recover_mobile@example.com",
        "password": "OldPassword123"
    }).status_code == 401
    assert client.post("/api/v1/auth/login", data={
        "username": "recover_mobile@example.com",
        "password": "NewPassword456"
    }).status_code == 200


def test_schema_validation_bounds_reject_invalid_payloads():
    from pydantic import ValidationError
    from app.schemas.task import TaskCreate
    from app.schemas.review import AnnotationCreate
    from app.schemas.upload import UploadSessionCreate

    with pytest.raises(ValidationError):
        TaskCreate(
            title="Bad Range",
            description="desc",
            instructions_md="inst",
            category="tabletop",
            expected_duration_min=30,
            expected_duration_max=10,
            reward_amount=100,
        )

    with pytest.raises(ValidationError):
        TaskCreate(
            title="Negative Reward",
            description="desc",
            instructions_md="inst",
            category="tabletop",
            expected_duration_min=5,
            expected_duration_max=20,
            reward_amount=-1,
        )

    with pytest.raises(ValidationError):
        AnnotationCreate(label="grasp", start_time_ms=500, end_time_ms=500)

    with pytest.raises(ValidationError):
        AnnotationCreate(label="grasp", start_time_ms=-10, end_time_ms=200)

    with pytest.raises(ValidationError):
        UploadSessionCreate(
            file_name="clip.mp4",
            file_size_bytes=1024,
            mime_type="video/mp4",
            checksum_sha256="z" * 64,
        )


def test_cli_review_commands_use_nullable_reviewer_id(db_session, monkeypatch):
    from types import SimpleNamespace
    from app.models.review import QualityReview
    from scripts import cli as ops_cli

    user = User(id="cli_test_u1", email="cliu1@example.com", hashed_password="h", full_name="CLI User", role=UserRole.CONTRIBUTOR)
    task = Task(
        id="cli_test_t1",
        title="CLI Task",
        description="desc",
        instructions_md="inst",
        category="tabletop",
        expected_duration_min=5,
        expected_duration_max=30,
        reward_amount=10.0,
        status=TaskStatus.ACTIVE,
        version=1,
    )
    sub1 = Submission(id="cli_sub_1", user_id=user.id, task_id=task.id, episode_id="ep_cli_1", status=SubmissionStatus.IN_REVIEW)
    sub2 = Submission(id="cli_sub_2", user_id=user.id, task_id=task.id, episode_id="ep_cli_2", status=SubmissionStatus.IN_REVIEW)
    db_session.add_all([user, task, sub1, sub2])
    db_session.commit()

    class _NoCloseSessionProxy:
        def __init__(self, wrapped):
            self._wrapped = wrapped

        def __getattr__(self, item):
            return getattr(self._wrapped, item)

        def close(self):
            pass

    monkeypatch.setattr(ops_cli, "SessionLocal", lambda: _NoCloseSessionProxy(db_session))

    ops_cli.cmd_review_approve(SimpleNamespace(submission_id=sub1.id, notes="Looks good"))
    ops_cli.cmd_review_reject(SimpleNamespace(submission_id=sub2.id, reason="Blurred frames", notes=None))

    r1 = db_session.query(QualityReview).filter(QualityReview.submission_id == sub1.id).one()
    r2 = db_session.query(QualityReview).filter(QualityReview.submission_id == sub2.id).one()
    assert r1.reviewer_id is None
    assert r2.reviewer_id is None
    assert sub1.status == SubmissionStatus.APPROVED
    assert sub2.status == SubmissionStatus.REJECTED


def test_tiktok_reels_upload_streaming_social_and_motion_capture(client: TestClient, db_session):
    import shutil
    from workers.activities.motion_capture import create_sample_robotics_reel_mp4
    from app.api.v1.endpoints.reels import MEDIA_ROOT

    # 1. Public For You feed auto-seeds real playable Reels with extracted motion
    feed_resp = client.get("/api/v1/reels/feed?tab=for_you")
    assert feed_resp.status_code == 200
    reels = feed_resp.json()["data"]
    assert len(reels) >= 3
    first_reel = reels[0]
    assert first_reel["motion_status"] == "EXTRACTED"
    assert first_reel["motion_frames_count"] > 0
    assert first_reel["robot_readiness_score"] > 0

    # 2. HTTP 206 Byte-Range streaming works cleanly
    stream_resp = client.get(first_reel["video_url"], headers={"Range": "bytes=0-255"})
    assert stream_resp.status_code == 206
    assert stream_resp.headers.get("Accept-Ranges") == "bytes"
    assert len(stream_resp.content) > 0

    # 3. Register Creator A & Viewer B
    creator = User(id="reel_creator_a", email="creator_a@example.com", hashed_password="h", full_name="Creator A", role=UserRole.CONTRIBUTOR)
    viewer = User(id="reel_viewer_b", email="viewer_b@example.com", hashed_password="h", full_name="Viewer B", role=UserRole.CONTRIBUTOR)
    db_session.add_all([creator, viewer])
    db_session.commit()
    a_hdr = {"Authorization": f"Bearer {create_access_token(creator.id)}"}
    b_hdr = {"Authorization": f"Bearer {create_access_token(viewer.id)}"}

    uploaded_id = None
    try:
        with tempfile.TemporaryDirectory() as tmp:
            clip_path = os.path.join(tmp, "upload_clip.webm")
            create_sample_robotics_reel_mp4(clip_path, variant=1)
            with open(clip_path, "rb") as f:
                up = client.post(
                    "/api/v1/reels/upload",
                    headers=a_hdr,
                    files={"file": ("upload_clip.webm", f, "video/webm")},
                    data={
                        "caption": "Robot cup motion demo",
                        "hashtags": "#robotics #cup",
                        "motion_category": "tabletop_manipulation",
                        "capture_motion_for_robots": "true",
                    },
                )
        assert up.status_code == 201
        created = up.json()["data"]
        uploaded_id = created["id"]
        assert created["motion_status"] == "EXTRACTED"
        assert created["motion_frames_count"] > 0

        # Motion telemetry & LeRobot export
        mot = client.get(f"/api/v1/reels/{uploaded_id}/motion")
        assert mot.status_code == 200
        assert len(mot.json()["data"]["sample_trajectory"]) > 0
        dl = client.get(f"/api/v1/reels/{uploaded_id}/motion/download")
        assert dl.status_code == 200
        exp = client.get("/api/v1/reels/motion/export")
        assert exp.status_code == 200
        assert exp.json()["total_episodes"] >= 1

        # Viewer B Likes, Saves, Comments, Shares, and Follows Creator A
        like = client.post(f"/api/v1/reels/{uploaded_id}/like", headers=b_hdr)
        assert like.status_code == 200 and like.json()["data"]["is_liked"] is True

        save = client.post(f"/api/v1/reels/{uploaded_id}/save", headers=b_hdr)
        assert save.status_code == 200 and save.json()["data"]["is_saved"] is True

        cmt = client.post(f"/api/v1/reels/{uploaded_id}/comments", json={"body": "Clean grasp arc!"}, headers=b_hdr)
        assert cmt.status_code == 201
        cmts = client.get(f"/api/v1/reels/{uploaded_id}/comments")
        assert len(cmts.json()["data"]) == 1

        shr = client.post(f"/api/v1/reels/{uploaded_id}/share", json={"channel": "whatsapp"}, headers=b_hdr)
        assert shr.status_code == 200 and shr.json()["data"]["shares_count"] == 1

        flw = client.post(f"/api/v1/reels/users/{creator.id}/follow", headers=b_hdr)
        assert flw.status_code == 200 and flw.json()["data"]["is_following"] is True

        # Following feed shows Creator A's reel for Viewer B
        foll_feed = client.get("/api/v1/reels/feed?tab=following", headers=b_hdr)
        assert foll_feed.status_code == 200
        assert any(r["id"] == uploaded_id for r in foll_feed.json()["data"])

        # Notifications delivered to Creator A
        notes = client.get("/api/v1/reels/notifications/list", headers=a_hdr)
        assert notes.status_code == 200
        assert len(notes.json()["data"]) >= 3
    finally:
        if uploaded_id:
            shutil.rmtree(os.path.join(MEDIA_ROOT, uploaded_id), ignore_errors=True)




