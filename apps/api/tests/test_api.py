import json

import httpx
import pytest

from app.main import app
from app.services.billing.entitlements import build_entitlement, can_generate_trip
from app.services.geo.place_provider import resolve_city_slug


@pytest.mark.asyncio
async def test_health_live() -> None:
    async with httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app), base_url="http://test"
    ) as client:
        response = await client.get("/health/live")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_vietnamese_city_slug_normalization() -> None:
    assert resolve_city_slug("Đà Lạt") == "da-lat"
    assert resolve_city_slug("Phú Quốc") == "phu-quoc"
    assert resolve_city_slug("Sài Gòn") == "ho-chi-minh"
    assert resolve_city_slug("Ninh Bình") == "ninh-binh"


@pytest.mark.asyncio
async def test_autocomplete_postgis_vn_places() -> None:
    async with httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app), base_url="http://test"
    ) as client:
        response = await client.get("/v1/places/autocomplete", params={"q": "Phú Quốc"})
    assert response.status_code == 200
    items = response.json()
    assert len(items) >= 4
    assert items[0]["city_slug"] == "phu-quoc"
    assert items[0]["is_verified"] is True


@pytest.mark.asyncio
async def test_offline_map_packs() -> None:
    async with httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app), base_url="http://test"
    ) as client:
        response = await client.get("/v1/offline-maps/packs")
    assert response.status_code == 200
    packs = response.json()
    assert len(packs) >= 5
    assert any(p["pack_id"] == "da-lat" for p in packs)


def test_entitlement_quota_rules() -> None:
    free = build_entitlement("free", trips_used_this_month=2)
    allowed, reason = can_generate_trip(free, requested_days=3)
    assert allowed is False
    assert reason == "MONTHLY_QUOTA_EXCEEDED"

    free_ok = build_entitlement("free", trips_used_this_month=0)
    allowed_days, reason_days = can_generate_trip(free_ok, requested_days=7)
    assert allowed_days is False
    assert reason_days == "TRIP_DAYS_LIMIT_EXCEEDED"

    pro = build_entitlement("pro", trips_used_this_month=5)
    assert pro.offline_maps_unlocked is True
    assert can_generate_trip(pro, requested_days=10) == (True, None)


@pytest.mark.asyncio
async def test_trip_generate_persist_detail_and_ai_edit() -> None:
    async with httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app), base_url="http://test"
    ) as client:
        response = await client.post(
            "/v1/trips/generate",
            headers={"Idempotency-Key": "test-key-e2e-001"},
            json={
                "destination_name": "Đà Lạt",
                "destination_country_code": "VN",
                "start_date": "2026-12-20",
                "days": 2,
                "budget_amount": 3500000,
                "budget_currency": "VND",
                "travelers_count": 2,
                "pace": "balanced",
                "interests": ["food", "cafe", "nature"],
                "locale": "vi-VN",
            },
        )
        assert response.status_code == 200
        body = response.text
        assert "event: trip_started" in body
        assert "event: day_ready" in body
        assert "event: trip_completed" in body

        trip_id = ""
        first_activity_id = ""
        for frame in body.strip().split("\n\n"):
            lines = frame.split("\n")
            ev = lines[0].replace("event:", "").strip()
            data = json.loads(lines[1].replace("data:", "").strip())
            if ev == "trip_started":
                trip_id = data["trip_id"]
            elif ev == "day_ready" and not first_activity_id:
                first_activity_id = data["activities"][0]["activity_id"]

        assert trip_id
        assert first_activity_id

        # Verify trip persisted & readable from PostgreSQL + PostGIS
        detail_resp = await client.get(f"/v1/trips/{trip_id}")
        assert detail_resp.status_code == 200
        detail = detail_resp.json()
        assert detail["trip_id"] == trip_id
        assert len(detail["days"]) == 2
        assert detail["days"][0]["activities"][0]["latitude"] > 11.0

        # Verify AI Co-pilot Edit replaces the activity & increments version in PostgreSQL
        edit_resp = await client.post(
            f"/v1/trips/{trip_id}/ai-edit",
            json={
                "activity_id": first_activity_id,
                "instruction": "Đổi sang quán cà phê view đẹp",
                "locale": "vi-VN",
            },
        )
        assert edit_resp.status_code == 200
        edited = edit_resp.json()
        assert edited["new_version"] == 2
        assert edited["updated_activity"]["is_verified"] is True
        assert edited["updated_activity"]["category"] == "cafe"
        assert edited["updated_activity"]["ai_rationale"]

        # Verify list endpoint returns our newly created trip
        list_resp = await client.get("/v1/trips")
        assert list_resp.status_code == 200
        assert any(t["trip_id"] == trip_id for t in list_resp.json())
