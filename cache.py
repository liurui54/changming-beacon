"""缓存层 - 云上用华为云 Redis；本地无 Redis 时自动内存降级（代码不变，只改 REDIS_URL）"""
import time

try:
    import redis as _redis
except Exception:
    _redis = None


class Cache:
    def __init__(self, url: str = None):
        from config import REDIS_URL
        self._url = REDIS_URL if url is None else url
        self._mem = {}
        self._client = None
        if self._url and _redis:
            try:
                self._client = _redis.from_url(self._url, decode_responses=True)
                self._client.ping()
                self.backend = "redis"
            except Exception:
                self._client = None
                self.backend = "memory(fallback:redis-unavailable)"
        else:
            self.backend = "memory"

    def set(self, key: str, value: str, ttl: int = None):
        if self._client:
            try:
                self._client.set(key, value, ex=ttl)
                return
            except Exception:
                pass
        self._mem[key] = (value, None if ttl is None else time.time() + ttl)

    def get(self, key: str):
        if self._client:
            try:
                return self._client.get(key)
            except Exception:
                pass
        item = self._mem.get(key)
        if not item:
            return None
        value, exp = item
        if exp and time.time() > exp:
            self._mem.pop(key, None)
            return None
        return value

    def info(self) -> dict:
        return {"backend": self.backend, "redis_configured": bool(self._url)}