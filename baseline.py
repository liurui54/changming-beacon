"""自学习动态基线 - 按工况分箱学习每个参数的正常带(P5~P95)，在线滚动更新"""
from collections import defaultdict, deque

import numpy as np

from config import (
    BASELINE_WINDOW, BASELINE_MIN_SAMPLES, BASELINE_P_LO, BASELINE_P_HI, LOAD_BIN_EDGES,
)


def bin_of(load_value: float) -> int:
    """按工况电流值定位到分箱"""
    for i in range(len(LOAD_BIN_EDGES) - 1):
        if LOAD_BIN_EDGES[i] <= load_value < LOAD_BIN_EDGES[i + 1]:
            return i
    return len(LOAD_BIN_EDGES) - 2


class DynamicBaseline:
    """为每个(设备,参数,工况箱)维护滑动窗口，实时学习正常带"""

    def __init__(self):
        self._win = defaultdict(lambda: deque(maxlen=BASELINE_WINDOW))
        self._global = defaultdict(lambda: deque(maxlen=BASELINE_WINDOW))

    def update(self, device_id: str, param: str, value: float, load_current: float):
        b = bin_of(load_current)
        win = self._win[(device_id, param, b)]
        # 基线只学"正常样本"：明显越出带边界(1.5倍带宽)的离群值不纳入，
        # 防止缓慢劣化被吸收成"新正常"，从而保证健康度能反映劣化
        if len(win) >= BASELINE_MIN_SAMPLES:
            arr = np.fromiter(win, dtype=float)
            lo = float(np.percentile(arr, BASELINE_P_LO))
            hi = float(np.percentile(arr, BASELINE_P_HI))
            half = max((hi - lo) / 2, 1e-6)
            if value > hi + 1.5 * half or value < lo - 1.5 * half:
                return
        win.append(value)
        self._global[(device_id, param)].append(value)

    def bounds(self, device_id: str, param: str, load_current: float):
        """返回当前工况下的正常带 (lo, hi)；样本不足回退全局带"""
        b = bin_of(load_current)
        win = self._win[(device_id, param, b)]
        if len(win) < BASELINE_MIN_SAMPLES:
            win = self._global[(device_id, param)]
        if len(win) < 5:
            return None
        arr = np.fromiter(win, dtype=float)
        lo = float(np.percentile(arr, BASELINE_P_LO))
        hi = float(np.percentile(arr, BASELINE_P_HI))
        return lo, hi

    def load_divisions(self, device_id: str, param: str):
        """返回有样本的工况箱(用于展示)"""
        return sorted({key[2] for key in self._win if key[0] == device_id and key[1] == param})