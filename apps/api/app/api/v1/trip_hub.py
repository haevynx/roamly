import re
from datetime import date
from decimal import Decimal
from typing import Literal
from uuid import UUID, uuid4

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import get_current_user_id
from app.db.models import Trip, TripBooking, TripExpense, TripPackingItem, UserFavorite
from app.db.session import get_db
from app.schemas.production import (
    BookingCreatePayload,
    BookingItemResponse,
    BookingParsePayload,
    BookingParseResponse,
    CurrencyRatesResponse,
    ExpenseCreatePayload,
    ExpenseItemResponse,
    FavoriteTogglePayload,
    PackingItemCreatePayload,
    PackingItemResponse,
    PackingItemUpdatePayload,
)

router = APIRouter(tags=["Trip Hub"])


async def _require_owned_trip(db: AsyncSession, trip_id: str, user_id: str) -> Trip:
    try:
        tid = UUID(trip_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid trip_id") from exc
    trip = await db.scalar(
        select(Trip).where(
            Trip.id == tid,
            Trip.user_id == UUID(user_id),
            Trip.deleted_at.is_(None),
        )
    )
    if trip is None:
        raise HTTPException(status_code=404, detail="Trip not found")
    return trip


# --- EXPENSES ---
@router.get("/trips/{trip_id}/expenses", response_model=list[ExpenseItemResponse])
async def list_trip_expenses(
    trip_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> list[ExpenseItemResponse]:
    trip = await _require_owned_trip(db, trip_id, user_id)
    rows = (
        await db.scalars(
            select(TripExpense)
            .where(TripExpense.trip_id == trip.id)
            .order_by(TripExpense.expense_date.desc(), TripExpense.created_at.desc())
        )
    ).all()
    return [
        ExpenseItemResponse(
            id=str(r.id),
            trip_id=str(r.trip_id),
            title=r.title,
            category=r.category,
            amount=float(r.amount),
            currency=r.currency.strip(),
            paid_by=r.paid_by,
            split_between=r.split_between,
            per_person_amount=round(float(r.amount) / max(1, r.split_between), 2),
            expense_date=r.expense_date,
            notes=r.notes,
        )
        for r in rows
    ]


@router.post(
    "/trips/{trip_id}/expenses",
    response_model=ExpenseItemResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_trip_expense(
    trip_id: str,
    payload: ExpenseCreatePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> ExpenseItemResponse:
    trip = await _require_owned_trip(db, trip_id, user_id)
    row = TripExpense(
        id=uuid4(),
        trip_id=trip.id,
        user_id=UUID(user_id),
        title=payload.title,
        category=payload.category,
        amount=Decimal(str(payload.amount)),
        currency=payload.currency.upper(),
        paid_by=payload.paid_by,
        split_between=payload.split_between,
        expense_date=payload.expense_date or date.today(),
        notes=payload.notes,
    )
    db.add(row)
    await db.commit()
    return ExpenseItemResponse(
        id=str(row.id),
        trip_id=str(row.trip_id),
        title=row.title,
        category=row.category,
        amount=float(row.amount),
        currency=row.currency.strip(),
        paid_by=row.paid_by,
        split_between=row.split_between,
        per_person_amount=round(float(row.amount) / max(1, row.split_between), 2),
        expense_date=row.expense_date,
        notes=row.notes,
    )


@router.delete("/trips/{trip_id}/expenses/{expense_id}")
async def delete_trip_expense(
    trip_id: str,
    expense_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    trip = await _require_owned_trip(db, trip_id, user_id)
    try:
        eid = UUID(expense_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid expense_id") from exc
    row = await db.scalar(
        select(TripExpense).where(TripExpense.id == eid, TripExpense.trip_id == trip.id)
    )
    if row is None:
        raise HTTPException(status_code=404, detail="Expense not found")
    await db.delete(row)
    await db.commit()
    return {"status": "deleted"}


# --- PACKING CHECKLIST ---
@router.get("/trips/{trip_id}/packing", response_model=list[PackingItemResponse])
async def list_packing_items(
    trip_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> list[PackingItemResponse]:
    trip = await _require_owned_trip(db, trip_id, user_id)
    rows = (
        await db.scalars(
            select(TripPackingItem)
            .where(TripPackingItem.trip_id == trip.id)
            .order_by(TripPackingItem.sort_order.asc(), TripPackingItem.created_at.asc())
        )
    ).all()
    return [
        PackingItemResponse(
            id=str(r.id),
            trip_id=str(r.trip_id),
            title=r.title,
            category=r.category,
            is_packed=r.is_packed,
            is_ai_suggested=r.is_ai_suggested,
        )
        for r in rows
    ]


@router.post(
    "/trips/{trip_id}/packing",
    response_model=PackingItemResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_packing_item(
    trip_id: str,
    payload: PackingItemCreatePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> PackingItemResponse:
    trip = await _require_owned_trip(db, trip_id, user_id)
    row = TripPackingItem(
        id=uuid4(),
        trip_id=trip.id,
        title=payload.title,
        category=payload.category,
        is_packed=False,
        is_ai_suggested=False,
    )
    db.add(row)
    await db.commit()
    return PackingItemResponse(
        id=str(row.id),
        trip_id=str(row.trip_id),
        title=row.title,
        category=row.category,
        is_packed=row.is_packed,
        is_ai_suggested=row.is_ai_suggested,
    )


@router.post("/trips/{trip_id}/packing/generate", response_model=list[PackingItemResponse])
async def generate_smart_packing_list(
    trip_id: str,
    locale: str = Query(default="vi-VN"),
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> list[PackingItemResponse]:
    trip = await _require_owned_trip(db, trip_id, user_id)
    is_vi = locale.lower().startswith("vi")
    dest_lower = trip.destination_name.lower()

    is_mountain = any(k in dest_lower for k in ("đà lạt", "da lat", "sa pa", "sapa", "hà giang"))
    is_beach = any(
        k in dest_lower for k in ("phú quốc", "phu quoc", "nha trang", "đà nẵng", "da nang", "hội an")
    )

    suggestions: list[tuple[str, str]] = [
        ("CCCD / Hộ chiếu & vé điện tử" if is_vi else "ID / Passport & e-tickets", "documents"),
        ("Sạc dự phòng 10.000mAh & cáp" if is_vi else "Power bank & charging cables", "tech"),
        ("Thuốc say xe, đau đầu & băng cá nhân" if is_vi else "Basic meds & band-aids", "health"),
        ("Giày đi bộ êm chân" if is_vi else "Comfortable walking shoes", "clothing"),
    ]
    if is_mountain:
        suggestions.extend(
            [
                ("Áo khoác giữ ấm & khăn choàng" if is_vi else "Warm jacket & scarf", "clothing"),
                (
                    "Ô gấp / áo mưa mỏng (sương & mưa phùn)" if is_vi else "Compact umbrella",
                    "essentials",
                ),
                ("Son dưỡng & kem dưỡng ẩm" if is_vi else "Lip balm & moisturizer", "health"),
            ]
        )
    elif is_beach:
        suggestions.extend(
            [
                (
                    "Kem chống nắng SPF 50+ & kính râm" if is_vi else "SPF 50+ sunscreen & sunglasses",
                    "health",
                ),
                (
                    "Đồ bơi, dép đi biển & khăn nhanh khô" if is_vi else "Swimwear & flip-flops",
                    "clothing",
                ),
                ("Túi chống nước điện thoại" if is_vi else "Waterproof phone pouch", "tech"),
            ]
        )
    else:
        suggestions.extend(
            [
                ("Áo chống nắng & mũ lưỡi trai" if is_vi else "Sun hat & light layer", "clothing"),
                (
                    "Bình nước cá nhân & khăn ướt" if is_vi else "Reusable bottle & wet wipes",
                    "essentials",
                ),
            ]
        )

    existing_titles = {
        t.lower()
        for t in (
            await db.scalars(select(TripPackingItem.title).where(TripPackingItem.trip_id == trip.id))
        ).all()
    }

    for idx, (title, cat) in enumerate(suggestions):
        if title.lower() in existing_titles:
            continue
        db.add(
            TripPackingItem(
                id=uuid4(),
                trip_id=trip.id,
                title=title,
                category=cat,
                is_packed=False,
                is_ai_suggested=True,
                sort_order=idx,
            )
        )
    await db.commit()
    return await list_packing_items(trip_id, user_id=user_id, db=db)


@router.patch("/trips/{trip_id}/packing/{item_id}", response_model=PackingItemResponse)
async def update_packing_item(
    trip_id: str,
    item_id: str,
    payload: PackingItemUpdatePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> PackingItemResponse:
    trip = await _require_owned_trip(db, trip_id, user_id)
    try:
        iid = UUID(item_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid item_id") from exc
    row = await db.scalar(
        select(TripPackingItem).where(TripPackingItem.id == iid, TripPackingItem.trip_id == trip.id)
    )
    if row is None:
        raise HTTPException(status_code=404, detail="Packing item not found")
    if payload.title is not None:
        row.title = payload.title
    if payload.is_packed is not None:
        row.is_packed = payload.is_packed
    await db.commit()
    return PackingItemResponse(
        id=str(row.id),
        trip_id=str(row.trip_id),
        title=row.title,
        category=row.category,
        is_packed=row.is_packed,
        is_ai_suggested=row.is_ai_suggested,
    )


@router.delete("/trips/{trip_id}/packing/{item_id}")
async def delete_packing_item(
    trip_id: str,
    item_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    trip = await _require_owned_trip(db, trip_id, user_id)
    try:
        iid = UUID(item_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid item_id") from exc
    row = await db.scalar(
        select(TripPackingItem).where(TripPackingItem.id == iid, TripPackingItem.trip_id == trip.id)
    )
    if row is None:
        raise HTTPException(status_code=404, detail="Packing item not found")
    await db.delete(row)
    await db.commit()
    return {"status": "deleted"}


# --- BOOKING VAULT ---
@router.get("/trips/{trip_id}/bookings", response_model=list[BookingItemResponse])
async def list_trip_bookings(
    trip_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> list[BookingItemResponse]:
    trip = await _require_owned_trip(db, trip_id, user_id)
    rows = (
        await db.scalars(
            select(TripBooking)
            .where(TripBooking.trip_id == trip.id)
            .order_by(TripBooking.created_at.desc())
        )
    ).all()
    return [
        BookingItemResponse(
            id=str(r.id),
            trip_id=str(r.trip_id),
            booking_type=r.booking_type,
            title=r.title,
            provider_name=r.provider_name,
            confirmation_code=r.confirmation_code,
            start_datetime=r.start_datetime,
            end_datetime=r.end_datetime,
            address=r.address,
            amount=float(r.amount),
            currency=r.currency.strip(),
            notes=r.notes,
        )
        for r in rows
    ]


@router.post(
    "/trips/{trip_id}/bookings",
    response_model=BookingItemResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_trip_booking(
    trip_id: str,
    payload: BookingCreatePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> BookingItemResponse:
    trip = await _require_owned_trip(db, trip_id, user_id)
    row = TripBooking(
        id=uuid4(),
        trip_id=trip.id,
        booking_type=payload.booking_type,
        title=payload.title,
        provider_name=payload.provider_name,
        confirmation_code=payload.confirmation_code,
        start_datetime=payload.start_datetime,
        end_datetime=payload.end_datetime,
        address=payload.address,
        amount=Decimal(str(payload.amount)),
        currency=payload.currency.upper(),
        notes=payload.notes,
    )
    db.add(row)
    await db.commit()
    return BookingItemResponse(
        id=str(row.id),
        trip_id=str(row.trip_id),
        booking_type=row.booking_type,
        title=row.title,
        provider_name=row.provider_name,
        confirmation_code=row.confirmation_code,
        start_datetime=row.start_datetime,
        end_datetime=row.end_datetime,
        address=row.address,
        amount=float(row.amount),
        currency=row.currency.strip(),
        notes=row.notes,
    )


@router.delete("/trips/{trip_id}/bookings/{booking_id}")
async def delete_trip_booking(
    trip_id: str,
    booking_id: str,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    trip = await _require_owned_trip(db, trip_id, user_id)
    try:
        bid = UUID(booking_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="Invalid booking_id") from exc
    row = await db.scalar(
        select(TripBooking).where(TripBooking.id == bid, TripBooking.trip_id == trip.id)
    )
    if row is None:
        raise HTTPException(status_code=404, detail="Booking not found")
    await db.delete(row)
    await db.commit()
    return {"status": "deleted"}


@router.post("/trips/{trip_id}/bookings/parse", response_model=BookingParseResponse)
async def parse_booking_text(
    trip_id: str,
    payload: BookingParsePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> BookingParseResponse:
    """Smart extractor turning pasted flight/hotel confirmation SMS or email into a Booking."""
    await _require_owned_trip(db, trip_id, user_id)
    raw = payload.raw_text.strip()
    lower = raw.lower()

    booking_type: Literal["flight", "hotel", "activity", "transport"] = "hotel"
    if any(
        k in lower for k in ("vietnam airlines", "vietjet", "bamboo", "flight", "bay", "vn", "vj", "pnr")
    ):
        booking_type = "flight"
    elif any(k in lower for k in ("xe", "limousine", "tàu", "train", "bus", "grab")):
        booking_type = "transport"
    elif any(k in lower for k in ("vé", "ticket", "cáp treo", "sun world", "vinwonders", "tour")):
        booking_type = "activity"

    code_match = re.search(
        r"(?:pnr|code|mã|booking|ref)[:\s#-]*([A-Z0-9]{5,10})",
        raw,
        flags=re.IGNORECASE,
    )
    confirmation_code = code_match.group(1).upper() if code_match else None

    dt_match = re.search(
        r"(\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?(?:\s+\d{1,2}:\d{2})?)",
        raw,
    )
    start_dt = dt_match.group(1) if dt_match else None

    amount = 0.0
    vnd_match = re.search(r"(\d{1,3}(?:[.,]\d{3})+)\s*(?:đ|d|vnd)?", raw, flags=re.IGNORECASE)
    if vnd_match:
        cleaned = vnd_match.group(1).replace(".", "").replace(",", "")
        amount = float(cleaned) if cleaned.isdigit() else 0.0

    first_line = raw.splitlines()[0].strip()[:90]
    flight_match = re.search(r"\b(VN|VJ|QH|BL)\s?\d{2,4}\b", raw, flags=re.IGNORECASE)
    if booking_type == "flight" and flight_match:
        title = f"Chuyến bay {flight_match.group(0).upper()}"
    else:
        title = first_line or "Đặt chỗ du lịch"

    return BookingParseResponse(
        booking_type=booking_type,
        title=title,
        confirmation_code=confirmation_code,
        start_datetime=start_dt,
        amount=amount,
        currency="VND",
        confidence=0.92 if confirmation_code else 0.78,
    )


@router.get("/currency/rates", response_model=CurrencyRatesResponse)
async def get_currency_rates() -> CurrencyRatesResponse:
    """Returns exchange rates relative to 1 VND (live with deterministic offline fallback)."""
    fallback = {
        "VND": 1.0,
        "USD": 1 / 25400.0,
        "EUR": 1 / 27300.0,
        "JPY": 1 / 165.0,
        "THB": 1 / 735.0,
        "KRW": 1 / 18.2,
    }
    try:
        async with httpx.AsyncClient(timeout=4.0) as client:
            resp = await client.get("https://open.er-api.com/v6/latest/VND")
            if resp.status_code == 200:
                data = resp.json().get("rates", {})
                if "USD" in data:
                    return CurrencyRatesResponse(
                        base="VND",
                        rates={
                            k: float(data.get(k, fallback[k]))
                            for k in ("VND", "USD", "EUR", "JPY", "THB", "KRW")
                        },
                        source="open-er-api",
                    )
    except Exception:
        pass
    return CurrencyRatesResponse(base="VND", rates=fallback, source="cached-fallback")


# --- FAVORITES ---
@router.get("/favorites")
async def list_favorites(
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> list[dict[str, str]]:
    rows = (await db.scalars(select(UserFavorite).where(UserFavorite.user_id == UUID(user_id)))).all()
    return [{"item_type": r.item_type, "item_id": r.item_id} for r in rows]


@router.post("/favorites/toggle")
async def toggle_favorite(
    payload: FavoriteTogglePayload,
    user_id: str = Depends(get_current_user_id),
    db: AsyncSession = Depends(get_db),
) -> dict[str, object]:
    uid = UUID(user_id)
    existing = await db.scalar(
        select(UserFavorite).where(
            UserFavorite.user_id == uid,
            UserFavorite.item_type == payload.item_type,
            UserFavorite.item_id == payload.item_id,
        )
    )
    if existing is not None:
        await db.delete(existing)
        await db.commit()
        return {"favorited": False, "item_id": payload.item_id}

    db.add(UserFavorite(user_id=uid, item_type=payload.item_type, item_id=payload.item_id))
    await db.commit()
    return {"favorited": True, "item_id": payload.item_id}
