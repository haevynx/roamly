from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.session import get_db
from app.schemas.trip import PlaceAutocompleteItem
from app.services.geo.place_provider import HybridPlaceProvider

router = APIRouter(prefix="/places", tags=["Places"])


@router.get("/autocomplete", response_model=list[PlaceAutocompleteItem])
async def autocomplete_places(
    q: str = Query(..., min_length=1, max_length=100),
    limit: int = Query(default=8, ge=1, le=20),
    db: AsyncSession = Depends(get_db),
) -> list[PlaceAutocompleteItem]:
    provider = HybridPlaceProvider()
    places = await provider.autocomplete(query=q, limit=limit, db=db)
    return [
        PlaceAutocompleteItem(
            place_id=p.place_id,
            name=p.name,
            city_slug=p.city_slug,
            country_code=p.country_code,
            category=p.category,
            latitude=p.latitude,
            longitude=p.longitude,
            address=p.address,
            is_verified=True,
        )
        for p in places
    ]
