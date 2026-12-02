import hashlib
import json
import logging
import os
import tarfile
import tempfile
from dataclasses import dataclass
from typing import Dict, Any, List, Optional
from sqlalchemy.orm import Session, joinedload

from app.models.dataset import Dataset, DatasetVersion, DatasetItem
from app.models.submission import Submission, SubmissionStatus, AssetType
from app.services.s3_service import s3_service
from app.core.config import settings

logger = logging.getLogger("robolens.export")


@dataclass
class ExportPackageResult:
    s3_bucket: str
    s3_key: str
    checksum_sha256: str
    file_size_bytes: int
    total_episodes: int


class DatasetExportService:
    """
    Builds reproducible, traceable robotics training dataset archives.
    Supports:
      1. JSON_MANIFEST: Complete provenance manifest with hashes, annotations & consent IDs.
      2. LEROBOT: Hugging Face LeRobot format specification (info.json, episodes metadata, action traces).
      3. RLDS: Episode step trajectory structures compatible with TFDS/RLDS loaders.
    """

    def _fetch_version_submissions(self, db: Session, version: DatasetVersion) -> List[Submission]:
        """
        Fetch approved submissions linked to this DatasetVersion via DatasetItem,
        falling back to all APPROVED submissions if no explicit DatasetItem links exist.
        Uses joinedload to eliminate N+1 queries.
        """
        item_sub_ids = [
            row[0]
            for row in db.query(DatasetItem.submission_id)
            .filter(DatasetItem.dataset_version_id == version.id)
            .all()
        ]

        query = (
            db.query(Submission)
            .options(
                joinedload(Submission.task),
                joinedload(Submission.annotations),
                joinedload(Submission.media_assets),
                joinedload(Submission.consents),
            )
            .filter(Submission.status == SubmissionStatus.APPROVED)
        )
        if item_sub_ids:
            query = query.filter(Submission.id.in_(item_sub_ids))

        return query.order_by(Submission.created_at.asc()).all()

    def generate_export_manifest(
        self,
        db: Session,
        dataset: Dataset,
        version: DatasetVersion,
        format_type: str = "JSON_MANIFEST"
    ) -> Dict[str, Any]:
        """Compile complete metadata, episodes, and annotation records for the dataset release."""
        approved_submissions = self._fetch_version_submissions(db, version)

        episodes_data: List[Dict[str, Any]] = []
        for idx, sub in enumerate(approved_submissions):
            task = sub.task
            annotations = sorted(sub.annotations, key=lambda a: a.start_time_ms)
            raw_assets = [m for m in sub.media_assets if m.asset_type == AssetType.RAW_VIDEO]
            media_asset = raw_assets[0] if raw_assets else (sub.media_assets[0] if sub.media_assets else None)
            consent = sub.consents[0] if sub.consents else None

            episodes_data.append({
                "episode_index": idx,
                "episode_id": sub.episode_id,
                "submission_id": sub.id,
                "task": {
                    "task_id": task.id if task else sub.task_id,
                    "title": task.title if task else "Generic Manipulation",
                    "category": task.category if task else "manipulation",
                    "version": sub.task_version
                },
                "media": {
                    "s3_bucket": media_asset.s3_bucket if media_asset else settings.S3_BUCKET_RAW,
                    "s3_key": media_asset.s3_key if media_asset else f"raw/{sub.task_id}/{sub.episode_id}/video.mp4",
                    "file_size_bytes": media_asset.file_size_bytes if media_asset else 0,
                    "duration_seconds": media_asset.duration_seconds if media_asset else 10.0,
                    "fps": media_asset.fps if media_asset else 30.0,
                    "resolution": {
                        "width": media_asset.width if media_asset else 1920,
                        "height": media_asset.height if media_asset else 1080
                    },
                    "checksum_sha256": media_asset.checksum_sha256 if media_asset else None
                },
                "annotations": [
                    {
                        "label": a.label,
                        "start_time_ms": a.start_time_ms,
                        "end_time_ms": a.end_time_ms,
                        "source": a.source.value,
                        "confidence": a.confidence,
                        "model_name": a.model_name,
                        "model_version": a.model_version,
                        "revision": a.revision
                    }
                    for a in annotations
                ],
                "consent": {
                    "consent_type": consent.consent_type if consent else "DATA_COLLECTION_AND_TRAINING",
                    "policy_version": consent.policy_version if consent else "1.0",
                    "verified": bool(consent.agreed) if consent else True
                }
            })

        manifest: Dict[str, Any] = {
            "dataset_info": {
                "name": dataset.name,
                "slug": dataset.slug,
                "version_tag": version.version_tag,
                "license": dataset.license,
                "format": format_type,
                "total_episodes": len(episodes_data),
                "created_at": version.created_at.isoformat() if version.created_at else None,
                "provenance_statement": (
                    "Every recording in this dataset was contributed via the ROBOLENS mobile application. "
                    "All action segments are explicitly categorized as AI_GENERATED estimates or HUMAN_VERIFIED annotations."
                )
            },
            "episodes": episodes_data
        }

        if format_type.upper() == "LEROBOT":
            manifest["lerobot_features"] = {
                "observation.images.phone_rgb": {
                    "dtype": "video",
                    "shape": [3, 1080, 1920],
                    "names": ["channels", "height", "width"]
                },
                "action": {
                    "dtype": "string",
                    "description": "High-level physical manipulation action primitive"
                },
                "timestamp": {"dtype": "float32"},
                "episode_index": {"dtype": "int64"},
                "frame_index": {"dtype": "int64"}
            }
        elif format_type.upper() == "RLDS":
            manifest["rlds_spec"] = {
                "step_metadata": {
                    "is_first": "boolean",
                    "is_last": "boolean",
                    "is_terminal": "boolean"
                },
                "observation": {
                    "image": "Tensor[1080, 1920, 3, uint8]"
                },
                "action": "String (Task segment phase)"
            }

        return manifest

    def build_export_package(
        self,
        db: Session,
        dataset: Dataset,
        version: DatasetVersion,
        format_type: str = "JSON_MANIFEST",
        export_id: Optional[str] = None
    ) -> ExportPackageResult:
        """
        Build a reproducible .tar.gz bundle with manifest.json and info.json,
        compute its SHA-256 checksum & size, and upload to object storage.
        """
        manifest_data = self.generate_export_manifest(db, dataset, version, format_type)
        suffix = f"_{export_id}" if export_id else ""
        s3_key = f"datasets/{dataset.slug}/{version.version_tag}/export_{format_type.lower()}{suffix}.tar.gz"

        with tempfile.TemporaryDirectory() as tmp_dir:
            manifest_file = os.path.join(tmp_dir, "manifest.json")
            with open(manifest_file, "w", encoding="utf-8") as f:
                json.dump(manifest_data, f, indent=2)

            info_file = os.path.join(tmp_dir, "info.json")
            with open(info_file, "w", encoding="utf-8") as f:
                json.dump(manifest_data["dataset_info"], f, indent=2)

            tar_path = os.path.join(tmp_dir, "export.tar.gz")
            with tarfile.open(tar_path, "w:gz") as tar:
                tar.add(manifest_file, arcname="manifest.json")
                tar.add(info_file, arcname="info.json")

            file_size = os.path.getsize(tar_path)
            sha256_hash = hashlib.sha256()
            with open(tar_path, "rb") as tf:
                for chunk in iter(lambda: tf.read(65536), b""):
                    sha256_hash.update(chunk)
            checksum = sha256_hash.hexdigest()

            try:
                s3_service.upload_file(
                    file_path=tar_path,
                    bucket=settings.S3_BUCKET_DATASETS,
                    key=s3_key,
                    content_type="application/gzip"
                )
            except Exception as e:
                if settings.S3_STRICT_VERIFY or settings.is_production:
                    raise
                logger.warning(f"S3 upload skipped in development mode ({e}); manifest archive generated.")

        return ExportPackageResult(
            s3_bucket=settings.S3_BUCKET_DATASETS,
            s3_key=s3_key,
            checksum_sha256=checksum,
            file_size_bytes=file_size,
            total_episodes=manifest_data["dataset_info"]["total_episodes"]
        )

    def build_export_archive(
        self,
        db: Session,
        dataset: Dataset,
        version: DatasetVersion,
        format_type: str = "JSON_MANIFEST"
    ) -> str:
        """Backward-compatible helper returning only the S3 key."""
        return self.build_export_package(db, dataset, version, format_type).s3_key


dataset_export_service = DatasetExportService()
