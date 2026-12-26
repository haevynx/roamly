from datetime import date
from typing import Any, Literal

from pydantic import BaseModel, EmailStr, Field


# --- Auth & User Profile ---
class OtpRequestPayload(BaseModel):
    email: EmailStr


class OtpRequestResponse(BaseModel):
    status: str = "sent"
    expires_in_seconds: int = 600
    dev_otp_code: str | None = None


class OtpVerifyPayload(BaseModel):
    email: EmailStr
    code: str = Field(..., min_length=6, max_length=6)
    full_name: str | None = Field(default=None, max_length=120)


class OAuthLoginPayload(BaseModel):
    provider: Literal["apple", "google"]
    identity_token: str = Field(..., min_length=4)
    email: EmailStr | None = None
    full_name: str | None = Field(default=None, max_length=120)


class RefreshTokenPayload(BaseModel):
    refresh_token: str = Field(..., min_length=10)


class UserProfileResponse(BaseModel):
    user_id: str
    email: str
    full_name: str | None = None
    auth_provider: str = "email"
    locale: str = "vi-VN"
    preferred_currency: str = "VND"
    travel_style: dict[str, Any] = Field(default_factory=dict)
    plan_tier: Literal["free", "pro"] = "free"


class UserProfileUpdatePayload(BaseModel):
    full_name: str | None = Field(default=None, max_length=120)
    locale: str | None = Field(default=None, max_length=16)
    preferred_currency: str | None = Field(default=None, min_length=3, max_length=3)
    travel_style: dict[str, Any] | None = None


class AuthTokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int = 3600
    user: UserProfileResponse


# --- Itinerary Editor & AI Chat Co-pilot ---
class TripUpdatePayload(BaseModel):
    title: str | None = Field(default=None, min_length=2, max_length=160)
    start_date: date | None = None
    end_date: date | None = None
    budget_amount: float | None = Field(default=None, gt=0)
    travelers_count: int | None = Field(default=None, ge=1, le=20)


class ActivityCreatePayload(BaseModel):
    day_number: int = Field(..., ge=1, le=14)
    place_id: str | None = None
    title: str = Field(..., min_length=1, max_length=180)
    category: Literal["food", "cafe", "sightseeing", "nature", "culture", "shopping", "stay"] = (
        "sightseeing"
    )
    start_time: str = Field(default="10:00", pattern=r"^\d{2}:\d{2}$")
    duration_mins: int = Field(default=90, ge=15, le=480)
    estimated_cost: float = Field(default=0, ge=0)
    latitude: float = 11.9404
    longitude: float = 108.4449
    address: str | None = None
    notes: str | None = None


class ActivityUpdatePayload(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=180)
    category: Literal["food", "cafe", "sightseeing", "nature", "culture", "shopping", "stay"] | None = (
        None
    )
    start_time: str | None = Field(default=None, pattern=r"^\d{2}:\d{2}$")
    duration_mins: int | None = Field(default=None, ge=15, le=480)
    estimated_cost: float | None = Field(default=None, ge=0)
    notes: str | None = None
    is_completed: bool | None = None
    move_to_day: int | None = Field(default=None, ge=1, le=14)


class DayReorderPayload(BaseModel):
    activity_ids: list[str] = Field(..., min_length=1)


class RouteOptimizeResponse(BaseModel):
    trip_id: str
    day_number: int
    ordered_activity_ids: list[str]
    distance_before_km: float
    distance_after_km: float
    saved_km: float
    new_version: int


class TripAIChatRequest(BaseModel):
    message: str = Field(..., min_length=2, max_length=500)
    day_number: int | None = Field(default=None, ge=1, le=14)
    locale: str = Field(default="vi-VN", max_length=16)


class TripAIChatResponse(BaseModel):
    trip_id: str
    assistant_reply: str
    action_applied: str
    new_version: int
    updated_trip: dict[str, Any] | None = None


class TripShareResponse(BaseModel):
    trip_id: str
    share_slug: str
    share_url: str
    share_text: str


# --- Trip Hub: Expenses, Packing, Bookings, Favorites ---
class ExpenseCreatePayload(BaseModel):
    title: str = Field(..., min_length=1, max_length=160)
    category: Literal["food", "stay", "transport", "ticket", "shopping", "other"] = "food"
    amount: float = Field(..., gt=0)
    currency: str = Field(default="VND", min_length=3, max_length=3)
    paid_by: str = Field(default="Me", max_length=80)
    split_between: int = Field(default=1, ge=1, le=20)
    expense_date: date | None = None
    notes: str | None = None


class ExpenseItemResponse(BaseModel):
    id: str
    trip_id: str
    title: str
    category: str
    amount: float
    currency: str
    paid_by: str
    split_between: int
    per_person_amount: float
    expense_date: date
    notes: str | None = None


class PackingItemCreatePayload(BaseModel):
    title: str = Field(..., min_length=1, max_length=160)
    category: Literal["clothing", "documents", "tech", "health", "essentials"] = "essentials"


class PackingItemUpdatePayload(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=160)
    is_packed: bool | None = None


class PackingItemResponse(BaseModel):
    id: str
    trip_id: str
    title: str
    category: str
    is_packed: bool
    is_ai_suggested: bool


class BookingCreatePayload(BaseModel):
    booking_type: Literal["flight", "hotel", "activity", "transport"] = "hotel"
    title: str = Field(..., min_length=1, max_length=180)
    provider_name: str | None = Field(default=None, max_length=120)
    confirmation_code: str | None = Field(default=None, max_length=80)
    start_datetime: str | None = Field(default=None, max_length=40)
    end_datetime: str | None = Field(default=None, max_length=40)
    address: str | None = None
    amount: float = Field(default=0, ge=0)
    currency: str = Field(default="VND", min_length=3, max_length=3)
    notes: str | None = None


class BookingItemResponse(BaseModel):
    id: str
    trip_id: str
    booking_type: str
    title: str
    provider_name: str | None = None
    confirmation_code: str | None = None
    start_datetime: str | None = None
    end_datetime: str | None = None
    address: str | None = None
    amount: float
    currency: str
    notes: str | None = None


class BookingParsePayload(BaseModel):
    raw_text: str = Field(..., min_length=5, max_length=2000)


class BookingParseResponse(BaseModel):
    booking_type: Literal["flight", "hotel", "activity", "transport"]
    title: str
    provider_name: str | None = None
    confirmation_code: str | None = None
    start_datetime: str | None = None
    amount: float = 0
    currency: str = "VND"
    confidence: float = 0.85


class CurrencyRatesResponse(BaseModel):
    base: str = "VND"
    rates: dict[str, float]
    source: str = "frankfurter"


class FavoriteTogglePayload(BaseModel):
    item_type: Literal["trip", "place"] = "trip"
    item_id: str = Field(..., min_length=1, max_length=128)


# --- Weather ---
class DailyWeatherItem(BaseModel):
    forecast_date: date
    weather_code: int
    condition_label_vi: str
    condition_label_en: str
    temp_min_c: float
    temp_max_c: float
    precipitation_prob: int


class WeatherForecastResponse(BaseModel):
    latitude: float
    longitude: float
    days: list[DailyWeatherItem]
    source: str = "open-meteo"
