import uuid
from typing import Any, Optional
from fastapi import APIRouter, Body, Depends, HTTPException, Request, status
from fastapi.security import OAuth2PasswordRequestForm
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.security import (
    verify_password,
    get_password_hash,
    create_access_token,
    create_refresh_token,
    decode_token,
    token_remaining_ttl_seconds,
)
from app.models.user import User, UserRole
from app.schemas.auth import (
    UserRegister,
    TokenResponse,
    TokenRefresh,
    LogoutRequest,
    ForgotPasswordRequest,
    VerifyOtpRequest,
    ResetPasswordRequest,
    UserProfile,
    UserUpdate
)
from app.schemas.common import ApiResponse
from app.api.deps import get_current_active_user, get_current_token_payload
from app.services.token_store import token_store
from app.services.audit_service import record_audit_event

router = APIRouter()


def _issue_session_tokens(user_id: str, family_id: Optional[str] = None) -> TokenResponse:
    access_token = create_access_token(user_id)
    rt_jti = str(uuid.uuid4())
    rt_family = family_id or str(uuid.uuid4())
    refresh_token = create_refresh_token(user_id, jti=rt_jti, family_id=rt_family)
    rt_ttl = settings.REFRESH_TOKEN_EXPIRE_DAYS * 86400
    token_store.register_refresh_token(rt_jti, user_id, rt_family, rt_ttl)
    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        token_type="bearer",
        expires_in=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60
    )


@router.post("/register", response_model=ApiResponse[UserProfile], status_code=status.HTTP_201_CREATED)
def register(
    user_in: UserRegister,
    request: Request,
    db: Session = Depends(get_db)
) -> Any:
    """Create a new contributor account."""
    normalized_email = user_in.email.strip().lower()
    existing_user = db.query(User).filter(User.email == normalized_email).first()
    if existing_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="A user with this email already exists."
        )

    user = User(
        email=normalized_email,
        hashed_password=get_password_hash(user_in.password),
        full_name=user_in.full_name,
        role=UserRole.CONTRIBUTOR,
        is_active=True
    )
    db.add(user)
    db.flush()
    record_audit_event(
        db,
        action="USER_REGISTERED",
        resource_type="user",
        resource_id=user.id,
        user_id=user.id,
        details={"email": user.email, "role": user.role.value},
        request=request
    )
    db.commit()
    db.refresh(user)
    return ApiResponse(data=user)


@router.post("/login", response_model=ApiResponse[TokenResponse])
def login(
    request: Request,
    form_data: OAuth2PasswordRequestForm = Depends(),
    db: Session = Depends(get_db)
) -> Any:
    """Authenticate a user using OAuth2 form data."""
    normalized_email = form_data.username.strip().lower()
    user = db.query(User).filter(User.email == normalized_email).first()
    if not user or not verify_password(form_data.password, user.hashed_password):
        record_audit_event(
            db,
            action="LOGIN_FAILED",
            resource_type="user",
            resource_id=user.id if user else None,
            user_id=user.id if user else None,
            details={"email": normalized_email},
            request=request,
            commit=True
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )
    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is inactive"
        )

    tokens = _issue_session_tokens(user.id)
    record_audit_event(
        db,
        action="LOGIN_SUCCESS",
        resource_type="user",
        resource_id=user.id,
        user_id=user.id,
        request=request,
        commit=True
    )
    return ApiResponse(data=tokens)


@router.post("/refresh", response_model=ApiResponse[TokenResponse])
def refresh_token(
    token_in: TokenRefresh,
    request: Request,
    db: Session = Depends(get_db)
) -> Any:
    """Renew an access token with single-use refresh token rotation & reuse detection."""
    payload = decode_token(token_in.refresh_token)
    if not payload or payload.get("type") != "refresh":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid refresh token",
            headers={"WWW-Authenticate": "Bearer"}
        )

    rt_jti = payload.get("jti")
    family_id = payload.get("family_id")
    ttl = token_remaining_ttl_seconds(payload)
    if not rt_jti or not token_store.consume_refresh_token(rt_jti, family_id, ttl):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Refresh token expired, revoked, or already rotated",
            headers={"WWW-Authenticate": "Bearer"}
        )

    user_id = payload.get("sub")
    user = db.query(User).filter(User.id == user_id).first()
    if not user or not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User not found or inactive"
        )

    tokens = _issue_session_tokens(user.id, family_id=family_id)
    record_audit_event(
        db,
        action="TOKEN_REFRESHED",
        resource_type="user",
        resource_id=user.id,
        user_id=user.id,
        request=request,
        commit=True
    )
    return ApiResponse(data=tokens)


@router.post("/logout", response_model=ApiResponse[dict])
def logout(
    request: Request,
    logout_in: Optional[LogoutRequest] = Body(default=None),
    token_payload: dict = Depends(get_current_token_payload),
    current_user: User = Depends(get_current_active_user),
    db: Session = Depends(get_db)
) -> Any:
    """Revoke the current access token (and optional refresh token family)."""
    access_jti = token_payload.get("jti")
    if access_jti:
        token_store.revoke_token(access_jti, token_remaining_ttl_seconds(token_payload))

    if logout_in and logout_in.refresh_token:
        rt_payload = decode_token(logout_in.refresh_token)
        if rt_payload and rt_payload.get("type") == "refresh":
            rt_ttl = token_remaining_ttl_seconds(rt_payload)
            if rt_payload.get("jti"):
                token_store.revoke_token(rt_payload["jti"], rt_ttl)
            if rt_payload.get("family_id"):
                token_store.revoke_family(rt_payload["family_id"], rt_ttl)

    record_audit_event(
        db,
        action="LOGOUT",
        resource_type="user",
        resource_id=current_user.id,
        user_id=current_user.id,
        request=request,
        commit=True
    )
    return ApiResponse(data={"message": "Logged out successfully"})


@router.get("/users/me", response_model=ApiResponse[UserProfile])
def get_current_user_profile(current_user: User = Depends(get_current_active_user)) -> Any:
    """Get profile of current authenticated user."""
    return ApiResponse(data=current_user)


@router.patch("/users/me", response_model=ApiResponse[UserProfile])
def update_current_user_profile(
    user_update: UserUpdate,
    request: Request,
    current_user: User = Depends(get_current_active_user),
    db: Session = Depends(get_db)
) -> Any:
    """Update profile fields for the authenticated user."""
    if user_update.full_name is not None:
        current_user.full_name = user_update.full_name
    record_audit_event(
        db,
        action="PROFILE_UPDATED",
        resource_type="user",
        resource_id=current_user.id,
        user_id=current_user.id,
        details={"full_name": current_user.full_name},
        request=request
    )
    db.commit()
    db.refresh(current_user)
    return ApiResponse(data=current_user)


@router.post("/forgot-password", response_model=ApiResponse[dict])
def forgot_password(
    payload: ForgotPasswordRequest,
    request: Request,
    db: Session = Depends(get_db)
) -> Any:
    """Initiate 4-digit OTP password recovery (does not leak user existence in production)."""
    normalized_email = payload.email.strip().lower()
    user = db.query(User).filter(User.email == normalized_email).first()
    dev_otp = None

    if user and user.is_active:
        otp = token_store.create_otp_challenge(normalized_email, ttl_seconds=600)
        if not settings.is_production:
            dev_otp = otp
        record_audit_event(
            db,
            action="PASSWORD_RESET_REQUESTED",
            resource_type="user",
            resource_id=user.id,
            user_id=user.id,
            details={"channel": payload.channel},
            request=request,
            commit=True
        )

    response_data = {
        "message": "If an active account matches that email, a 4-digit verification code has been sent.",
        "expires_in_seconds": 600,
    }
    if dev_otp is not None:
        response_data["dev_otp"] = dev_otp
    return ApiResponse(data=response_data)


@router.post("/verify-otp", response_model=ApiResponse[dict])
def verify_otp(
    payload: VerifyOtpRequest,
    request: Request,
    db: Session = Depends(get_db)
) -> Any:
    """Verify 4-digit recovery OTP and issue a short-lived single-use reset token."""
    normalized_email = payload.email.strip().lower()
    reset_token = token_store.verify_otp_challenge(normalized_email, payload.otp)
    if not reset_token:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired verification code"
        )
    return ApiResponse(data={"reset_token": reset_token, "expires_in_seconds": 600})


@router.post("/reset-password", response_model=ApiResponse[dict])
def reset_password(
    payload: ResetPasswordRequest,
    request: Request,
    db: Session = Depends(get_db)
) -> Any:
    """Reset account password using a verified single-use reset token."""
    normalized_email = payload.email.strip().lower()
    if not token_store.consume_reset_token(normalized_email, payload.reset_token):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired password reset token"
        )

    user = db.query(User).filter(User.email == normalized_email).first()
    if not user or not user.is_active:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    user.hashed_password = get_password_hash(payload.new_password)
    record_audit_event(
        db,
        action="PASSWORD_RESET_COMPLETED",
        resource_type="user",
        resource_id=user.id,
        user_id=user.id,
        request=request
    )
    db.commit()
    return ApiResponse(data={"message": "Password reset successfully"})
