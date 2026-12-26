from fastapi import APIRouter

from app.api.v1 import auth, entitlements, offline_maps, places, trip_hub, trips, weather

api_router = APIRouter()
api_router.include_router(auth.router)
api_router.include_router(trips.router)
api_router.include_router(trip_hub.router)
api_router.include_router(places.router)
api_router.include_router(offline_maps.router)
api_router.include_router(entitlements.router)
api_router.include_router(weather.router)
