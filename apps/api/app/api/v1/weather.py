from datetime import date, timedelta

import httpx
from fastapi import APIRouter, Query

from app.schemas.production import DailyWeatherItem, WeatherForecastResponse

router = APIRouter(prefix="/weather", tags=["Weather"])

_WMO_LABELS: dict[int, tuple[str, str]] = {
    0: ("Trời quang", "Clear sky"),
    1: ("Ít mây", "Mainly clear"),
    2: ("Mây rải rác", "Partly cloudy"),
    3: ("Nhiều mây", "Overcast"),
    45: ("Sương mù", "Foggy"),
    51: ("Mưa phùn nhẹ", "Light drizzle"),
    61: ("Mưa nhẹ", "Light rain"),
    63: ("Mưa vừa", "Moderate rain"),
    65: ("Mưa to", "Heavy rain"),
    80: ("Mưa rào", "Rain showers"),
    95: ("Giông bão", "Thunderstorm"),
}


def _describe_wmo(code: int) -> tuple[str, str]:
    if code in _WMO_LABELS:
        return _WMO_LABELS[code]
    if code < 40:
        return ("Nhiều mây", "Cloudy")
    if code < 70:
        return ("Có mưa", "Rainy")
    if code < 90:
        return ("Mưa rào", "Showers")
    return ("Có giông", "Stormy")


@router.get("", response_model=WeatherForecastResponse)
async def get_daily_weather(
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
    days: int = Query(default=5, ge=1, le=7),
) -> WeatherForecastResponse:
    url = (
        "https://api.open-meteo.com/v1/forecast"
        f"?latitude={lat:.4f}&longitude={lng:.4f}"
        "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
        f"&forecast_days={days}&timezone=auto"
    )
    try:
        async with httpx.AsyncClient(timeout=4.5) as client:
            resp = await client.get(url)
            resp.raise_for_status()
            data = resp.json()
            daily = data.get("daily", {})
            dates = daily.get("time", [])
            codes = daily.get("weather_code", [])
            tmax = daily.get("temperature_2m_max", [])
            tmin = daily.get("temperature_2m_min", [])
            probs = daily.get("precipitation_probability_max", [])

            items: list[DailyWeatherItem] = []
            for i in range(min(len(dates), days)):
                code = int(codes[i]) if i < len(codes) and codes[i] is not None else 1
                vi_lbl, en_lbl = _describe_wmo(code)
                items.append(
                    DailyWeatherItem(
                        forecast_date=date.fromisoformat(str(dates[i])),
                        weather_code=code,
                        condition_label_vi=vi_lbl,
                        condition_label_en=en_lbl,
                        temp_min_c=round(float(tmin[i]), 1) if i < len(tmin) else 22.0,
                        temp_max_c=round(float(tmax[i]), 1) if i < len(tmax) else 29.0,
                        precipitation_prob=int(probs[i])
                        if i < len(probs) and probs[i] is not None
                        else 15,
                    )
                )
            if items:
                return WeatherForecastResponse(
                    latitude=lat, longitude=lng, days=items, source="open-meteo"
                )
    except Exception:
        pass

    # Deterministic climate fallback if offline / Open-Meteo unreachable
    today = date.today()
    is_highland = 11.5 <= lat <= 12.2 and 108.0 <= lng <= 108.8
    fallback_items = [
        DailyWeatherItem(
            forecast_date=today + timedelta(days=i),
            weather_code=2 if i % 2 == 0 else 1,
            condition_label_vi="Mát dịu · Ít mây" if is_highland else "Nắng nhẹ",
            condition_label_en="Cool & partly cloudy" if is_highland else "Partly sunny",
            temp_min_c=15.0 if is_highland else 25.0,
            temp_max_c=23.0 if is_highland else 31.0,
            precipitation_prob=20,
        )
        for i in range(days)
    ]
    return WeatherForecastResponse(
        latitude=lat, longitude=lng, days=fallback_items, source="climate-fallback"
    )
