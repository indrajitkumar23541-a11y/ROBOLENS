import socket
import urllib.request
from typing import Any, Dict
import redis
from fastapi import APIRouter, Depends, Response, status
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.core import database as db_core
from app.core.config import settings
from app.core.database import get_db
from app.schemas.common import ApiResponse

router = APIRouter()


def _probe_dependencies(db: Session) -> Dict[str, Any]:
    health_status: Dict[str, Any] = {
        "status": "HEALTHY",
        "environment": settings.ENVIRONMENT,
        "database_backend": db_core.ACTIVE_DATABASE_BACKEND,
        "services": {
            "api": "UP",
            "database": "UNKNOWN",
            "redis": "UNKNOWN",
            "object_storage": "UNKNOWN",
            "temporal": "UNKNOWN"
        }
    }

    # 1. Database Check
    try:
        db.execute(text("SELECT 1"))
        health_status["services"]["database"] = "UP"
    except Exception as e:
        health_status["services"]["database"] = f"DOWN: {str(e)}"
        health_status["status"] = "UNHEALTHY"

    # 2. Redis Check
    try:
        r = redis.from_url(settings.REDIS_URL, socket_connect_timeout=0.4)
        r.ping()
        health_status["services"]["redis"] = "UP"
    except Exception:
        health_status["services"]["redis"] = "OFFLINE"
        if health_status["status"] == "HEALTHY":
            health_status["status"] = "DEGRADED"

    # 3. S3 / MinIO Check
    try:
        req = urllib.request.Request(f"{settings.S3_ENDPOINT_URL}/minio/health/live")
        with urllib.request.urlopen(req, timeout=0.4) as resp:
            health_status["services"]["object_storage"] = "UP" if resp.status == 200 else f"STATUS_{resp.status}"
    except Exception:
        health_status["services"]["object_storage"] = "OFFLINE"
        if health_status["status"] == "HEALTHY":
            health_status["status"] = "DEGRADED"

    # 4. Temporal TCP Check
    if settings.TEMPORAL_ENABLED:
        try:
            host, port_str = settings.TEMPORAL_HOST.split(":")
            with socket.create_connection((host, int(port_str)), timeout=0.4):
                health_status["services"]["temporal"] = "UP"
        except Exception:
            health_status["services"]["temporal"] = "OFFLINE"
            if health_status["status"] == "HEALTHY":
                health_status["status"] = "DEGRADED"
    else:
        health_status["services"]["temporal"] = "DISABLED"

    return health_status


@router.get("/live", response_model=ApiResponse[Dict[str, str]])
def liveness_probe() -> Any:
    """Kubernetes / load-balancer liveness probe."""
    return ApiResponse(data={"status": "ALIVE"})


@router.get("/ready", response_model=ApiResponse[Dict[str, Any]])
def readiness_probe(response: Response, db: Session = Depends(get_db)) -> Any:
    """Kubernetes / load-balancer readiness probe. Returns 503 if primary DB is down."""
    probe = _probe_dependencies(db)
    if probe["services"]["database"] != "UP":
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
    return ApiResponse(data=probe)


@router.get("", response_model=ApiResponse[Dict[str, Any]])
def health_check(db: Session = Depends(get_db)) -> Any:
    """Diagnostic health probe for API, Database, Redis, Object Storage, and Temporal."""
    return ApiResponse(data=_probe_dependencies(db))
