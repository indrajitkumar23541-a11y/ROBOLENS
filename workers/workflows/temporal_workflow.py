from datetime import timedelta
import logging

logger = logging.getLogger("robolens.temporal")

try:
    from temporalio import activity, workflow
    from temporalio.common import RetryPolicy
    TEMPORAL_AVAILABLE = True
except ImportError:
    TEMPORAL_AVAILABLE = False


if TEMPORAL_AVAILABLE:
    @activity.defn
    async def process_submission_activity(submission_id: str, s3_bucket: str, s3_key: str) -> bool:
        """Temporal activity executing the full CV validation, annotation, and quality pipeline."""
        from workers.worker import process_single_submission
        activity.logger.info(f"Executing Temporal activity for submission {submission_id} ({s3_bucket}/{s3_key})")
        return process_single_submission(submission_id=submission_id)

    @workflow.defn
    class VideoProcessingWorkflow:
        """Durable Temporal workflow orchestrating video ingestion processing with automatic retries."""

        @workflow.run
        async def run(self, submission_id: str, s3_bucket: str, s3_key: str) -> bool:
            retry_policy = RetryPolicy(
                initial_interval=timedelta(seconds=2),
                backoff_coefficient=2.0,
                maximum_interval=timedelta(minutes=2),
                maximum_attempts=4,
            )
            return await workflow.execute_activity(
                process_submission_activity,
                args=[submission_id, s3_bucket, s3_key],
                start_to_close_timeout=timedelta(minutes=10),
                retry_policy=retry_policy,
            )
