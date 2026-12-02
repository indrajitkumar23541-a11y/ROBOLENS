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
    assert "ROBOLENS Studio" in html_root.text
    assert "/static/app.css" in html_root.text
    assert "/static/app.js" in html_root.text

    workbench = client.get("/workbench")
    assert workbench.status_code == 200
    assert "Capture &amp; Upload Studio" in workbench.text
    assert "mobileMenuBtn" in workbench.text
    assert "modal-onboarding" in workbench.text
    assert "modal-sheet-annotations" in workbench.text

    css_resp = client.get("/static/app.css")
    assert css_resp.status_code == 200
    assert "--bg-canvas" in css_resp.text
    assert "#ff4d67" in css_resp.text
    assert "@container workspace" in css_resp.text

    js_resp = client.get("/static/app.js")
    assert js_resp.status_code == 200
    assert "tryRefreshSession" in js_resp.text
    assert "executeIngestionPipeline" in js_resp.text
    assert "openDrawer" in js_resp.text
    assert "openOnboardingModal" in js_resp.text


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


