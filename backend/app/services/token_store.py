import hashlib
import logging
import secrets
import threading
import time
from typing import Dict, Optional, Tuple
import redis
from app.core.config import settings

logger = logging.getLogger("robolens.token_store")


class TokenStore:
    """
    Hybrid Redis + in-memory token revocation & refresh-rotation store.
    Uses Redis in distributed/production deployments and falls back cleanly
    to a thread-safe TTL-pruned in-memory store in local/test environments.
    """

    def __init__(self):
        self._lock = threading.Lock()
        self._revoked_jtis: Dict[str, float] = {}
        self._revoked_families: Dict[str, float] = {}
        self._active_refresh_tokens: Dict[str, Tuple[str, str, float]] = {}  # jti -> (user_id, family_id, exp_ts)
        self._used_refresh_tokens: Dict[str, Tuple[str, float]] = {}  # jti -> (family_id, exp_ts)
        self._otp_challenges: Dict[str, Tuple[str, int, float]] = {}  # email -> (otp_hash, attempts, exp_ts)
        self._reset_tokens: Dict[str, Tuple[str, float]] = {}  # token -> (email, exp_ts)
        self._redis_client: Optional[redis.Redis] = None
        self._redis_checked_at: float = 0.0

    def _get_redis(self) -> Optional[redis.Redis]:
        now = time.time()
        # Re-probe Redis at most every 30s if previously unavailable
        if self._redis_client is None and (now - self._redis_checked_at) > 30.0:
            self._redis_checked_at = now
            try:
                client = redis.from_url(
                    settings.REDIS_URL,
                    socket_connect_timeout=0.3,
                    socket_timeout=0.3,
                    decode_responses=True
                )
                client.ping()
                self._redis_client = client
            except Exception:
                self._redis_client = None
        return self._redis_client

    def _prune_locked(self, now: float) -> None:
        self._revoked_jtis = {k: v for k, v in self._revoked_jtis.items() if v > now}
        self._revoked_families = {k: v for k, v in self._revoked_families.items() if v > now}
        self._active_refresh_tokens = {k: v for k, v in self._active_refresh_tokens.items() if v[2] > now}
        self._used_refresh_tokens = {k: v for k, v in self._used_refresh_tokens.items() if v[1] > now}

    def revoke_token(self, jti: str, ttl_seconds: int) -> None:
        if not jti:
            return
        ttl = max(int(ttl_seconds), 1)
        r = self._get_redis()
        if r is not None:
            try:
                r.setex(f"rl:revoked:jti:{jti}", ttl, "1")
                return
            except Exception as e:
                logger.warning(f"Redis revoke_token fallback to memory: {e}")
                self._redis_client = None

        with self._lock:
            now = time.time()
            self._prune_locked(now)
            self._revoked_jtis[jti] = now + ttl

    def is_token_revoked(self, jti: Optional[str]) -> bool:
        if not jti:
            return False
        r = self._get_redis()
        if r is not None:
            try:
                return bool(r.exists(f"rl:revoked:jti:{jti}"))
            except Exception:
                self._redis_client = None

        with self._lock:
            now = time.time()
            exp = self._revoked_jtis.get(jti)
            if exp is None:
                return False
            if exp <= now:
                del self._revoked_jtis[jti]
                return False
            return True

    def revoke_family(self, family_id: str, ttl_seconds: int) -> None:
        if not family_id:
            return
        ttl = max(int(ttl_seconds), 1)
        r = self._get_redis()
        if r is not None:
            try:
                r.setex(f"rl:revoked:family:{family_id}", ttl, "1")
                return
            except Exception:
                self._redis_client = None

        with self._lock:
            now = time.time()
            self._prune_locked(now)
            self._revoked_families[family_id] = now + ttl

    def is_family_revoked(self, family_id: Optional[str]) -> bool:
        if not family_id:
            return False
        r = self._get_redis()
        if r is not None:
            try:
                return bool(r.exists(f"rl:revoked:family:{family_id}"))
            except Exception:
                self._redis_client = None

        with self._lock:
            now = time.time()
            exp = self._revoked_families.get(family_id)
            if exp is None:
                return False
            if exp <= now:
                del self._revoked_families[family_id]
                return False
            return True

    def register_refresh_token(self, jti: str, user_id: str, family_id: str, ttl_seconds: int) -> None:
        ttl = max(int(ttl_seconds), 1)
        r = self._get_redis()
        if r is not None:
            try:
                r.setex(f"rl:rt:active:{jti}", ttl, f"{user_id}:{family_id}")
                return
            except Exception:
                self._redis_client = None

        with self._lock:
            now = time.time()
            self._prune_locked(now)
            self._active_refresh_tokens[jti] = (user_id, family_id, now + ttl)

    def consume_refresh_token(self, jti: str, family_id: Optional[str], ttl_seconds: int) -> bool:
        """
        Single-use refresh token consumption with replay detection.
        Returns True if valid and consumed, False if revoked or already rotated.
        If replay of an already-rotated token is detected, revokes the entire family.
        """
        if self.is_token_revoked(jti) or self.is_family_revoked(family_id):
            return False

        ttl = max(int(ttl_seconds), 1)
        r = self._get_redis()
        if r is not None:
            try:
                active_key = f"rl:rt:active:{jti}"
                used_key = f"rl:rt:used:{jti}"
                if r.exists(used_key):
                    if family_id:
                        self.revoke_family(family_id, ttl)
                    return False
                val = r.getdel(active_key) if hasattr(r, "getdel") else r.get(active_key)
                if val is not None and not hasattr(r, "getdel"):
                    r.delete(active_key)
                if val is not None:
                    r.setex(used_key, ttl, family_id or "1")
                    return True
                # If token was never registered (e.g. minted prior to server restart), allow once and record used
                r.setex(used_key, ttl, family_id or "1")
                return True
            except Exception:
                self._redis_client = None

        with self._lock:
            now = time.time()
            self._prune_locked(now)
            if jti in self._used_refresh_tokens:
                fam = family_id or self._used_refresh_tokens[jti][0]
                if fam:
                    self._revoked_families[fam] = now + ttl
                return False
            self._active_refresh_tokens.pop(jti, None)
            self._used_refresh_tokens[jti] = (family_id or "", now + ttl)
            return True

    def create_otp_challenge(self, email: str, ttl_seconds: int = 600) -> str:
        """Create a 4-digit OTP challenge for password recovery (stored hashed)."""
        otp = f"{secrets.randbelow(10000):04d}"
        otp_hash = hashlib.sha256(otp.encode("utf-8")).hexdigest()
        key = email.strip().lower()
        ttl = max(60, int(ttl_seconds))

        r = self._get_redis()
        if r is not None:
            try:
                r.setex(f"rl:otp:{key}", ttl, f"{otp_hash}:0")
                return otp
            except Exception:
                self._redis_client = None

        with self._lock:
            now = time.time()
            self._prune_locked(now)
            self._otp_challenges[key] = (otp_hash, 0, now + ttl)
        return otp

    def verify_otp_challenge(self, email: str, otp: str, max_attempts: int = 5) -> Optional[str]:
        """Verify 4-digit OTP and issue a single-use reset token on success."""
        key = email.strip().lower()
        candidate_hash = hashlib.sha256(otp.strip().encode("utf-8")).hexdigest()

        r = self._get_redis()
        if r is not None:
            try:
                raw = r.get(f"rl:otp:{key}")
                if not raw:
                    return None
                stored_hash, attempts_str = raw.split(":", 1)
                attempts = int(attempts_str)
                if attempts >= max_attempts:
                    r.delete(f"rl:otp:{key}")
                    return None
                if not secrets.compare_digest(stored_hash, candidate_hash):
                    ttl = max(1, r.ttl(f"rl:otp:{key}"))
                    r.setex(f"rl:otp:{key}", ttl, f"{stored_hash}:{attempts + 1}")
                    return None
                r.delete(f"rl:otp:{key}")
                reset_tok = secrets.token_urlsafe(32)
                r.setex(f"rl:reset:{reset_tok}", 600, key)
                return reset_tok
            except Exception:
                self._redis_client = None

        with self._lock:
            now = time.time()
            entry = self._otp_challenges.get(key)
            if not entry or entry[2] <= now:
                self._otp_challenges.pop(key, None)
                return None
            stored_hash, attempts, exp_ts = entry
            if attempts >= max_attempts:
                self._otp_challenges.pop(key, None)
                return None
            if not secrets.compare_digest(stored_hash, candidate_hash):
                self._otp_challenges[key] = (stored_hash, attempts + 1, exp_ts)
                return None
            self._otp_challenges.pop(key, None)
            reset_tok = secrets.token_urlsafe(32)
            self._reset_tokens[reset_tok] = (key, now + 600)
            return reset_tok

    def consume_reset_token(self, email: str, reset_token: str) -> bool:
        """Consume single-use password reset token."""
        key = email.strip().lower()
        r = self._get_redis()
        if r is not None:
            try:
                stored_email = r.getdel(f"rl:reset:{reset_token}") if hasattr(r, "getdel") else r.get(f"rl:reset:{reset_token}")
                if stored_email is not None and not hasattr(r, "getdel"):
                    r.delete(f"rl:reset:{reset_token}")
                return stored_email == key
            except Exception:
                self._redis_client = None

        with self._lock:
            now = time.time()
            entry = self._reset_tokens.pop(reset_token, None)
            return bool(entry and entry[1] > now and entry[0] == key)

    def reset_in_memory(self) -> None:
        """Helper for unit tests."""
        with self._lock:
            self._revoked_jtis.clear()
            self._revoked_families.clear()
            self._active_refresh_tokens.clear()
            self._used_refresh_tokens.clear()
            self._otp_challenges.clear()
            self._reset_tokens.clear()


token_store = TokenStore()
