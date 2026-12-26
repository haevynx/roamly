import math
import secrets
from datetime import UTC, datetime, time
from decimal import Decimal
from typing import Any, Literal
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, Header, HTTPException, status
from fastapi.responses import StreamingResponse
from geoalchemy2.functions import ST_X, ST_Y
from sqlalchemy import cast, func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.config import Settings, get_settings
from app.core.security import get_current_user_id
from app.db.models import (
    AIGenerationLog,
    Place,
    Trip,
    TripActivity,
    TripDay,
    UsageLedger,
    UserEntitlement,
)
from app.db.session import get_db
from app.schemas.production import (
    ActivityCreatePayload,
    ActivityUpdatePayload,
    DayReorderPayload,
    RouteOptimizeResponse,
    TripAIChatRequest,
    TripAIChatResponse,
    TripShareResponse,
    TripUpdatePayload,
)
from app.schemas.trip import (
    ActivityAIEditRequest,
    ActivityAIEditResponse,
    GeneratedActivity,
    GeneratedDay,
    GeneratedTripEnvelope,
    TripGenerateRequest,
    TripSummaryItem,
    TripSyncRequest,
    TripSyncResponse,
)
from app.services.ai.planner import PROMPT_VERSION, AITripPlannerService
from app.services.billing.entitlements import build_entitlement, can_generate_trip
from app.services.geo.place_provider import HybridPlaceProvider

router = APIRouter(prefix="/trips", tags=["Trips"])


def _parse_hhmm(value: str | None) -> time:
    try:
        parts = (value or "09:00").split(":")
        return time(hour=int(parts[0]) % 24, minute=int(parts[1]) % 60)
    except Exception:
        return time(9, 0)


def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    r = 6371.0
    p1 = math.radians(lat1)
    p2 = math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a))


async def _load_owned_trip(db: AsyncSession, trip_id: str, user_id: str) -> Trip:
    try:
        trip_uuid = UUID(trip_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid trip_id") from exc

    stmt = (
        select(Trip)
        .options(selectinload(Trip.days).selectinload(TripDay.activities))
        .where(
            Trip.id == trip_uuid,
            Trip.user_id == UUID(user_id),
            Trip.deleted_at.is_(None),
        )
    )
    trip = await db.scalar(stmt)
    if trip is None:
        raise HTTPException(status_code=404, detail="Trip not found")
    return trip


async def _serialize_trip(db: AsyncSession, trip: Trip) -> GeneratedTripEnvelope:
    place_uuids = {
        act.place_id for day in trip.days for act in day.activities if act.place_id is not None
    }
    coords_map: dict[UUID, tuple[str | None, float, float, str | None]] = {}
    if place_uuids:
        geom = cast(Place.location, Place.location.type)
        place_rows = (
            await db.execute(
                select(
                    Place.id,
                    Place.external_place_id,
                    ST_Y(func.ST_GeomFromWKB(func.ST_AsBinary(geom))).label("lat"),
                    ST_X(func.ST_GeomFromWKB(func.ST_AsBinary(geom))).label("lng"),
                    Place.address,
                ).where(Place.id.in_(place_uuids))
            )
        ).all()
        for pid, ext_id, lat, lng, addr in place_rows:
            coords_map[pid] = (ext_id, float(lat), float(lng), addr)

    days_out: list[GeneratedDay] = []
    total_cost = 0.0
    for day in sorted(trip.days, key=lambda d: d.day_number):
        acts_out: list[GeneratedActivity] = []
        for act in sorted(day.activities, key=lambda a: a.sort_order):
            ext_id, lat, lng, addr = coords_map.get(
                act.place_id,  # type: ignore[arg-type]
                (None, 11.9404, 108.4449, None),
            )
            cost_val = float(act.estimated_cost)
            total_cost += cost_val
            acts_out.append(
                GeneratedActivity(
                    activity_id=str(act.id),
                    place_id=ext_id,
                    title=act.custom_title,
                    category=act.category,  # type: ignore[arg-type]
                    start_time=act.start_time.strftime("%H:%M") if act.start_time else "09:00",
                    duration_mins=act.duration_mins,
                    estimated_cost=cost_val,
                    latitude=lat,
                    longitude=lng,
                    address=addr,
                    notes=act.notes,
                    ai_rationale=act.ai_rationale,
                    is_verified=act.is_verified,
                )
            )
        days_out.append(
            GeneratedDay(
                day_number=day.day_number,
                theme=day.theme,
                summary=day.summary or "",
                activities=acts_out,
            )
        )

    return GeneratedTripEnvelope(
        trip_id=str(trip.id),
        title=trip.title,
        destination_name=trip.destination_name,
        map_pack_id=trip.map_pack_id,
        start_date=trip.start_date,
        end_date=trip.end_date,
        travelers_count=trip.travelers_count,
        currency=trip.budget_currency.strip(),
        total_estimated_cost=total_cost,
        version=trip.version,
        days=days_out,
    )


@router.get("", response_model=list[TripSummaryItem])
async def list_my_trips(
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> list[TripSummaryItem]:
    stmt = (
        select(Trip)
        .where(Trip.user_id == UUID(user_id), Trip.deleted_at.is_(None))
        .order_by(Trip.updated_at.desc())
        .limit(30)
    )
    trips = (await db.scalars(stmt)).all()
    return [
        TripSummaryItem(
            trip_id=str(t.id),
            title=t.title,
            destination_name=t.destination_name,
            map_pack_id=t.map_pack_id,
            start_date=t.start_date,
            end_date=t.end_date,
            days_count=max(1, (t.end_date - t.start_date).days + 1),
            travelers_count=t.travelers_count,
            budget_amount=float(t.budget_amount),
            currency=t.budget_currency.strip(),
            version=t.version,
        )
        for t in trips
    ]


@router.get("/{trip_id}", response_model=GeneratedTripEnvelope)
async def get_trip_detail(
    trip_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> GeneratedTripEnvelope:
    trip = await _load_owned_trip(db, trip_id, user_id)
    return await _serialize_trip(db, trip)


@router.patch("/{trip_id}", response_model=GeneratedTripEnvelope)
async def update_trip_metadata(
    trip_id: str,
    payload: TripUpdatePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> GeneratedTripEnvelope:
    trip = await _load_owned_trip(db, trip_id, user_id)
    if payload.title is not None:
        trip.title = payload.title
    if payload.start_date is not None:
        trip.start_date = payload.start_date
    if payload.end_date is not None:
        trip.end_date = payload.end_date
    if payload.budget_amount is not None:
        trip.budget_amount = Decimal(str(payload.budget_amount))
    if payload.travelers_count is not None:
        trip.travelers_count = payload.travelers_count
    trip.version += 1
    await db.commit()
    return await _serialize_trip(db, trip)


@router.delete("/{trip_id}")
async def delete_trip(
    trip_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    trip = await _load_owned_trip(db, trip_id, user_id)
    trip.deleted_at = datetime.now(UTC)
    await db.commit()
    return {"status": "deleted", "trip_id": trip_id}


@router.post("/{trip_id}/share", response_model=TripShareResponse)
async def share_trip(
    trip_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> TripShareResponse:
    trip = await _load_owned_trip(db, trip_id, user_id)
    if not trip.share_slug:
        trip.share_slug = secrets.token_urlsafe(8)
    trip.is_public = True
    await db.commit()

    lines = [f"✈️ {trip.title} ({trip.destination_name})", f"📅 {trip.start_date} → {trip.end_date}"]
    for day in sorted(trip.days, key=lambda d: d.day_number):
        lines.append(f"\n🗓️ Ngày {day.day_number}: {day.theme}")
        for idx, act in enumerate(sorted(day.activities, key=lambda a: a.sort_order), start=1):
            t_str = act.start_time.strftime("%H:%M") if act.start_time else "09:00"
            lines.append(f"  {idx}. {t_str} · {act.custom_title}")
    share_url = f"https://roamly.app/s/{trip.share_slug}"
    lines.append(f"\n🔗 {share_url}")

    return TripShareResponse(
        trip_id=str(trip.id),
        share_slug=trip.share_slug,
        share_url=share_url,
        share_text="\n".join(lines),
    )


@router.post("/generate")
async def generate_trip_stream(
    request: TripGenerateRequest,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
    user_id: str = Depends(get_current_user_id),
    settings: Settings = Depends(get_settings),
    db: AsyncSession = Depends(get_db),
) -> StreamingResponse:
    del idempotency_key
    uid = UUID(user_id)
    period = datetime.now(UTC).strftime("%Y%m")

    ent_row = await db.scalar(select(UserEntitlement).where(UserEntitlement.user_id == uid))
    plan_tier: Literal["free", "pro"] = "pro" if (ent_row and ent_row.plan_tier == "pro") else "free"
    ledger = await db.scalar(
        select(UsageLedger).where(UsageLedger.user_id == uid, UsageLedger.period_yyyymm == period)
    )
    used_count = ledger.trips_generated if ledger else 0

    entitlement = build_entitlement(plan_tier=plan_tier, trips_used_this_month=used_count)
    allowed, reason = can_generate_trip(entitlement, request.days)
    if not allowed and settings.app_env != "dev":
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail={"code": reason, "upgrade_required": True},
        )

    if ledger is None:
        ledger = UsageLedger(
            id=uuid4(),
            user_id=uid,
            period_yyyymm=period,
            trips_generated=1,
            ai_edits_used=0,
            total_tokens=0,
        )
        db.add(ledger)
    else:
        ledger.trips_generated += 1
    await db.commit()

    planner = AITripPlannerService(settings=settings, place_provider=HybridPlaceProvider())
    return StreamingResponse(
        planner.stream_itinerary(request, user_id=user_id),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )


@router.post(
    "/{trip_id}/activities",
    response_model=GeneratedActivity,
    status_code=status.HTTP_201_CREATED,
)
async def add_trip_activity(
    trip_id: str,
    payload: ActivityCreatePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> GeneratedActivity:
    trip = await _load_owned_trip(db, trip_id, user_id)
    target_day = next((d for d in trip.days if d.day_number == payload.day_number), None)
    if target_day is None:
        raise HTTPException(status_code=404, detail="Day not found in trip")

    place_db_id: UUID | None = None
    if payload.place_id:
        place_row = await db.scalar(select(Place).where(Place.external_place_id == payload.place_id))
        if place_row is not None:
            place_db_id = place_row.id

    next_order = max((a.sort_order for a in target_day.activities), default=-1) + 1
    act = TripActivity(
        id=uuid4(),
        trip_day_id=target_day.id,
        place_id=place_db_id,
        sort_order=next_order,
        start_time=_parse_hhmm(payload.start_time),
        duration_mins=payload.duration_mins,
        custom_title=payload.title,
        category=payload.category,
        estimated_cost=Decimal(str(payload.estimated_cost)),
        notes=payload.notes,
        is_verified=place_db_id is not None,
    )
    db.add(act)
    trip.version += 1
    await db.commit()

    return GeneratedActivity(
        activity_id=str(act.id),
        place_id=payload.place_id,
        title=act.custom_title,
        category=act.category,  # type: ignore[arg-type]
        start_time=payload.start_time,
        duration_mins=act.duration_mins,
        estimated_cost=float(act.estimated_cost),
        latitude=payload.latitude,
        longitude=payload.longitude,
        address=payload.address,
        notes=act.notes,
        is_verified=act.is_verified,
    )


@router.patch("/{trip_id}/activities/{activity_id}", response_model=GeneratedActivity)
async def update_trip_activity(
    trip_id: str,
    activity_id: str,
    payload: ActivityUpdatePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> GeneratedActivity:
    trip = await _load_owned_trip(db, trip_id, user_id)
    try:
        act_uuid = UUID(activity_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid activity_id") from exc

    target: TripActivity | None = None
    for day in trip.days:
        for act in day.activities:
            if act.id == act_uuid:
                target = act
                break
    if target is None:
        raise HTTPException(status_code=404, detail="Activity not found")

    if payload.title is not None:
        target.custom_title = payload.title
    if payload.category is not None:
        target.category = payload.category
    if payload.start_time is not None:
        target.start_time = _parse_hhmm(payload.start_time)
    if payload.duration_mins is not None:
        target.duration_mins = payload.duration_mins
    if payload.estimated_cost is not None:
        target.estimated_cost = Decimal(str(payload.estimated_cost))
    if payload.notes is not None:
        target.notes = payload.notes
    if payload.is_completed is not None:
        target.is_completed = payload.is_completed
    if payload.move_to_day is not None:
        dest_day = next((d for d in trip.days if d.day_number == payload.move_to_day), None)
        if dest_day is not None and dest_day.id != target.trip_day_id:
            target.trip_day_id = dest_day.id
            target.sort_order = max((a.sort_order for a in dest_day.activities), default=-1) + 1

    trip.version += 1
    await db.commit()

    return GeneratedActivity(
        activity_id=str(target.id),
        place_id=None,
        title=target.custom_title,
        category=target.category,  # type: ignore[arg-type]
        start_time=target.start_time.strftime("%H:%M") if target.start_time else "09:00",
        duration_mins=target.duration_mins,
        estimated_cost=float(target.estimated_cost),
        latitude=11.9404,
        longitude=108.4449,
        notes=target.notes,
        ai_rationale=target.ai_rationale,
        is_verified=target.is_verified,
    )


@router.delete("/{trip_id}/activities/{activity_id}")
async def delete_trip_activity(
    trip_id: str,
    activity_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    trip = await _load_owned_trip(db, trip_id, user_id)
    try:
        act_uuid = UUID(activity_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid activity_id") from exc

    target: TripActivity | None = None
    for day in trip.days:
        for act in day.activities:
            if act.id == act_uuid:
                target = act
                break
    if target is None:
        raise HTTPException(status_code=404, detail="Activity not found")

    await db.delete(target)
    trip.version += 1
    await db.commit()
    return {"status": "deleted", "new_version": trip.version}


@router.post("/{trip_id}/days/{day_number}/reorder")
async def reorder_day_activities(
    trip_id: str,
    day_number: int,
    payload: DayReorderPayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    trip = await _load_owned_trip(db, trip_id, user_id)
    target_day = next((d for d in trip.days if d.day_number == day_number), None)
    if target_day is None:
        raise HTTPException(status_code=404, detail="Day not found")

    order_map = {aid: idx for idx, aid in enumerate(payload.activity_ids)}
    for act in target_day.activities:
        if str(act.id) in order_map:
            act.sort_order = order_map[str(act.id)]
    trip.version += 1
    await db.commit()
    return {"status": "reordered", "new_version": trip.version}


@router.post("/{trip_id}/days/{day_number}/optimize-route", response_model=RouteOptimizeResponse)
async def optimize_day_route(
    trip_id: str,
    day_number: int,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> RouteOptimizeResponse:
    trip = await _load_owned_trip(db, trip_id, user_id)
    target_day = next((d for d in trip.days if d.day_number == day_number), None)
    if target_day is None:
        raise HTTPException(status_code=404, detail="Day not found")

    acts = sorted(target_day.activities, key=lambda a: a.sort_order)
    if len(acts) <= 2:
        return RouteOptimizeResponse(
            trip_id=str(trip.id),
            day_number=day_number,
            ordered_activity_ids=[str(a.id) for a in acts],
            distance_before_km=0.0,
            distance_after_km=0.0,
            saved_km=0.0,
            new_version=trip.version,
        )

    place_uuids = {a.place_id for a in acts if a.place_id is not None}
    coords: dict[UUID, tuple[float, float]] = {}
    if place_uuids:
        geom = cast(Place.location, Place.location.type)
        rows = (
            await db.execute(
                select(
                    Place.id,
                    ST_Y(func.ST_GeomFromWKB(func.ST_AsBinary(geom))).label("lat"),
                    ST_X(func.ST_GeomFromWKB(func.ST_AsBinary(geom))).label("lng"),
                ).where(Place.id.in_(place_uuids))
            )
        ).all()
        for pid, lat, lng in rows:
            coords[pid] = (float(lat), float(lng))

    def _coord(a: TripActivity) -> tuple[float, float]:
        if a.place_id and a.place_id in coords:
            return coords[a.place_id]
        return (11.9404, 108.4449)

    def _path_len(seq: list[TripActivity]) -> float:
        total = 0.0
        for i in range(len(seq) - 1):
            c1, c2 = _coord(seq[i]), _coord(seq[i + 1])
            total += _haversine_km(c1[0], c1[1], c2[0], c2[1])
        return total

    before_km = _path_len(acts)
    remaining = list(acts[1:])
    optimized = [acts[0]]
    while remaining:
        last_c = _coord(optimized[-1])
        nxt = min(
            remaining,
            key=lambda item: _haversine_km(last_c[0], last_c[1], *_coord(item)),
        )
        optimized.append(nxt)
        remaining.remove(nxt)
    after_km = _path_len(optimized)

    for idx, act in enumerate(optimized):
        act.sort_order = idx
    trip.version += 1
    await db.commit()

    return RouteOptimizeResponse(
        trip_id=str(trip.id),
        day_number=day_number,
        ordered_activity_ids=[str(a.id) for a in optimized],
        distance_before_km=round(before_km, 2),
        distance_after_km=round(after_km, 2),
        saved_km=round(max(0.0, before_km - after_km), 2),
        new_version=trip.version,
    )


@router.post("/{trip_id}/ai-chat", response_model=TripAIChatResponse)
async def ai_chat_copilot(
    trip_id: str,
    payload: TripAIChatRequest,
    user_id: str = Depends(get_current_user_id),
    settings: Settings = Depends(get_settings),
    db: AsyncSession = Depends(get_db),
) -> TripAIChatResponse:
    trip = await _load_owned_trip(db, trip_id, user_id)
    msg_lower = payload.message.lower()
    is_vi = payload.locale.lower().startswith("vi")
    day_num = payload.day_number or 1
    target_day = next((d for d in trip.days if d.day_number == day_num), trip.days[0])

    # Intent 1: Route optimization
    if any(k in msg_lower for k in ("tối ưu", "ngắn nhất", "vòng vèo", "optimize", "route", "order")):
        opt = await optimize_day_route(trip_id, target_day.day_number, user_id=user_id, db=db)
        refreshed = await _serialize_trip(db, await _load_owned_trip(db, trip_id, user_id))
        reply = (
            f"Đã sắp xếp lại lộ trình Ngày {target_day.day_number} "
            f"theo tuyến ngắn nhất (tiết kiệm ~{opt.saved_km} km)."
            if is_vi
            else f"Optimized Day {target_day.day_number} stop order (saved ~{opt.saved_km} km)."
        )
        return TripAIChatResponse(
            trip_id=str(trip.id),
            assistant_reply=reply,
            action_applied="optimize_route",
            new_version=opt.new_version,
            updated_trip=refreshed.model_dump(mode="json"),
        )

    # Intent 2: Add new stop (cafe, food, indoor, dinner, etc.)
    if any(k in msg_lower for k in ("thêm", "add", "gợi ý thêm", "bổ sung")):
        planner = AITripPlannerService(settings=settings, place_provider=HybridPlaceProvider())
        candidate, _, chosen = await planner.suggest_activity_replacement(
            destination_name=trip.destination_name,
            current_title="New Stop",
            current_start_time="19:30" if any(k in msg_lower for k in ("tối", "dinner")) else "15:30",
            instruction=payload.message,
            locale=payload.locale,
            exclude_place_ids=set(),
            db=db,
        )
        next_order = max((a.sort_order for a in target_day.activities), default=-1) + 1
        db.add(
            TripActivity(
                id=uuid4(),
                trip_day_id=target_day.id,
                place_id=chosen.db_id,
                sort_order=next_order,
                start_time=_parse_hhmm(candidate.start_time),
                duration_mins=candidate.duration_mins,
                custom_title=candidate.title,
                category=candidate.category,
                estimated_cost=Decimal(str(candidate.estimated_cost)),
                ai_rationale=candidate.ai_rationale,
                is_verified=True,
            )
        )
        trip.version += 1
        await db.commit()
        refreshed = await _serialize_trip(db, await _load_owned_trip(db, trip_id, user_id))
        reply = (
            f"Đã thêm **{candidate.title}** ({candidate.start_time}) vào Ngày "
            f"{target_day.day_number} theo yêu cầu của bạn."
            if is_vi
            else f"Added **{candidate.title}** ({candidate.start_time}) to Day {target_day.day_number}."
        )
        return TripAIChatResponse(
            trip_id=str(trip.id),
            assistant_reply=reply,
            action_applied="add_activity",
            new_version=trip.version,
            updated_trip=refreshed.model_dump(mode="json"),
        )

    # Intent 3: Rainy day / budget / swap activity
    if target_day.activities:
        acts = sorted(target_day.activities, key=lambda a: a.sort_order)
        target_act = acts[-1]
        if any(k in msg_lower for k in ("mưa", "trong nhà", "rain", "indoor")):
            outdoor = next((a for a in acts if a.category in ("nature", "sightseeing")), acts[0])
            target_act = outdoor

        edit_res = await ai_edit_activity(
            trip_id=trip_id,
            payload=ActivityAIEditRequest(
                activity_id=str(target_act.id),
                instruction=payload.message,
                locale=payload.locale,
            ),
            user_id=user_id,
            settings=settings,
            db=db,
        )
        refreshed = await _serialize_trip(db, await _load_owned_trip(db, trip_id, user_id))
        reply = (
            f"Đã cập nhật Ngày {target_day.day_number}: đổi sang "
            f'**{edit_res.updated_activity.title}** theo yêu cầu "{payload.message}".'
            if is_vi
            else f"Updated Day {target_day.day_number}: swapped to "
            f"**{edit_res.updated_activity.title}**."
        )
        return TripAIChatResponse(
            trip_id=str(trip.id),
            assistant_reply=reply,
            action_applied="swap_activity",
            new_version=edit_res.new_version,
            updated_trip=refreshed.model_dump(mode="json"),
        )

    refreshed = await _serialize_trip(db, trip)
    return TripAIChatResponse(
        trip_id=str(trip.id),
        assistant_reply=(
            "Mình đã ghi nhận yêu cầu. Bạn có thể bảo mình thêm điểm dừng, "
            "đổi sang điểm trong nhà khi mưa, hoặc tối ưu cung đường!"
            if is_vi
            else "Got it! Ask me to add a stop, swap for indoor rainy-day spots, or optimize your route."
        ),
        action_applied="advice",
        new_version=trip.version,
        updated_trip=refreshed.model_dump(mode="json"),
    )


@router.post("/{trip_id}/ai-edit", response_model=ActivityAIEditResponse)
async def ai_edit_activity(
    trip_id: str,
    payload: ActivityAIEditRequest,
    user_id: str = Depends(get_current_user_id),
    settings: Settings = Depends(get_settings),
    db: AsyncSession = Depends(get_db),
) -> ActivityAIEditResponse:
    try:
        activity_uuid = UUID(payload.activity_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid UUID") from exc

    trip = await _load_owned_trip(db, trip_id, user_id)

    target_activity: TripActivity | None = None
    existing_place_db_ids: set[UUID] = set()
    for day in trip.days:
        for act in day.activities:
            if act.place_id is not None:
                existing_place_db_ids.add(act.place_id)
            if act.id == activity_uuid:
                target_activity = act

    if target_activity is None:
        raise HTTPException(status_code=404, detail="Activity not found in trip")

    exclude_ext_ids: set[str] = set()
    current_ext_id: str | None = None
    if existing_place_db_ids:
        id_rows = (
            await db.execute(
                select(Place.id, Place.external_place_id).where(Place.id.in_(existing_place_db_ids))
            )
        ).all()
        for pid, ext_id in id_rows:
            exclude_ext_ids.add(ext_id)
            if pid == target_activity.place_id:
                current_ext_id = ext_id

    planner = AITripPlannerService(settings=settings, place_provider=HybridPlaceProvider())
    start_str = target_activity.start_time.strftime("%H:%M") if target_activity.start_time else "09:00"
    updated, model_used, chosen_place = await planner.suggest_activity_replacement(
        destination_name=trip.destination_name,
        current_title=target_activity.custom_title,
        current_start_time=start_str,
        instruction=payload.instruction,
        locale=payload.locale,
        exclude_place_ids=exclude_ext_ids,
        current_place_id=current_ext_id,
        db=db,
    )
    updated.activity_id = str(target_activity.id)

    target_activity.place_id = chosen_place.db_id
    target_activity.custom_title = updated.title
    target_activity.category = updated.category
    target_activity.estimated_cost = Decimal(str(updated.estimated_cost))
    target_activity.ai_rationale = updated.ai_rationale
    target_activity.is_verified = True
    trip.version += 1

    db.add(
        AIGenerationLog(
            id=uuid4(),
            user_id=UUID(user_id),
            trip_id=trip.id,
            action_type="ai_edit",
            prompt_version=PROMPT_VERSION,
            model_name=model_used,
            input_tokens=0,
            output_tokens=0,
            latency_ms=120,
            estimated_cost_usd=Decimal("0"),
            status="success",
        )
    )
    await db.commit()

    return ActivityAIEditResponse(
        trip_id=str(trip.id),
        new_version=trip.version,
        updated_activity=updated,
        model_used=model_used,
    )


@router.post("/{trip_id}/sync", response_model=TripSyncResponse)
async def sync_offline_mutations(
    trip_id: str,
    payload: TripSyncRequest,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> TripSyncResponse:
    try:
        trip = await _load_owned_trip(db, trip_id, user_id)
    except HTTPException:
        # Allow starter/local-only trips to acknowledge cleanly without crashing sync worker
        return TripSyncResponse(
            trip_id=trip_id,
            new_version=payload.base_version + 1,
            accepted_count=len(payload.mutations),
        )

    accepted = 0
    for mut in payload.mutations:
        if mut.operation == "delete_activity":
            try:
                aid = UUID(mut.activity_id)
            except ValueError:
                continue
            for day in trip.days:
                for act in day.activities:
                    if act.id == aid:
                        await db.delete(act)
                        accepted += 1
        elif mut.operation == "reorder_day":
            raw_ids = mut.payload.get("activity_ids")
            day_num = int(str(mut.payload.get("day_number", 1)))
            if isinstance(raw_ids, list):
                target_day = next((d for d in trip.days if d.day_number == day_num), None)
                if target_day is not None:
                    order_map = {str(x): i for i, x in enumerate(raw_ids)}
                    for act in target_day.activities:
                        if str(act.id) in order_map:
                            act.sort_order = order_map[str(act.id)]
                    accepted += 1
        elif mut.operation == "upsert_activity":
            try:
                aid = UUID(mut.activity_id)
            except ValueError:
                continue
            found: TripActivity | None = None
            for day in trip.days:
                for act in day.activities:
                    if act.id == aid:
                        found = act
            if found is not None:
                if "title" in mut.payload:
                    found.custom_title = str(mut.payload["title"])
                if "notes" in mut.payload:
                    found.notes = str(mut.payload["notes"])
                if "estimated_cost" in mut.payload:
                    found.estimated_cost = Decimal(str(mut.payload["estimated_cost"]))
                accepted += 1

    trip.version = max(trip.version, payload.base_version) + 1
    await db.commit()

    return TripSyncResponse(
        trip_id=str(trip.id),
        new_version=trip.version,
        accepted_count=accepted,
    )
