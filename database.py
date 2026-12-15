"""数据存储 - SQLAlchemy 多数据库（本地 SQLite / 云上 RDS MySQL&PostgreSQL），接口兼容旧版"""
import threading
from collections import defaultdict, deque
from typing import List

from sqlalchemy import create_engine, text
from sqlalchemy.pool import StaticPool

from config import PREDICT_WINDOW, DB_URL
from sensors import Sample


def _norm_url(url: str) -> str:
    if not url or url in (":memory:", "memory"):
        return "sqlite://"
    if "://" not in url:
        return "sqlite:///" + url
    return url


class DataStore:
    def __init__(self, db_url: str = None):
        self._url = _norm_url(db_url or DB_URL)
        kwargs, connect_args = {}, {}
        if self._url.startswith("sqlite"):
            connect_args = {"check_same_thread": False}
            if self._url in ("sqlite://", "sqlite:///:memory:"):
                kwargs["poolclass"] = StaticPool
        self._engine = create_engine(self._url, connect_args=connect_args, pool_pre_ping=True, **kwargs)
        self._lock = threading.Lock()
        self._window = defaultdict(lambda: deque(maxlen=PREDICT_WINDOW * 2))
        self._init_schema()

    def _init_schema(self):
        with self._engine.begin() as c:
            c.execute(text(
                "CREATE TABLE IF NOT EXISTS samples ("
                "device_id VARCHAR(64), param VARCHAR(64), value DOUBLE, timestamp DOUBLE)"
            ))
            try:
                c.execute(text("CREATE INDEX idx_dev ON samples(device_id, param)"))
            except Exception:
                pass  # 索引已存在 / 方言不支持 IF NOT EXISTS

    def save(self, samples: List[Sample]):
        if not samples:
            return
        rows = [{"d": s.device_id, "p": s.param, "v": s.value, "t": s.timestamp} for s in samples]
        with self._lock:
            with self._engine.begin() as c:
                c.execute(text("INSERT INTO samples(device_id,param,value,timestamp) "
                               "VALUES(:d,:p,:v,:t)"), rows)
            for s in samples:
                self._window[(s.device_id, s.param)].append((s.timestamp, s.value))

    def history(self, device_id: str, param: str, limit: int = PREDICT_WINDOW) -> List[tuple]:
        with self._lock:
            return list(self._window[(device_id, param)])[-limit:]

    def recent(self, device_id: str, param: str, n: int = 60) -> List[tuple]:
        return self.history(device_id, param, n)

    def all_recent(self, n: int = 60) -> dict:
        result = defaultdict(dict)
        with self._lock:
            for (dev_id, param), win in self._window.items():
                result[dev_id][param] = list(win)[-n:]
        return dict(result)