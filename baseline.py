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
        """只负责维护滑动窗口。是否需要暂停学习（冻结）由上层按趋势显著性/越界去抖决定，
        这样缓慢劣化不会在冻结期间被窗口吸收成「新正常」。"""
        b = bin_of(load_current)
        self._win[(device_id, param, b)].append(value)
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
