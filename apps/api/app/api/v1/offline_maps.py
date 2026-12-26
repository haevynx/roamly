from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import Settings, get_settings
from app.db.models import OfflineMapPack
from app.db.session import get_db
from app.schemas.trip import OfflineMapPackResponse

router = APIRouter(prefix="/offline-maps", tags=["Offline Maps"])


@router.get("/packs", response_model=list[OfflineMapPackResponse])
async def list_offline_map_packs(
    settings: Settings = Depends(get_settings),
    db: AsyncSession = Depends(get_db),
) -> list[OfflineMapPackResponse]:
    base = settings.pmtiles_cdn_base_url.rstrip("/")
    try:
        packs = (await db.scalars(select(OfflineMapPack).order_by(OfflineMapPack.city_name))).all()
        if packs:
            return [
                OfflineMapPackResponse(
                    pack_id=p.pack_id,
                    city_name=p.city_name,
                    country_code=p.country_code,
                    bbox=list(p.bbox) if isinstance(p.bbox, list) else [108.35, 11.85, 108.55, 12.02],
                    download_url=f"{base}/{p.pmtiles_r2_key}",
                    size_bytes=p.size_bytes,
                    version=p.version,
                    requires_pro=p.pack_id != "da-lat",
                )
                for p in packs
            ]
    except Exception:
        pass

    return [
        OfflineMapPackResponse(
            pack_id="da-lat",
            city_name="Đà Lạt",
            country_code="VN",
            bbox=[108.35, 11.85, 108.55, 12.02],
            download_url=f"{base}/vn/da-lat-v1.pmtiles",
            size_bytes=16_400_000,
            version="2026.12",
            requires_pro=False,
        ),
    ]
