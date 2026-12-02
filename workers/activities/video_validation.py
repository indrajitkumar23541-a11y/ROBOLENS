import hashlib
import logging
import os
from typing import Dict, Any, Optional

logger = logging.getLogger(__name__)


def _compute_sha256(file_path: str) -> str:
    h = hashlib.sha256()
    with open(file_path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def validate_video_file(
    file_path: str,
    min_duration: int = 5,
    max_duration: int = 300,
    thumbnail_output_path: Optional[str] = None
) -> Dict[str, Any]:
    """
    Validate video integrity, inspect dimensions/FPS/duration, compute SHA-256,
    measure frame brightness/sharpness/freeze ratio, and optionally extract a JPEG thumbnail.
    """
    if not os.path.exists(file_path):
        return {"valid": False, "error": f"File does not exist at {file_path}"}

    file_size_bytes = os.path.getsize(file_path)
    if file_size_bytes == 0:
        return {"valid": False, "error": "Video file is empty (0 bytes)"}

    sha256 = _compute_sha256(file_path)

    try:
        import cv2
        import numpy as np

        cap = cv2.VideoCapture(file_path)
        if not cap.isOpened():
            return {
                "valid": False,
                "error": "Failed to decode video file. File may be corrupted or in an unsupported codec."
            }

        fps = float(cap.get(cv2.CAP_PROP_FPS) or 30.0)
        frame_count = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
        width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
        height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
        duration_seconds = frame_count / fps if fps > 0 else 0.0

        if frame_count <= 0 or width <= 0 or height <= 0:
            cap.release()
            return {
                "valid": False,
                "error": "Video stream contains zero frames or invalid dimensions."
            }

        if duration_seconds < min_duration:
            cap.release()
            return {
                "valid": False,
                "error": f"Recording duration ({duration_seconds:.1f}s) is below required minimum of {min_duration}s."
            }
        if duration_seconds > max_duration:
            cap.release()
            return {
                "valid": False,
                "error": f"Recording duration ({duration_seconds:.1f}s) exceeds maximum allowed duration of {max_duration}s."
            }

        # Sample up to 16 evenly spaced frames for quality telemetry + thumbnail
        sample_count = min(16, frame_count)
        sample_indices = sorted({int(i * (frame_count - 1) / max(1, sample_count - 1)) for i in range(sample_count)})
        brightness_vals = []
        blur_vals = []
        frozen_pairs = 0
        total_pairs = 0
        prev_gray = None
        mid_idx = sample_indices[len(sample_indices) // 2]
        thumbnail_saved = False

        for idx in sample_indices:
            cap.set(cv2.CAP_PROP_POS_FRAMES, idx)
            ok, frame = cap.read()
            if not ok or frame is None:
                continue

            if thumbnail_output_path and not thumbnail_saved and idx >= mid_idx:
                os.makedirs(os.path.dirname(os.path.abspath(thumbnail_output_path)), exist_ok=True)
                thumbnail_saved = bool(cv2.imwrite(thumbnail_output_path, frame))

            gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
            brightness_vals.append(float(np.mean(gray)))
            blur_vals.append(float(cv2.Laplacian(gray, cv2.CV_64F).var()))

            if prev_gray is not None:
                diff = float(np.mean(np.abs(gray.astype(np.float32) - prev_gray.astype(np.float32))))
                total_pairs += 1
                if diff < 0.25:
                    frozen_pairs += 1
            prev_gray = gray

        cap.release()

        mean_brightness = round(sum(brightness_vals) / len(brightness_vals), 2) if brightness_vals else 128.0
        blur_score = round(sum(blur_vals) / len(blur_vals), 2) if blur_vals else 100.0
        frozen_ratio = round(frozen_pairs / total_pairs, 3) if total_pairs > 0 else 0.0

        return {
            "valid": True,
            "file_size_bytes": file_size_bytes,
            "checksum_sha256": sha256,
            "duration_seconds": round(duration_seconds, 2),
            "width": width,
            "height": height,
            "fps": round(fps, 2),
            "frame_count": frame_count,
            "mean_brightness": mean_brightness,
            "blur_score": blur_score,
            "frozen_frame_ratio": frozen_ratio,
            "thumbnail_path": thumbnail_output_path if thumbnail_saved else None,
        }

    except ImportError:
        logger.warning("OpenCV not installed; rejecting strict decode or using minimal metadata.")
        return {
            "valid": False,
            "error": "OpenCV (cv2) is required for production video validation."
        }
    except Exception as e:
        logger.error(f"Error during video validation: {e}")
        return {"valid": False, "error": f"Internal validation error: {str(e)}"}
