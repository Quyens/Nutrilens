import time
from collections import defaultdict
from typing import Dict, List, Optional
import jwt
from fastapi import Header, HTTPException, Request, status
from app.config import settings

_REQUEST_LOG: Dict[str, List[float]] = defaultdict(list)


def check_rate_limit(request: Request) -> None:
    ip = request.client.host if request.client else "unknown"
    now = time.time()
    window_start = now - 60.0
    timestamps = [ts for ts in _REQUEST_LOG[ip] if ts >= window_start]
    if len(timestamps) >= settings.rate_limit_per_minute:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Rate limit exceeded. Please try again in a minute.",
        )
    timestamps.append(now)
    _REQUEST_LOG[ip] = timestamps


def get_optional_user_id(authorization: Optional[str] = Header(default=None)) -> str:
    """
    Verifies Supabase JWT when SUPABASE_JWT_SECRET is configured and a Bearer token is supplied.
    Falls back to 'guest' when running in offline/guest mode.
    """
    if not authorization or not authorization.startswith("Bearer "):
        return "guest"
    token = authorization.removeprefix("Bearer ").strip()
    if not token:
        return "guest"
    if not settings.supabase_jwt_secret:
        try:
            payload = jwt.decode(token, options={"verify_signature": False})
            return str(payload.get("sub") or "guest")
        except jwt.PyJWTError:
            return "guest"
    try:
        payload = jwt.decode(
            token,
            settings.supabase_jwt_secret,
            algorithms=["HS256"],
            audience="authenticated",
        )
        return str(payload.get("sub") or "guest")
    except jwt.PyJWTError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid Supabase JWT: {exc}",
        )
