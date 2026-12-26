import hashlib
import secrets
from datetime import UTC, datetime, timedelta
from typing import Literal
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import Settings, get_settings
from app.core.security import create_token, decode_token, get_current_user_id
from app.db.models import AuthOtpCode, User, UserEntitlement
from app.db.session import get_db
from app.schemas.production import (
    AuthTokenResponse,
    OAuthLoginPayload,
    OtpRequestPayload,
    OtpRequestResponse,
    OtpVerifyPayload,
    RefreshTokenPayload,
    UserProfileResponse,
    UserProfileUpdatePayload,
)
from app.services.notifications.email_sender import send_otp_email

router = APIRouter(prefix="/auth", tags=["Authentication"])


def _hash_otp(email: str, code: str, secret: str) -> str:
    raw = f"{email.lower()}:{code}:{secret}".encode()
    return hashlib.sha256(raw).hexdigest()


async def _get_or_create_entitlement(db: AsyncSession, user_id: UUID) -> UserEntitlement:
    ent = await db.scalar(select(UserEntitlement).where(UserEntitlement.user_id == user_id))
    if ent is None:
        ent = UserEntitlement(user_id=user_id, plan_tier="free", status="active")
        db.add(ent)
        await db.flush()
    return ent


def _build_profile(user: User, ent: UserEntitlement) -> UserProfileResponse:
    tier: Literal["free", "pro"] = "pro" if ent.plan_tier == "pro" else "free"
    return UserProfileResponse(
        user_id=str(user.id),
        email=user.email,
        full_name=user.full_name,
        auth_provider=user.auth_provider,
        locale=user.locale,
        preferred_currency=user.preferred_currency.strip(),
        travel_style=user.travel_style or {},
        plan_tier=tier,
    )


def _issue_tokens(user: User, ent: UserEntitlement, settings: Settings) -> AuthTokenResponse:
    access_expires = timedelta(minutes=settings.jwt_access_token_expire_minutes)
    refresh_expires = timedelta(days=settings.jwt_refresh_token_expire_days)
    return AuthTokenResponse(
        access_token=create_token(str(user.id), "access", access_expires, settings),
        refresh_token=create_token(str(user.id), "refresh", refresh_expires, settings),
        expires_in=int(access_expires.total_seconds()),
        user=_build_profile(user, ent),
    )


@router.post("/otp/request", response_model=OtpRequestResponse)
async def request_email_otp(
    payload: OtpRequestPayload,
    settings: Settings = Depends(get_settings),
    db: AsyncSession = Depends(get_db),
) -> OtpRequestResponse:
    code = f"{secrets.randbelow(900000) + 100000}"
    expires = datetime.now(UTC) + timedelta(minutes=10)
    otp = AuthOtpCode(
        id=uuid4(),
        email=payload.email.lower(),
        code_hash=_hash_otp(payload.email, code, settings.jwt_secret_key),
        expires_at=expires,
    )
    db.add(otp)
    await db.commit()
    await send_otp_email(to_email=payload.email, code=code, settings=settings)
    return OtpRequestResponse(
        status="sent",
        expires_in_seconds=600,
        dev_otp_code=code if settings.app_env == "dev" else None,
    )


@router.post("/otp/verify", response_model=AuthTokenResponse)
async def verify_email_otp(
    payload: OtpVerifyPayload,
    settings: Settings = Depends(get_settings),
    db: AsyncSession = Depends(get_db),
) -> AuthTokenResponse:
    email_norm = payload.email.lower()
    expected_hash = _hash_otp(email_norm, payload.code, settings.jwt_secret_key)
    now = datetime.now(UTC)

    stmt = (
        select(AuthOtpCode)
        .where(
            AuthOtpCode.email == email_norm,
            AuthOtpCode.consumed_at.is_(None),
            AuthOtpCode.expires_at > now,
        )
        .order_by(AuthOtpCode.created_at.desc())
        .limit(1)
    )
    otp = await db.scalar(stmt)
    if otp is None or not secrets.compare_digest(otp.code_hash, expected_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired OTP code",
        )

    otp.consumed_at = now
    user = await db.scalar(select(User).where(User.email == email_norm))
    if user is None:
        user = User(
            id=uuid4(),
            email=email_norm,
            full_name=payload.full_name or email_norm.split("@")[0].title(),
            auth_provider="email",
            locale="vi-VN",
            preferred_currency="VND",
        )
        db.add(user)
        await db.flush()
    else:
        user.deleted_at = None
        if payload.full_name:
            user.full_name = payload.full_name

    ent = await _get_or_create_entitlement(db, user.id)
    await db.commit()
    return _issue_tokens(user, ent, settings)


@router.post("/oauth", response_model=AuthTokenResponse)
async def oauth_login(
    payload: OAuthLoginPayload,
    settings: Settings = Depends(get_settings),
    db: AsyncSession = Depends(get_db),
) -> AuthTokenResponse:
    # Production: verify Apple/Google JWKS signature here;
    # dev/staging allows structured token exchange.
    token_digest = hashlib.sha256(payload.identity_token.encode()).hexdigest()[:12]
    email_norm = (
        payload.email.lower() if payload.email else f"{payload.provider}_{token_digest}@users.roamly.app"
    )
    user = await db.scalar(select(User).where(User.email == email_norm))
    if user is None:
        user = User(
            id=uuid4(),
            email=email_norm,
            full_name=payload.full_name or f"Roamly {payload.provider.title()} Explorer",
            auth_provider=payload.provider,
            locale="vi-VN",
            preferred_currency="VND",
        )
        db.add(user)
        await db.flush()
    else:
        user.deleted_at = None
        if payload.full_name:
            user.full_name = payload.full_name

    ent = await _get_or_create_entitlement(db, user.id)
    await db.commit()
    return _issue_tokens(user, ent, settings)


@router.post("/refresh", response_model=AuthTokenResponse)
async def refresh_auth_tokens(
    payload: RefreshTokenPayload,
    settings: Settings = Depends(get_settings),
    db: AsyncSession = Depends(get_db),
) -> AuthTokenResponse:
    decoded = decode_token(payload.refresh_token, "refresh", settings)
    user = await db.scalar(
        select(User).where(User.id == UUID(str(decoded["sub"])), User.deleted_at.is_(None))
    )
    if user is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Account not found")
    ent = await _get_or_create_entitlement(db, user.id)
    await db.commit()
    return _issue_tokens(user, ent, settings)


@router.get("/me", response_model=UserProfileResponse)
async def get_my_profile(
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> UserProfileResponse:
    user = await db.scalar(select(User).where(User.id == UUID(user_id), User.deleted_at.is_(None)))
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    ent = await _get_or_create_entitlement(db, user.id)
    await db.commit()
    return _build_profile(user, ent)


@router.patch("/me", response_model=UserProfileResponse)
async def update_my_profile(
    payload: UserProfileUpdatePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> UserProfileResponse:
    user = await db.scalar(select(User).where(User.id == UUID(user_id), User.deleted_at.is_(None)))
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    if payload.full_name is not None:
        user.full_name = payload.full_name
    if payload.locale is not None:
        user.locale = payload.locale
    if payload.preferred_currency is not None:
        user.preferred_currency = payload.preferred_currency.upper()
    if payload.travel_style is not None:
        user.travel_style = payload.travel_style

    ent = await _get_or_create_entitlement(db, user.id)
    await db.commit()
    return _build_profile(user, ent)


@router.delete("/me")
async def delete_my_account(
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    user = await db.scalar(select(User).where(User.id == UUID(user_id)))
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    # App Store Guideline 5.1.1(v): immediately soft-delete + anonymize PII if not default dev account
    user.deleted_at = datetime.now(UTC)
    if str(user.id) != "00000000-0000-0000-0000-000000000001":
        user.email = f"deleted_{user.id}@deleted.roamly.app"
        user.full_name = "Deleted User"
    await db.commit()
    return {"status": "deleted", "user_id": user_id}
