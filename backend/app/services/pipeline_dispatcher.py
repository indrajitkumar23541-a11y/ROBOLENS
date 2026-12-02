import asyncio
import logging
import os
import sys
from concurrent.futures import ThreadPoolExecutor
from app.core.config import settings
from app.core.metrics import metrics_registry

logger = logging.getLogger("robolens.dispatcher")

_executor = ThreadPoolExecutor(max_workers=2, thread_name_prefix="robolens-pipeline")


def _run_local_worker(submission_id: str) -> None:
    """Invoke local video processing worker in a background thread."""
    try:
        repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
        if repo_root not in sys.path:
            sys.path.insert(0, repo_root)
        from workers.worker import process_single_submission
        ok = process_single_submission(submission_id=submission_id)
        metrics_registry.inc_event("pipeline_local_completed" if ok else "pipeline_local_failed")
    except Exception as e:
        logger.error(f"Local background worker failed for {submission_id}: {e}", exc_info=True)
        metrics_registry.inc_event("pipeline_local_error")


async def _start_temporal_workflow(submission_id: str, s3_bucket: str, s3_key: str) -> None:
    from temporalio.client import Client
    client = await Client.connect(settings.TEMPORAL_HOST, namespace=settings.TEMPORAL_NAMESPACE)
    await client.start_workflow(
        "VideoProcessingWorkflow",
        args=[submission_id, s3_bucket, s3_key],
        id=f"video-processing-{submission_id}",
        task_queue=settings.TEMPORAL_TASK_QUEUE,
    )


def dispatch_submission_pipeline(submission_id: str, s3_bucket: str, s3_key: str) -> str:
    """
    Dispatch asynchronous processing for an uploaded submission.
    Uses Temporal durable workflows when TEMPORAL_ENABLED=True,
    falling back to an in-process background executor in standalone mode.
    Returns dispatch mode string: 'temporal', 'local_executor', or 'deferred'.
    """
    # Avoid racing isolated pytest SQLite transactions when running test suite
    if os.environ.get("PYTEST_CURRENT_TEST"):
        return "deferred"

    if settings.TEMPORAL_ENABLED:
        try:
            asyncio.run(_start_temporal_workflow(submission_id, s3_bucket, s3_key))
            metrics_registry.inc_event("pipeline_temporal_dispatched")
            logger.info(f"Dispatched Temporal workflow for submission {submission_id}")
            return "temporal"
        except Exception as e:
            logger.warning(
                f"Temporal dispatch failed ({e}); falling back to local background executor "
                f"for submission {submission_id}."
            )

    if settings.AUTO_PROCESS_ON_UPLOAD:
        _executor.submit(_run_local_worker, submission_id)
        metrics_registry.inc_event("pipeline_local_dispatched")
        logger.info(f"Dispatched local background pipeline for submission {submission_id}")
        return "local_executor"

    return "deferred"
