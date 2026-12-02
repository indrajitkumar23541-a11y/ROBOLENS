import json
import logging
import math
import os
from typing import Any, Dict, List, Optional

from workers.activities.ai_annotation import generate_candidate_annotations

logger = logging.getLogger(__name__)


def _try_extract_mediapipe(frame_rgb) -> Optional[Dict[str, Any]]:
    """Use MediaPipe Pose/Hands if installed (100% free local CPU inference)."""
    try:
        import mediapipe as mp  # type: ignore
    except ImportError:
        return None

    try:
        pose_pts: List[List[float]] = []
        hand_pts: List[List[float]] = []
        with mp.solutions.pose.Pose(static_image_mode=True, min_detection_confidence=0.4) as pose:
            res = pose.process(frame_rgb)
            if res.pose_landmarks:
                pose_pts = [
                    [round(lm.x, 4), round(lm.y, 4), round(lm.z, 4), round(lm.visibility, 3)]
                    for lm in res.pose_landmarks.landmark[:17]
                ]
        with mp.solutions.hands.Hands(static_image_mode=True, max_num_hands=2, min_detection_confidence=0.4) as hands:
            hres = hands.process(frame_rgb)
            if hres.multi_hand_landmarks:
                for hand in hres.multi_hand_landmarks:
                    hand_pts.append([[round(lm.x, 4), round(lm.y, 4), round(lm.z, 4)] for lm in hand.landmark])
        if pose_pts or hand_pts:
            return {"pose_landmarks": pose_pts, "hands": hand_pts}
    except Exception:
        return None
    return None


def extract_reel_motion_capture(
    video_file_path: str,
    motion_category: str = "human_manipulation",
    thumbnail_output_path: Optional[str] = None,
    trajectory_output_path: Optional[str] = None,
) -> Dict[str, Any]:
    """
    Free, zero-API-cost Robot Motion Capture Pipeline:
    1. Decodes video frames with OpenCV (works on MP4, WebM, MOV).
    2. Extracts frame-by-frame motion centroids, kinematic velocity vectors (vx, vy),
       sharpness telemetry, and optional MediaPipe 3D pose + hand keypoints.
    3. Generates semantic robotics action phases & computes robot_readiness_score.
    4. Saves JPEG thumbnail + structured trajectory JSON for robot policy training.
    """
    import cv2
    import numpy as np

    if not os.path.exists(video_file_path) or os.path.getsize(video_file_path) == 0:
        return {"success": False, "error": f"Video file missing or empty: {video_file_path}"}

    cap = cv2.VideoCapture(video_file_path)
    if not cap.isOpened():
        return {"success": False, "error": "Unable to decode video stream"}

    try:
        fps = float(cap.get(cv2.CAP_PROP_FPS) or 30.0)
        if fps <= 0 or math.isnan(fps):
            fps = 30.0
        frame_count = int(cap.get(cv2.CAP_PROP_FRAME_COUNT) or 0)
        width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH) or 0)
        height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT) or 0)

        # WebM streams from MediaRecorder sometimes report frame_count <= 0; fallback to sequential scan
        sampled_frames = []
        if frame_count > 0:
            sample_target = min(90, frame_count)
            step = max(1, frame_count // sample_target)
            for idx in range(0, frame_count, step):
                cap.set(cv2.CAP_PROP_POS_FRAMES, idx)
                ok, frame = cap.read()
                if ok and frame is not None:
                    t_ms = int((idx / fps) * 1000)
                    sampled_frames.append((idx, t_ms, frame))
        else:
            idx = 0
            while len(sampled_frames) < 90:
                ok, frame = cap.read()
                if not ok or frame is None:
                    break
                if idx % 2 == 0:
                    t_ms = int(cap.get(cv2.CAP_PROP_POS_MSEC) or (idx / fps) * 1000)
                    sampled_frames.append((idx, t_ms, frame))
                idx += 1
            frame_count = max(frame_count, idx)

        if not sampled_frames:
            return {"success": False, "error": "No readable video frames"}

        if width <= 0 or height <= 0:
            height, width = sampled_frames[0][2].shape[:2]

        last_t = sampled_frames[-1][1]
        duration_ms = max(last_t, int((frame_count / fps) * 1000), 1000)

        # Save clean cover thumbnail from mid-frame
        if thumbnail_output_path:
            mid_frame = sampled_frames[len(sampled_frames) // 2][2]
            os.makedirs(os.path.dirname(os.path.abspath(thumbnail_output_path)), exist_ok=True)
            cv2.imwrite(thumbnail_output_path, mid_frame, [int(cv2.IMWRITE_JPEG_QUALITY), 88])

        trajectory: List[Dict[str, Any]] = []
        prev_gray = None
        prev_cx, prev_cy, prev_t = 0.5, 0.5, 0
        sharpness_scores: List[float] = []
        energies: List[float] = []
        mp_detected_frames = 0

        for pos, (fidx, t_ms, frame) in enumerate(sampled_frames):
            small = cv2.resize(frame, (160, 160))
            gray = cv2.cvtColor(small, cv2.COLOR_BGR2GRAY)
            sharpness_scores.append(float(cv2.Laplacian(gray, cv2.CV_64F).var()))

            cx, cy = prev_cx, prev_cy
            energy = 0.0
            vx, vy = 0.0, 0.0

            if prev_gray is not None:
                diff = np.abs(gray.astype(np.float32) - prev_gray.astype(np.float32))
                energy = float(np.mean(diff))
                energies.append(energy)
                active_mask = diff > 14.0
                if np.any(active_mask):
                    ys, xs = np.where(active_mask)
                    cx = float(np.mean(xs)) / 160.0
                    cy = float(np.mean(ys)) / 160.0
                dt = max(0.016, (t_ms - prev_t) / 1000.0)
                vx = (cx - prev_cx) / dt
                vy = (cy - prev_cy) / dt

            point: Dict[str, Any] = {
                "frame_idx": fidx,
                "t_ms": t_ms,
                "cx": round(cx, 4),
                "cy": round(cy, 4),
                "vx": round(vx, 4),
                "vy": round(vy, 4),
                "speed": round(math.hypot(vx, vy), 4),
                "motion_energy": round(energy, 3),
            }

            # Sample MediaPipe on every 6th sampled frame if available
            if pos % 6 == 0:
                mp_res = _try_extract_mediapipe(cv2.cvtColor(small, cv2.COLOR_BGR2RGB))
                if mp_res:
                    mp_detected_frames += 1
                    point["keypoints"] = mp_res

            trajectory.append(point)
            prev_gray = gray
            prev_cx, prev_cy, prev_t = cx, cy, t_ms

        phases = generate_candidate_annotations(
            task_category=motion_category,
            duration_seconds=duration_ms / 1000.0,
            video_file_path=video_file_path,
        )

        mean_energy = round(sum(energies) / len(energies), 3) if energies else 0.0
        peak_speed = round(max((p["speed"] for p in trajectory), default=0.0), 3)
        mean_sharpness = round(sum(sharpness_scores) / len(sharpness_scores), 2) if sharpness_scores else 0.0
        active_ratio = round(sum(1 for e in energies if e > 0.8) / max(1, len(energies)), 3)

        # Compute calibrated robot readiness score [45..98]
        score = 52.0
        score += min(18.0, active_ratio * 22.0)
        score += min(14.0, (fps / 30.0) * 14.0)
        score += min(10.0, (mean_sharpness / 80.0) * 10.0)
        if min(width, height) >= 480:
            score += 4.0
        robot_readiness_score = round(min(98.5, max(35.0, score)), 1)

        summary = {
            "engine": "robolens-opencv-mediapipe-v2",
            "motion_category": motion_category,
            "width": width,
            "height": height,
            "fps": round(fps, 2),
            "duration_ms": duration_ms,
            "frames_sampled": len(trajectory),
            "mediapipe_frames": mp_detected_frames,
            "mean_motion_energy": mean_energy,
            "peak_centroid_speed": peak_speed,
            "active_motion_ratio": active_ratio,
            "mean_sharpness": mean_sharpness,
            "robot_readiness_score": robot_readiness_score,
            "action_phases": [
                {
                    "label": p["label"],
                    "start_time_ms": p["start_time_ms"],
                    "end_time_ms": p["end_time_ms"],
                    "confidence": p["confidence"],
                }
                for p in phases
            ],
        }

        if trajectory_output_path:
            os.makedirs(os.path.dirname(os.path.abspath(trajectory_output_path)), exist_ok=True)
            with open(trajectory_output_path, "w", encoding="utf-8") as f:
                json.dump({"summary": summary, "trajectory": trajectory}, f, indent=2)

        return {
            "success": True,
            "duration_ms": duration_ms,
            "fps": round(fps, 2),
            "width": width,
            "height": height,
            "frames_count": len(trajectory),
            "robot_readiness_score": robot_readiness_score,
            "summary": summary,
            "trajectory": trajectory,
        }
    except Exception as e:
        logger.exception(f"Motion capture failed for {video_file_path}: {e}")
        return {"success": False, "error": str(e)}
    finally:
        cap.release()


def create_sample_robotics_reel_mp4(output_path: str, variant: int = 0) -> str:
    """
    Generate a clean, valid vertical 540x960 robotics demonstration video clip
    (WebM VP8 for universal browser & mobile playback, or MP4 fallback)
    using OpenCV so fresh installations have real playable Reels with real motion data.
    """
    import cv2
    import numpy as np

    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)
    w, h, fps, total_frames = 540, 960, 24, 96  # 4.0 seconds smooth loop
    codec = "VP80" if output_path.lower().endswith(".webm") else "mp4v"
    fourcc = cv2.VideoWriter_fourcc(*codec)
    writer = cv2.VideoWriter(output_path, fourcc, fps, (w, h))

    palettes = [
        ((24, 26, 32), (103, 77, 255), (129, 185, 16)),    # Coral Red Pick & Place
        ((20, 24, 34), (122, 99, 255), (245, 158, 11)),    # Drawer Pull
        ((18, 20, 28), (68, 68, 239), (56, 189, 248)),     # Peg Insertion
    ]
    bg, primary_bgr, target_bgr = palettes[variant % len(palettes)]

    try:
        for i in range(total_frames):
            t = i / float(total_frames - 1)
            frame = np.full((h, w, 3), bg, dtype=np.uint8)

            # Tabletop surface & subtle grid
            cv2.rectangle(frame, (36, 360), (w - 36, 740), (35, 38, 46), -1)
            for gx in range(60, w - 40, 60):
                cv2.line(frame, (gx, 360), (gx, 740), (46, 50, 60), 1)

            # Target tray zone
            tx, ty = 370, 560
            cv2.rectangle(frame, (tx - 58, ty - 42), (tx + 58, ty + 42), target_bgr, 3)

            # Animated robotic/hand manipulation trajectory
            arc = math.sin(t * math.pi)
            if variant % 3 == 0:
                ox = int(150 + t * 220)
                oy = int(560 - arc * 150)
            elif variant % 3 == 1:
                ox = int(170 + math.sin(t * 2 * math.pi) * 140)
                oy = int(540 + math.cos(t * math.pi) * 40)
            else:
                ox = int(270 + math.sin(t * math.pi) * 70)
                oy = int(420 + t * 170)

            # Simulated robotic gripper arm + object
            cv2.line(frame, (w // 2, 160), (ox, oy - 36), (180, 186, 198), 8)
            cv2.circle(frame, (ox, oy - 36), 14, (235, 238, 245), -1)
            cv2.rectangle(frame, (ox - 34, oy - 28), (ox + 34, oy + 32), primary_bgr, -1)
            cv2.rectangle(frame, (ox - 46, oy - 40), (ox + 46, oy + 44), primary_bgr, 2)

            # Motion telemetry badge rendered on top-left
            cv2.putText(frame, f"ROBOLENS MOTION #{variant + 1}", (40, 88), cv2.FONT_HERSHEY_SIMPLEX, 0.75, (240, 244, 248), 2)
            cv2.putText(frame, f"FRAME {i + 1:02d}/{total_frames}  XY=({ox},{oy})", (40, 122), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (160, 170, 185), 1)
            writer.write(frame)
    finally:
        writer.release()

    return output_path
