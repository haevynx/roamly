import json
from datetime import date

import pytest
from httpx import ASGITransport, AsyncClient

from app.main import app


@pytest.mark.asyncio
async def test_auth_otp_lifecycle_and_profile() -> None:
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        email = "tester.roamly@example.com"
        req = await client.post("/v1/auth/otp/request", json={"email": email})
        assert req.status_code == 200
        dev_code = req.json()["dev_otp_code"]
        assert dev_code and len(dev_code) == 6

        ver = await client.post(
            "/v1/auth/otp/verify",
            json={"email": email, "code": dev_code, "full_name": "Minh Anh"},
        )
        assert ver.status_code == 200
        tokens = ver.json()
        assert tokens["user"]["full_name"] == "Minh Anh"
        headers = {"Authorization": f"Bearer {tokens['access_token']}"}

        upd = await client.patch(
            "/v1/auth/me",
            headers=headers,
            json={"preferred_currency": "USD", "travel_style": {"pace": "relaxed"}},
        )
        assert upd.status_code == 200
        assert upd.json()["preferred_currency"] == "USD"

        refreshed = await client.post(
            "/v1/auth/refresh",
            json={"refresh_token": tokens["refresh_token"]},
        )
        assert refreshed.status_code == 200
        assert "access_token" in refreshed.json()

        deleted = await client.delete("/v1/auth/me", headers=headers)
        assert deleted.status_code == 200
        assert deleted.json()["status"] == "deleted"


@pytest.mark.asyncio
async def test_trip_editor_ai_chat_hub_weather_and_trial() -> None:
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Generate a real trip via SSE
        gen = await client.post(
            "/v1/trips/generate",
            json={
                "destination_name": "Đà Lạt",
                "destination_country_code": "VN",
                "start_date": str(date.today()),
                "days": 2,
                "budget_amount": 3500000,
                "budget_currency": "VND",
                "travelers_count": 2,
                "pace": "balanced",
                "interests": ["food", "nature"],
                "locale": "vi-VN",
            },
        )
        assert gen.status_code == 200
        trip_id: str | None = None
        for line in gen.text.splitlines():
            if line.startswith("data:"):
                payload = json.loads(line[5:].strip())
                if "trip_id" in payload:
                    trip_id = payload["trip_id"]
        assert trip_id is not None

        # 2. Add custom activity + edit + optimize route
        added = await client.post(
            f"/v1/trips/{trip_id}/activities",
            json={
                "day_number": 1,
                "title": "Quán Nướng Ngói Cu Đức",
                "category": "food",
                "start_time": "19:30",
                "duration_mins": 90,
                "estimated_cost": 250000,
                "latitude": 11.9445,
                "longitude": 108.4382,
            },
        )
        assert added.status_code == 201
        act_id = added.json()["activity_id"]

        patched = await client.patch(
            f"/v1/trips/{trip_id}/activities/{act_id}",
            json={"notes": "Đặt bàn trước 1 tiếng", "is_completed": True},
        )
        assert patched.status_code == 200
        assert patched.json()["notes"] == "Đặt bàn trước 1 tiếng"

        opt = await client.post(f"/v1/trips/{trip_id}/days/1/optimize-route")
        assert opt.status_code == 200
        assert len(opt.json()["ordered_activity_ids"]) >= 1

        # 3. Conversational AI Chat Co-pilot
        chat = await client.post(
            f"/v1/trips/{trip_id}/ai-chat",
            json={"message": "Trời mưa đổi sang quán cafe trong nhà", "day_number": 1},
        )
        assert chat.status_code == 200
        assert chat.json()["action_applied"] in {"swap_activity", "add_activity", "optimize_route"}

        # 4. Share trip
        shared = await client.post(f"/v1/trips/{trip_id}/share")
        assert shared.status_code == 200
        assert "https://roamly.app/s/" in shared.json()["share_url"]

        # 5. Trip Hub: Expenses + Smart Packing + Bookings + Favorites
        exp = await client.post(
            f"/v1/trips/{trip_id}/expenses",
            json={
                "title": "Lẩu gà lá é Tao Ngộ",
                "category": "food",
                "amount": 320000,
                "currency": "VND",
                "paid_by": "Aurora",
                "split_between": 2,
            },
        )
        assert exp.status_code == 201
        assert exp.json()["per_person_amount"] == 160000.0

        packing = await client.post(f"/v1/trips/{trip_id}/packing/generate?locale=vi-VN")
        assert packing.status_code == 200
        items = packing.json()
        assert len(items) >= 5
        toggled = await client.patch(
            f"/v1/trips/{trip_id}/packing/{items[0]['id']}",
            json={"is_packed": True},
        )
        assert toggled.status_code == 200
        assert toggled.json()["is_packed"] is True

        booking = await client.post(
            f"/v1/trips/{trip_id}/bookings",
            json={
                "booking_type": "hotel",
                "title": "Ana Mandara Villas Dalat",
                "confirmation_code": "RML-8842",
                "amount": 2400000,
            },
        )
        assert booking.status_code == 201
        assert booking.json()["confirmation_code"] == "RML-8842"

        parsed_booking = await client.post(
            f"/v1/trips/{trip_id}/bookings/parse",
            json={
                "raw_text": (
                    "Vietnam Airlines Flight VN1380 SGN-DLI 2026-12-20 08:30 "
                    "PNR: K9M2QX Total: 1,450,000 VND"
                )
            },
        )
        assert parsed_booking.status_code == 200
        assert parsed_booking.json()["booking_type"] == "flight"
        assert parsed_booking.json()["confirmation_code"] == "K9M2QX"

        fx = await client.get("/v1/currency/rates")
        assert fx.status_code == 200
        assert "USD" in fx.json()["rates"]
        assert "JPY" in fx.json()["rates"]

        meta_patch = await client.patch(
            f"/v1/trips/{trip_id}",
            json={"title": "Đà Lạt Mùa Sương 2N1Đ", "travelers_count": 4},
        )
        assert meta_patch.status_code == 200
        assert meta_patch.json()["title"] == "Đà Lạt Mùa Sương 2N1Đ"

        fav = await client.post(
            "/v1/favorites/toggle",
            json={"item_type": "trip", "item_id": trip_id},
        )
        assert fav.status_code == 200
        assert fav.json()["favorited"] is True

        # 6. Live Weather & Pro Trial
        weather = await client.get("/v1/weather?lat=11.9404&lng=108.4449&days=3")
        assert weather.status_code == 200
        assert len(weather.json()["days"]) == 3

        trial = await client.post("/v1/me/entitlements/start-trial")
        assert trial.status_code == 200
        assert trial.json()["plan_tier"] == "pro"
