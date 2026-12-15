"""健康度评分 - 多参数偏离动态基线的标准化程度，按权重融合成 0~100 分"""
from collections import defaultdict, deque

from config import HEALTH_DECAY


class HealthEngine:
    """把各参数"离正常带中心多远"归一化后加权融合成健康度"""

    def __init__(self):
        self._history = defaultdict(lambda: deque(maxlen=2000))

    def compute(self, device_id: str, values: dict, bounds: dict, specs: dict, sustained=None):
        """values: {param: 当前值}; bounds: {param: (lo,hi)}; specs: {param: ParamSpec}
        sustained: 进入“持续越界（冻结）”状态的参数集合；不在其中的参数即使偶发越界也不扣分，
        用来过滤单点噪声毛刺。"""
        weighted_dev = 0.0
        weight_sum = 0.0
        detail = {}
        for p, spec in specs.items():
            v = values.get(p)
            b = bounds.get(p)
            if v is None or b is None:
                continue
            lo, hi = b
            half = max((hi - lo) / 2, 1e-6)
            # 正常带内不扣分；越出上/下边界才按超出幅度扣分
            if sustained is not None and p not in sustained:
                dev = 0.0
            elif lo <= v <= hi:
                dev = 0.0
            elif v > hi:
                dev = (v - hi) / half
            else:
                dev = (lo - v) / half
            detail[p] = round(dev, 2)
            weighted_dev += spec.weight * dev
            weight_sum += spec.weight
        if weight_sum == 0:
            return 100.0, detail
        D = weighted_dev / weight_sum
        score = max(0.0, min(100.0, 100.0 - HEALTH_DECAY * D))
        return round(score, 1), detail

    def record(self, device_id: str, timestamp: float, score: float):
        self._history[device_id].append((timestamp, score))
