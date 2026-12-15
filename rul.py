"""剩余寿命预测(RUL) - 基于健康度时序的退化趋势外推到失效线"""
from collections import defaultdict, deque

import numpy as np

from config import HEALTH_FAIL_LINE, RUL_HI_WINDOW


class RULTracker:
    def __init__(self):
        self._hi = defaultdict(lambda: deque(maxlen=RUL_HI_WINDOW))

    def update(self, device_id: str, timestamp: float, hi: float):
        self._hi[device_id].append((timestamp, hi))

    def estimate(self, device_id: str) -> dict:
        dq = self._hi.get(device_id)
        if not dq or len(dq) < 10:
            return {"status": "unknown", "hi": None, "rul_seconds": None, "slope": None}

        xs = np.array([t for t, _ in dq], dtype=float)
        ys = np.array([h for _, h in dq], dtype=float)
        xs = xs - xs[0]
        # EMA 平滑，抑制负载波动造成的 HI 抖动，退化趋势才可靠
        alpha = 0.15
        s = float(ys[0])
        smoothed = []
        for y in ys:
            s = alpha * float(y) + (1 - alpha) * s
            smoothed.append(s)
        ys_s = np.array(smoothed)
        slope, _ = np.polyfit(xs, ys_s, 1)
        cur = float(ys_s[-1])
        slope = float(slope)

        if cur <= HEALTH_FAIL_LINE:
            return {"status": "failed", "hi": round(cur, 1), "rul_seconds": 0, "slope": round(slope, 4)}
        # 健康度仍高 或 趋势不明显 => 稳定，不给 RUL（避免高位抖动乱报）
        if cur >= 95 or slope >= -1e-4:
            return {"status": "stable", "hi": round(cur, 1), "rul_seconds": None, "slope": round(slope, 4)}

        t = (HEALTH_FAIL_LINE - cur) / slope  # slope<0 => t>0
        return {"status": "degrading", "hi": round(cur, 1), "rul_seconds": round(float(t), 0), "slope": round(slope, 4)}