"""Thin async Redis cache used by environment services to respect IQAir limits."""
import json
from typing import Any

import redis.asyncio as redis_async

from app.config import settings

_pool: redis_async.Redis | None = None


def _client() -> redis_async.Redis:
    global _pool
    if _pool is None:
        _pool = redis_async.from_url(settings.redis_url, decode_responses=True)
    return _pool


async def get_json(key: str) -> Any | None:
    raw = await _client().get(key)
    if raw is None:
        return None
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return None


async def set_json(key: str, value: Any, ttl_seconds: int) -> None:
    await _client().set(key, json.dumps(value), ex=ttl_seconds)
