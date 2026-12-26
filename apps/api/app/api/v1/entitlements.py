from datetime import UTC, datetime, timedelta
from typing import Any, Literal
from uuid import UUID

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import get_current_user_id, verify_revenuecat_webhook
from app.db.models import UsageLedger, UserEntitlement
from app.db.session import get_db
from app.schemas.trip import EntitlementResponse
from app.services.billing.entitlements import build_entitlement

router = APIRouter(tags=["Billing & Entitlements"])


async def _load_usage_and_tier(db: AsyncSession, user_id: str) -> tuple[Literal["free", "pro"], int]:
    uid = UUID(user_id)
    period = datetime.now(UTC).strftime("%Y%m")
    ent = await db.scalar(select(UserEntitlement).where(UserEntitlement.user_id == uid))
    ledger = await db.scalar(
        select(UsageLedger).where(UsageLedger.user_id == uid, UsageLedger.period_yyyymm == period)
    )
    tier: Literal["free", "pro"] = (
        "pro" if (ent and ent.plan_tier == "pro" and ent.status == "active") else "free"
    )
    used = ledger.trips_generated if ledger else 0
    return tier, used


@router.get("/me/entitlements", response_model=EntitlementResponse)
async def get_my_entitlements(
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> EntitlementResponse:
    tier, used = await _load_usage_and_tier(db, user_id)
    return build_entitlement(plan_tier=tier, trips_used_this_month=used)


@router.post("/me/entitlements/start-trial", response_model=EntitlementResponse)
async def start_pro_trial(
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> EntitlementResponse:
    uid = UUID(user_id)
    ent = await db.scalar(select(UserEntitlement).where(UserEntitlement.user_id == uid))
    period_end = datetime.now(UTC) + timedelta(days=7)
    if ent is None:
        ent = UserEntitlement(
            user_id=uid,
            plan_tier="pro",
            status="active",
            current_period_end=period_end,
        )
        db.add(ent)
    else:
        ent.plan_tier = "pro"
        ent.status = "active"
        ent.current_period_end = period_end
    await db.commit()
    _, used = await _load_usage_and_tier(db, user_id)
    return build_entitlement(plan_tier="pro", trips_used_this_month=used)


@router.post("/webhooks/revenuecat", dependencies=[Depends(verify_revenuecat_webhook)])
async def revenuecat_webhook(
    payload: dict[str, Any],
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    event = payload.get("event", {})
    event_type = str(event.get("type", "UNKNOWN"))
    app_user_id = event.get("app_user_id")

    if isinstance(app_user_id, str):
        try:
            uid = UUID(app_user_id)
            ent = await db.scalar(select(UserEntitlement).where(UserEntitlement.user_id == uid))
            if ent is not None:
                if event_type in {"INITIAL_PURCHASE", "RENEWAL", "UNCANCELLATION"}:
                    ent.plan_tier = "pro"
                    ent.status = "active"
                elif event_type in {"EXPIRATION", "BILLING_ISSUE"}:
                    ent.plan_tier = "free"
                    ent.status = "expired"
                await db.commit()
        except ValueError:
            pass

    return {"status": "accepted", "event_type": event_type}
