from redis.asyncio import Redis

from app.core.config import get_settings

_redis_client: Redis | None = None


def get_redis() -> Redis:
    global _redis_client
    if _redis_client is None:
        settings = get_settings()
        _redis_client = Redis.from_url(settings.redis_url, decode_responses=True)
    return _redis_client


async def close_redis() -> None:
    global _redis_client
    if _redis_client is not None:
        await _redis_client.aclose()
        _redis_client = None


async def acquire_idempotency_lock(key: str, ttl_seconds: int = 120) -> bool:
    """Prevent duplicate AI trip generations from double-taps or network retries."""
    client = get_redis()
    result = await client.set(f"idempotency:{key}", "1", ex=ttl_seconds, nx=True)
    return bool(result)
