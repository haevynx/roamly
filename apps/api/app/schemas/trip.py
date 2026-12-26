from datetime import date
from typing import Literal

from pydantic import BaseModel, Field


class TripGenerateRequest(BaseModel):
    destination_name: str = Field(..., min_length=2, max_length=120)
    destination_country_code: str = Field(default="VN", min_length=2, max_length=2)
    start_date: date
    days: int = Field(..., ge=1, le=14)
    budget_amount: float = Field(..., gt=0)
    budget_currency: str = Field(default="VND", min_length=3, max_length=3)
    travelers_count: int = Field(default=2, ge=1, le=20)
    pace: Literal["relaxed", "balanced", "packed"] = "balanced"
    interests: list[str] = Field(default_factory=lambda: ["food", "culture", "nature"])
    locale: str = Field(default="vi-VN", max_length=16)
    notes: str | None = Field(default=None, max_length=300)


class GeneratedActivity(BaseModel):
    activity_id: str | None = None
    place_id: str | None = None
    title: str
    category: Literal["food", "cafe", "sightseeing", "nature", "culture", "shopping", "stay"]
    start_time: str = Field(..., pattern=r"^\d{2}:\d{2}$")
    duration_mins: int = Field(..., ge=15, le=480)
    estimated_cost: float = Field(..., ge=0)
    latitude: float
    longitude: float
    address: str | None = None
    notes: str | None = None
    ai_rationale: str | None = None
    is_verified: bool = True


class GeneratedDay(BaseModel):
    day_number: int = Field(..., ge=1, le=14)
    theme: str
    summary: str
    activities: list[GeneratedActivity]


class GeneratedTripEnvelope(BaseModel):
    trip_id: str
    title: str
    destination_name: str
    map_pack_id: str | None = None
    start_date: date | None = None
    end_date: date | None = None
    travelers_count: int = 2
    currency: str
    total_estimated_cost: float
    version: int = 1
    days: list[GeneratedDay]


class TripSummaryItem(BaseModel):
    trip_id: str
    title: str
    destination_name: str
    map_pack_id: str | None = None
    start_date: date
    end_date: date
    days_count: int
    travelers_count: int
    budget_amount: float
    currency: str
    version: int


class ActivityAIEditRequest(BaseModel):
    activity_id: str
    instruction: str = Field(..., min_length=2, max_length=300)
    locale: str = Field(default="vi-VN", max_length=16)


class ActivityAIEditResponse(BaseModel):
    trip_id: str
    new_version: int
    updated_activity: GeneratedActivity
    model_used: str


class TripSyncMutation(BaseModel):
    operation: Literal["upsert_activity", "delete_activity", "reorder_day"]
    activity_id: str
    payload: dict[str, object]
    client_updated_at: str


class TripSyncRequest(BaseModel):
    base_version: int = Field(..., ge=1)
    mutations: list[TripSyncMutation]


class TripSyncResponse(BaseModel):
    trip_id: str
    new_version: int
    accepted_count: int


class PlaceAutocompleteItem(BaseModel):
    place_id: str
    name: str
    city_slug: str
    country_code: str
    category: str
    latitude: float
    longitude: float
    address: str | None = None
    is_verified: bool = True


class OfflineMapPackResponse(BaseModel):
    pack_id: str
    city_name: str
    country_code: str
    bbox: list[float]
    download_url: str
    size_bytes: int
    version: str
    requires_pro: bool


class EntitlementResponse(BaseModel):
    plan_tier: Literal["free", "pro"]
    status: str
    trips_used_this_month: int
    trips_limit_this_month: int
    max_days_per_trip: int
    offline_maps_unlocked: bool
