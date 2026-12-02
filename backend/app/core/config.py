import logging
import os
from typing import List, Optional
from pydantic_settings import BaseSettings, SettingsConfigDict

logger = logging.getLogger("robolens.config")

DEFAULT_DEV_SECRET_KEY = "robolens_super_secret_jwt_key_change_in_production_32charsmin"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=(".env", "infra/.env"),
        env_file_encoding="utf-8",
        extra="ignore"
    )

    # General
    PROJECT_NAME: str = "ROBOLENS API"
    VERSION: str = "1.0.0"
    API_V1_STR: str = "/api/v1"
    ENVIRONMENT: str = "development"
    LOG_LEVEL: str = "INFO"
    LOG_FORMAT: str = "text"  # "text" or "json"

    # Security & JWT
    SECRET_KEY: str = DEFAULT_DEV_SECRET_KEY
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7

    # CORS
    ALLOWED_ORIGINS: List[str] = ["*"]

    # Rate Limiting
    RATE_LIMIT_ENABLED: bool = True
    RATE_LIMIT_AUTH_REQUESTS: int = 20
    RATE_LIMIT_AUTH_WINDOW_SECONDS: int = 60
    RATE_LIMIT_API_REQUESTS: int = 120
    RATE_LIMIT_API_WINDOW_SECONDS: int = 60

    # Database
    DATABASE_URL: str = "postgresql+psycopg2://robolens_user:robolens_password@localhost:5432/robolens"
    DB_CONNECT_TIMEOUT_SECONDS: int = 2

    # Redis
    REDIS_URL: str = "redis://localhost:6379/0"

    # S3 Object Storage (MinIO or AWS)
    S3_ENDPOINT_URL: Optional[str] = "http://localhost:9000"
    S3_PUBLIC_ENDPOINT_URL: Optional[str] = "http://localhost:9000"
    S3_ACCESS_KEY: str = "minioadmin"
    S3_SECRET_KEY: str = "minioadmin"
    S3_REGION: str = "us-east-1"
    S3_BUCKET_RAW: str = "robolens-raw-media"
    S3_BUCKET_PROCESSED: str = "robolens-processed-media"
    S3_BUCKET_DATASETS: str = "robolens-datasets"
    S3_PRESIGNED_URL_EXPIRE_SECONDS: int = 3600
    S3_STRICT_VERIFY: bool = False
    MAX_UPLOAD_SIZE_BYTES: int = 2 * 1024 * 1024 * 1024  # 2 GiB

    # Temporal Workflow & Worker Dispatch
    TEMPORAL_ENABLED: bool = False
    TEMPORAL_HOST: str = "localhost:7233"
    TEMPORAL_NAMESPACE: str = "default"
    TEMPORAL_TASK_QUEUE: str = "robolens-video-pipeline"
    AUTO_PROCESS_ON_UPLOAD: bool = True

    @property
    def is_production(self) -> bool:
        return self.ENVIRONMENT.lower() == "production"

    @property
    def cors_allow_credentials(self) -> bool:
        # Browsers reject Access-Control-Allow-Credentials: true with wildcard '*'
        return "*" not in self.ALLOWED_ORIGINS

    def validate_production_safety(self) -> None:
        """Warn or fail fast when insecure development defaults are used in production."""
        if self.SECRET_KEY == DEFAULT_DEV_SECRET_KEY or len(self.SECRET_KEY) < 32:
            msg = "Insecure JWT SECRET_KEY detected. Set a strong 32+ char SECRET_KEY via environment variables."
            if self.is_production:
                raise RuntimeError(msg)
            logger.warning(msg)
        if self.is_production and "*" in self.ALLOWED_ORIGINS:
            logger.warning("ALLOWED_ORIGINS includes '*' in production; set explicit origins for strict CORS.")


settings = Settings()
