import json
import logging
from typing import Any, Dict, Optional
from fastapi import Request
from sqlalchemy.orm import Session

from app.models.audit import AuditLog

logger = logging.getLogger("robolens.audit")


def _extract_client_ip(request: Optional[Request]) -> Optional[str]:
    if request is None:
        return None
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()[:50]
    if request.client:
        return (request.client.host or "")[:50]
    return None


def record_audit_event(
    db: Session,
    *,
    action: str,
    resource_type: str,
    resource_id: Optional[str] = None,
    user_id: Optional[str] = None,
    details: Optional[Dict[str, Any]] = None,
    request: Optional[Request] = None,
    commit: bool = False
) -> AuditLog:
    """
    Persist an immutable audit trail entry in `audit_logs`.
    Does not swallow database errors silently unless commit=False caller handles tx,
    but safely serializes details payloads.
    """
    payload: Dict[str, Any] = dict(details or {})
    if request is not None:
        req_id = getattr(request.state, "request_id", None) or request.headers.get("X-Request-ID")
        if req_id:
            payload.setdefault("request_id", req_id)

    entry = AuditLog(
        user_id=user_id,
        action=action[:100],
        resource_type=resource_type[:100],
        resource_id=resource_id[:100] if resource_id else None,
        details_json=json.dumps(payload, default=str) if payload else None,
        ip_address=_extract_client_ip(request),
    )
    db.add(entry)
    if commit:
        db.commit()
    return entry
