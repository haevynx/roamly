from typing import Literal

from app.schemas.trip import EntitlementResponse

FREE_TRIPS_PER_MONTH = 2
FREE_MAX_DAYS = 5
PRO_TRIPS_PER_MONTH = 30  # Fair-use ceiling to protect AI unit economics
PRO_MAX_DAYS = 14


def build_entitlement(
    plan_tier: Literal["free", "pro"],
    trips_used_this_month: int = 0,
    status: str = "active",
) -> EntitlementResponse:
    is_pro = plan_tier == "pro" and status == "active"
    return EntitlementResponse(
        plan_tier="pro" if is_pro else "free",
        status=status,
        trips_used_this_month=trips_used_this_month,
        trips_limit_this_month=PRO_TRIPS_PER_MONTH if is_pro else FREE_TRIPS_PER_MONTH,
        max_days_per_trip=PRO_MAX_DAYS if is_pro else FREE_MAX_DAYS,
        offline_maps_unlocked=is_pro,
    )


def can_generate_trip(entitlement: EntitlementResponse, requested_days: int) -> tuple[bool, str | None]:
    if entitlement.trips_used_this_month >= entitlement.trips_limit_this_month:
        return False, "MONTHLY_QUOTA_EXCEEDED"
    if requested_days > entitlement.max_days_per_trip:
        return False, "TRIP_DAYS_LIMIT_EXCEEDED"
    return True, None
