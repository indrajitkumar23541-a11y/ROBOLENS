import logging
import threading
import time
import uuid
from typing import Dict, Optional, Tuple
import redis
from fastapi import Request
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware

from app.core.config import settings
from app.core.logging_config import request_id_ctx
from app.core.metrics import metrics_registry

logger = logging.getLogger("robolens.http")


class RateLimiter:
    """
    Fixed-window rate limiter backed by Redis with thread-safe in-memory fallback.
    """

    def __init__(self):
        self._lock = threading.Lock()
        self._counters: Dict[str, Tuple[int, float]] = {}
        self._redis_client: Optional[redis.Redis] = None
        self._redis_checked_at: float = 0.0

    def _get_redis(self) -> Optional[redis.Redis]:
        now = time.time()
        if self._redis_client is None and (now - self._redis_checked_at) > 30.0:
            self._redis_checked_at = now
            try:
                client = redis.from_url(
                    settings.REDIS_URL,
                    socket_connect_timeout=0.2,
                    socket_timeout=0.2,
                    decode_responses=True
                )
                client.ping()
                self._redis_client = client
            except Exception:
                self._redis_client = None
        return self._redis_client

    def allow(self, key: str, limit: int, window_seconds: int) -> Tuple[bool, int, int]:
        """Returns (allowed, remaining, retry_after_seconds)."""
        r = self._get_redis()
        if r is not None:
            try:
                bucket = int(time.time() // window_seconds)
                redis_key = f"rl:ratelimit:{key}:{bucket}"
                count = r.incr(redis_key)
                if count == 1:
                    r.expire(redis_key, window_seconds + 1)
                remaining = max(0, limit - count)
                ttl = max(1, r.ttl(redis_key))
                return (count <= limit, remaining, ttl)
            except Exception:
                self._redis_client = None

        now = time.time()
        with self._lock:
            # Periodic prune
            if len(self._counters) > 5000:
                self._counters = {k: v for k, v in self._counters.items() if v[1] > now}
            count, reset_at = self._counters.get(key, (0, now + window_seconds))
            if now >= reset_at:
                count = 0
                reset_at = now + window_seconds
            count += 1
            self._counters[key] = (count, reset_at)
            remaining = max(0, limit - count)
            retry_after = max(1, int(reset_at - now))
            return (count <= limit, remaining, retry_after)

    def reset_in_memory(self) -> None:
        with self._lock:
            self._counters.clear()


rate_limiter = RateLimiter()


def _client_ip(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client and request.client.host else "unknown"


class RequestContextAndSecurityMiddleware(BaseHTTPMiddleware):
    """
    Adds X-Request-ID correlation, structured access logging, Prometheus metrics,
    and baseline HTTP security headers across all responses.
    """

    async def dispatch(self, request: Request, call_next):
        req_id = request.headers.get("X-Request-ID") or f"req_{uuid.uuid4().hex[:12]}"
        request.state.request_id = req_id
        token = request_id_ctx.set(req_id)
        start = time.perf_counter()

        try:
            response = await call_next(request)
        finally:
            request_id_ctx.reset(token)

        duration = time.perf_counter() - start
        route = request.scope.get("route")
        route_path = getattr(route, "path", request.url.path)

        metrics_registry.observe_request(request.method, route_path, response.status_code, duration)

        response.headers["X-Request-ID"] = req_id
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
        response.headers["Permissions-Policy"] = "camera=(), microphone=()"
        if request.url.path.startswith(f"{settings.API_V1_STR}/auth"):
            response.headers["Cache-Control"] = "no-store"
        if settings.is_production:
            response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"

        if not request.url.path.startswith("/api/v1/health") and request.url.path != "/metrics":
            logger.info(
                f"{request.method} {request.url.path} -> {response.status_code} ({duration * 1000:.1f}ms)"
            )
        return response


class RateLimitMiddleware(BaseHTTPMiddleware):
    """
    Protects auth and API endpoints against brute-force and abusive request bursts.
    """

    AUTH_PROTECTED_PATHS = (
        f"{settings.API_V1_STR}/auth/login",
        f"{settings.API_V1_STR}/auth/register",
        f"{settings.API_V1_STR}/auth/refresh",
        f"{settings.API_V1_STR}/auth/forgot-password",
        f"{settings.API_V1_STR}/auth/verify-otp",
        f"{settings.API_V1_STR}/auth/reset-password",
    )

    async def dispatch(self, request: Request, call_next):
        if not settings.RATE_LIMIT_ENABLED:
            return await call_next(request)

        path = request.url.path
        if not path.startswith(settings.API_V1_STR) or path.startswith(f"{settings.API_V1_STR}/health"):
            return await call_next(request)

        ip = _client_ip(request)
        if path in self.AUTH_PROTECTED_PATHS:
            bucket_key = f"auth:{ip}:{path}"
            limit = settings.RATE_LIMIT_AUTH_REQUESTS
            window = settings.RATE_LIMIT_AUTH_WINDOW_SECONDS
        else:
            bucket_key = f"api:{ip}"
            limit = settings.RATE_LIMIT_API_REQUESTS
            window = settings.RATE_LIMIT_API_WINDOW_SECONDS

        allowed, remaining, retry_after = rate_limiter.allow(bucket_key, limit, window)
        if not allowed:
            req_id = getattr(request.state, "request_id", request.headers.get("X-Request-ID", "req_unknown"))
            metrics_registry.inc_event("rate_limit_exceeded")
            return JSONResponse(
                status_code=429,
                content={
                    "success": False,
                    "error": {
                        "code": "RATE_LIMIT_EXCEEDED",
                        "message": "Too many requests. Please retry later."
                    },
                    "request_id": req_id,
                },
                headers={
                    "Retry-After": str(retry_after),
                    "X-RateLimit-Limit": str(limit),
                    "X-RateLimit-Remaining": "0",
                },
            )

        response = await call_next(request)
        response.headers["X-RateLimit-Limit"] = str(limit)
        response.headers["X-RateLimit-Remaining"] = str(remaining)
        return response
