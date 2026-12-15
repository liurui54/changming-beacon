"""趋势预测算法 - 基于历史时序拟合趋势，外推预测何时突破阈值"""
from dataclasses import dataclass
from typing import List, Optional

import numpy as np


@dataclass
class Prediction:
    """单参数预测结果"""
    param: str
    current_value: float
    trend_slope: float          # 单位/秒
    predicted_value: float      # 预测窗口末端值
    will_exceed_warn: bool
    will_exceed_danger: bool
    time_to_warn: Optional[float]   # 距突破警告阈值秒数(None=不会)
    time_to_danger: Optional[float] # 距突破危险阈值秒数
    confidence: float           # 拟合R²
    t_stat: float = 0.0         # 斜率 t 统计量（趋势显著性）


def _linear_fit(xs: np.ndarray, ys: np.ndarray):
    """最小二乘线性拟合 y = a*x + b，返回 (slope, intercept, r², t统计量)"""
    if len(xs) < 2:
        return 0.0, float(ys[-1]) if len(ys) else 0.0, 0.0, 0.0
    slope, intercept = np.polyfit(xs, ys, 1)
    y_pred = slope * xs + intercept
    ss_res = np.sum((ys - y_pred) ** 2)
    ss_tot = np.sum((ys - np.mean(ys)) ** 2)
    r2 = 1 - ss_res / ss_tot if ss_tot > 1e-9 else 1.0
    dof = max(1, len(xs) - 2)
    sxx = float(np.sum((xs - np.mean(xs)) ** 2))
    se = float(np.sqrt((ss_res / dof) / sxx)) if sxx > 1e-12 else float("inf")
    t = float(slope / se) if se > 1e-12 else 0.0
    return float(slope), float(intercept), float(r2), t


def _time_to_threshold(current: float, slope: float, threshold: float, direction: str) -> Optional[float]:
    """计算到达阈值所需秒数。slope方向与阈值方向一致才有意义"""
    if abs(slope) < 1e-9:
        return None
    t = (threshold - current) / slope
    if t <= 0:
        return 0.0  # 已超阈值
    return t


def predict_param(
    param: str,
    history: List[tuple],   # [(timestamp, value), ...]
    current_value: float,
    warn_threshold: float,
    danger_threshold: float,
    direction: str,
    horizon: float,
) -> Prediction:
    """对单个参数做趋势预测"""
    if len(history) < 3:
        return Prediction(param, current_value, 0.0, current_value,
                          False, False, None, None, 0.0, 0.0)

    xs = np.array([h[0] - history[0][0] for h in history])
    ys = np.array([h[1] for h in history])
    slope, intercept, r2, t_stat = _linear_fit(xs, ys)

    t_now = history[-1][0] - history[0][0]
    predicted_value = slope * (t_now + horizon) + intercept

    ttw = _time_to_threshold(current_value, slope, warn_threshold, direction)
    ttd = _time_to_threshold(current_value, slope, danger_threshold, direction)

    will_warn = ttw is not None and 0 < ttw <= horizon
    will_danger = ttd is not None and 0 < ttd <= horizon

    return Prediction(
        param=param,
        current_value=current_value,
        trend_slope=slope,
        predicted_value=round(predicted_value, 3),
        will_exceed_warn=will_warn,
        will_exceed_danger=will_danger,
        time_to_warn=round(ttw, 1) if ttw is not None else None,
        time_to_danger=round(ttd, 1) if ttd is not None else None,
        confidence=round(r2, 3),
        t_stat=round(t_stat, 2),
    )
