import argparse
import asyncio
import logging
import os
import sys
import time
from typing import Optional

# Add root and backend directories to python path
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "backend"))

from app.core.config import settings
from app.core.database import SessionLocal
from app.models.submission import Submission, SubmissionStatus, MediaAsset, AssetType, AssetStatus
from app.models.task import Task
from app.models.annotation import Annotation, AnnotationSource
from app.models.review import QualityReview, ReviewDecision
from app.services.s3_service import s3_service
from app.services.audit_service import record_audit_event
from workers.workflows.video_processing_workflow import VideoProcessingPipeline

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] [AI-WORKER]: %(message)s"
)
logger = logging.getLogger("robolens_worker")


def create_synthetic_demo_video(output_path: str, duration_sec: int = 15, fps: int = 30) -> str:
    """
    Generate synthetic demonstration video for development/testing
    when S3 video is unavailable in offline development mode.
    """
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    try:
        import cv2
        import numpy as np

        width, height = 1280, 720
        fourcc = cv2.VideoWriter_fourcc(*'mp4v')
        out = cv2.VideoWriter(output_path, fourcc, fps, (width, height))

        total_frames = duration_sec * fps
        for i in range(total_frames):
            frame = np.zeros((height, width, 3), dtype=np.uint8)
            cv2.rectangle(frame, (100, 300), (1180, 700), (45, 52, 58), -1)
            x_pos = int(200 + (800 * (i / total_frames)))
            cv2.circle(frame, (x_pos, 450), 40, (0, 229, 255), -1)
            cv2.putText(
                frame,
                f"ROBOLENS AI TRAINING CAPTURE - Frame {i}/{total_frames}",
                (50, 80),
                cv2.FONT_HERSHEY_SIMPLEX,
                1.0,
                (255, 255, 255),
                2
            )
            out.write(frame)

        out.release()
        return output_path
    except Exception as e:
        logger.warning(f"Could not synthesize video via cv2 ({e}), creating dummy file")
        with open(output_path, "wb") as f:
            f.write(b"ROBOLENS_SYNTHETIC_VIDEO_BYTES" * 1024)
        return output_path


def process_single_submission(
    submission_id: str,
    scratch_dir: str = "./scratch/worker_media",
    db_session=None
) -> bool:
    """Process an individual submission currently queued in PROCESSING status."""
    should_close_db = False
    if db_session is None:
        db = SessionLocal()
        should_close_db = True
    else:
        db = db_session

    try:
        submission = db.query(Submission).filter(
            Submission.id == submission_id,
            Submission.status == SubmissionStatus.PROCESSING
        ).first()

        if not submission:
            logger.info(f"Submission {submission_id} not found or not in PROCESSING status.")
            return False

        task = db.query(Task).filter(Task.id == submission.task_id).first()
        task_category = task.category if task else "general_manipulation"
        min_dur = task.expected_duration_min if task else 5
        max_dur = task.expected_duration_max if task else 180

        raw_asset = db.query(MediaAsset).filter(
            MediaAsset.submission_id == submission.id,
            MediaAsset.asset_type == AssetType.RAW_VIDEO
        ).first()

        logger.info(f"==> Processing Submission: {submission.id} (Task: {task_category})")

        os.makedirs(scratch_dir, exist_ok=True)
        local_video_path = os.path.join(scratch_dir, f"{submission.id}_video.mp4")
        local_thumb_path = os.path.join(scratch_dir, f"{submission.id}_thumb.jpg")

        downloaded_from_s3 = False
        if raw_asset and raw_asset.s3_key:
            try:
                logger.info(f"Attempting download from S3: {raw_asset.s3_bucket}/{raw_asset.s3_key}")
                s3_service.download_file(raw_asset.s3_bucket, raw_asset.s3_key, local_video_path)
                downloaded_from_s3 = True
            except Exception as e:
                if settings.S3_STRICT_VERIFY or settings.is_production:
                    submission.status = SubmissionStatus.FAILED
                    submission.rejection_reason = f"Failed to fetch raw video from S3: {e}"
                    db.commit()
                    return False
                logger.warning(f"Could not download from S3 ({e}); using synthetic video for development testing.")

        if not downloaded_from_s3 and not os.path.exists(local_video_path):
            create_synthetic_demo_video(local_video_path, duration_sec=16)

        pipeline_result = VideoProcessingPipeline.process_submission(
            submission_id=submission.id,
            video_file_path=local_video_path,
            task_category=task_category,
            min_duration=min_dur,
            max_duration=max_dur,
            thumbnail_output_path=local_thumb_path
        )

        validation = pipeline_result["validation"]
        annotations_data = pipeline_result["annotations"]
        quality = pipeline_result["quality"]

        if raw_asset and validation.get("valid"):
            raw_asset.width = validation.get("width")
            raw_asset.height = validation.get("height")
            raw_asset.fps = validation.get("fps")
            raw_asset.duration_seconds = validation.get("duration_seconds")
            if validation.get("checksum_sha256") and not raw_asset.checksum_sha256:
                raw_asset.checksum_sha256 = validation.get("checksum_sha256")
            raw_asset.status = AssetStatus.VERIFIED

        # Persist thumbnail asset if generated
        thumb_path = validation.get("thumbnail_path")
        if thumb_path and os.path.exists(thumb_path):
            thumb_key = f"processed/{submission.task_id}/{submission.episode_id}/thumbnail.jpg"
            try:
                s3_service.upload_file(thumb_path, settings.S3_BUCKET_PROCESSED, thumb_key, content_type="image/jpeg")
            except Exception:
                pass
            thumb_asset = MediaAsset(
                submission_id=submission.id,
                asset_type=AssetType.THUMBNAIL,
                s3_bucket=settings.S3_BUCKET_PROCESSED,
                s3_key=thumb_key,
                file_size_bytes=os.path.getsize(thumb_path),
                mime_type="image/jpeg",
                status=AssetStatus.VERIFIED
            )
            db.add(thumb_asset)

        for anno in annotations_data:
            annotation_record = Annotation(
                submission_id=submission.id,
                label=anno["label"],
                start_time_ms=anno["start_time_ms"],
                end_time_ms=anno["end_time_ms"],
                confidence=anno.get("confidence"),
                source=AnnotationSource.AI_GENERATED,
                model_name=anno.get("model_name", "robolens-cv-motion-segmenter-v2"),
                model_version=anno.get("model_version", "2.0.0"),
                revision=1
            )
            db.add(annotation_record)

        review_decision = (
            ReviewDecision.PASS if quality["decision"] == "PASS"
            else (ReviewDecision.NEEDS_REVIEW if quality["decision"] == "NEEDS_REVIEW" else ReviewDecision.FAIL)
        )
        quality_review = QualityReview(
            submission_id=submission.id,
            reviewer_id=None,
            decision=review_decision,
            rejection_reason=quality.get("reason") if review_decision == ReviewDecision.FAIL else None,
            feedback_notes=f"Automated Quality Gate: {quality.get('reason')}"
        )
        db.add(quality_review)

        final_status_str = pipeline_result["status"]
        if final_status_str == "APPROVED":
            submission.status = SubmissionStatus.APPROVED
        elif final_status_str == "IN_REVIEW":
            submission.status = SubmissionStatus.IN_REVIEW
        else:
            submission.status = SubmissionStatus.FAILED
            submission.rejection_reason = quality.get("reason")

        record_audit_event(
            db,
            action="SUBMISSION_PROCESSED",
            resource_type="submission",
            resource_id=submission.id,
            details={
                "final_status": submission.status.value,
                "quality_decision": quality.get("decision"),
                "annotations_count": len(annotations_data),
                "blur_score": validation.get("blur_score"),
                "mean_brightness": validation.get("mean_brightness"),
            },
        )

        db.commit()
        logger.info(
            f" [COMPLETED] Submission {submission.id} transitioned to {submission.status} "
            f"({len(annotations_data)} action annotations generated)"
        )
        return True

    except Exception as e:
        db.rollback()
        logger.error(f"Error processing submission {submission_id}: {e}", exc_info=True)
        return False
    finally:
        if should_close_db:
            db.close()


def run_worker_loop(poll_interval_sec: int = 5, run_once: bool = False):
    """Worker polling loop to continuously process incoming submissions."""
    logger.info("ROBOLENS AI Video Worker started. Polling for PROCESSING submissions...")

    while True:
        db = SessionLocal()
        try:
            pending_submissions = db.query(Submission).filter(
                Submission.status == SubmissionStatus.PROCESSING
            ).all()
        finally:
            db.close()

        if pending_submissions:
            logger.info(f"Found {len(pending_submissions)} submission(s) pending processing.")
            for sub in pending_submissions:
                process_single_submission(sub.id)
        else:
            if not run_once:
                time.sleep(poll_interval_sec)

        if run_once:
            logger.info("Single-pass execution completed.")
            break


async def run_temporal_worker():
    """Start durable Temporal worker listening on TEMPORAL_TASK_QUEUE."""
    from temporalio.client import Client
    from temporalio.worker import Worker
    from workers.workflows.temporal_workflow import VideoProcessingWorkflow, process_submission_activity

    logger.info(f"Connecting Temporal worker to {settings.TEMPORAL_HOST} (queue={settings.TEMPORAL_TASK_QUEUE})...")
    client = await Client.connect(settings.TEMPORAL_HOST, namespace=settings.TEMPORAL_NAMESPACE)
    worker = Worker(
        client,
        task_queue=settings.TEMPORAL_TASK_QUEUE,
        workflows=[VideoProcessingWorkflow],
        activities=[process_submission_activity],
    )
    logger.info("Temporal worker active and awaiting workflows.")
    await worker.run()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="ROBOLENS Video Processing & AI Worker")
    parser.add_argument("--once", action="store_true", help="Process currently queued jobs once and exit")
    parser.add_argument("--interval", type=int, default=5, help="Polling interval in seconds")
    parser.add_argument("--submission-id", type=str, default=None, help="Process a specific submission ID")
    parser.add_argument("--temporal", action="store_true", help="Run as durable Temporal worker")
    args = parser.parse_args()

    if args.temporal:
        asyncio.run(run_temporal_worker())
    elif args.submission_id:
        process_single_submission(args.submission_id)
    else:
        run_worker_loop(poll_interval_sec=args.interval, run_once=args.once)
