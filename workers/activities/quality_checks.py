from typing import List, Dict, Any


def run_automated_quality_checks(
    validation_result: Dict[str, Any],
    annotations: List[Dict[str, Any]],
    confidence_threshold: float = 0.85,
    min_width: int = 640,
    min_height: int = 480,
    min_fps: float = 15.0,
) -> Dict[str, Any]:
    """
    Automated multi-factor quality inspection:
    1. Checks technical video metrics (resolution, FPS, brightness, sharpness, frozen ratio).
    2. Checks temporal consistency of action intervals.
    3. Evaluates AI model confidence against threshold.
    Returns decision: PASS, NEEDS_REVIEW, or FAIL.
    """
    if not validation_result.get("valid", False):
        return {
            "decision": "FAIL",
            "reason": validation_result.get("error", "Video validation failed"),
            "requires_human_review": False
        }

    width = validation_result.get("width", 0)
    height = validation_result.get("height", 0)
    fps = validation_result.get("fps", 0.0)
    if width < min_width or height < min_height:
        return {
            "decision": "FAIL",
            "reason": f"Resolution {width}x{height} is below minimum {min_width}x{min_height}.",
            "requires_human_review": False
        }
    if fps < min_fps:
        return {
            "decision": "FAIL",
            "reason": f"Frame rate {fps:.1f} FPS is below minimum {min_fps:.1f} FPS.",
            "requires_human_review": False
        }

    mean_brightness = validation_result.get("mean_brightness")
    if mean_brightness is not None and (mean_brightness < 15.0 or mean_brightness > 245.0):
        return {
            "decision": "NEEDS_REVIEW",
            "reason": f"Abnormal frame brightness ({mean_brightness:.1f}/255); requires human visual inspection.",
            "requires_human_review": True
        }

    frozen_ratio = validation_result.get("frozen_frame_ratio", 0.0)
    if frozen_ratio > 0.85:
        return {
            "decision": "NEEDS_REVIEW",
            "reason": f"High static/frozen frame ratio ({frozen_ratio:.0%}); requires human review.",
            "requires_human_review": True
        }

    blur_score = validation_result.get("blur_score")
    if blur_score is not None and blur_score < 12.0:
        return {
            "decision": "NEEDS_REVIEW",
            "reason": f"Low image sharpness (Laplacian variance={blur_score:.1f}); requires human review.",
            "requires_human_review": True
        }

    if not annotations:
        return {
            "decision": "NEEDS_REVIEW",
            "reason": "No actions could be detected in video recording",
            "requires_human_review": True
        }

    for i, anno in enumerate(annotations):
        if anno["start_time_ms"] >= anno["end_time_ms"]:
            return {
                "decision": "FAIL",
                "reason": f"Invalid temporal bounds in annotation {i}: start >= end",
                "requires_human_review": False
            }

        conf = anno.get("confidence", 0.0)
        if conf < confidence_threshold:
            return {
                "decision": "NEEDS_REVIEW",
                "reason": f"Low AI confidence ({conf:.2f}) on action '{anno.get('label')}'",
                "requires_human_review": True
            }

    return {
        "decision": "PASS",
        "reason": "All automated technical, CV, and confidence checks passed successfully",
        "requires_human_review": False
    }
