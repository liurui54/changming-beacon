"""告警引擎 - 三重防线：动态基线越界(相对/早期) + 固定阈值(绝对/安全底线) + 趋势预测(提前)"""
import time
from dataclasses import dataclass
from enum import Enum
from typing import Dict, List

from config import DEVICES, PREDICT_HORIZON, EARLY_WARN_LEAD_TIME, TREND_R2, TREND_T
from predictor import predict_param


class AlarmLevel(str, Enum):
    WARN = "warn"                     # 已越出动态正常带 或 超绝对警告线
    DANGER = "danger"                 # 已超绝对危险线
    PREDICT_WARN = "predict_warn"     # 预测将越出动态正常带
    PREDICT_DANGER = "predict_danger" # 预测将超绝对危险线


@dataclass
class Alarm:
    device_id: str
    device_name: str
    param: str
    level: AlarmLevel
    message: str
    value: float
    threshold: float
    timestamp: float
    time_to: float = 0.0


def _exceeded(v: float, thr: float, direction: str) -> bool:
    return v >= thr if direction == "up" else v <= thr


class AlarmEngine:
    def evaluate(self, device_id: str, values: Dict[str, float],
                 bounds: Dict[str, tuple], specs: Dict, history: Dict[str, list],
                 frozen=None) -> List[Alarm]:
        """frozen: 已进入“持续越界/趋势显著”冻结状态的参数集合；只有冻结参数才报带越界告警。"""
        dev = DEVICES[device_id]
        now = time.time()
        out: List[Alarm] = []
        for p, spec in specs.items():
            v = values.get(p)
            if v is None:
                continue
            b = bounds.get(p)
            hist = history.get(p, [])

            if _exceeded(v, spec.danger_threshold, spec.direction):
                out.append(Alarm(dev.device_id, dev.name, spec.name, AlarmLevel.DANGER,
                                 f"{dev.name} {spec.name}={v:.2f}{spec.unit} 超绝对危险线 {spec.danger_threshold}{spec.unit}",
                                 v, spec.danger_threshold, now))
            elif _exceeded(v, spec.warn_threshold, spec.direction):
                out.append(Alarm(dev.device_id, dev.name, spec.name, AlarmLevel.WARN,
                                 f"{dev.name} {spec.name}={v:.2f}{spec.unit} 超绝对警告线 {spec.warn_threshold}{spec.unit}",
                                 v, spec.warn_threshold, now))
            elif b and frozen is not None and p in frozen and (v > b[1] or v < b[0]):
                side = "上" if v > b[1] else "下"
                edge = b[1] if v > b[1] else b[0]
                out.append(Alarm(dev.device_id, dev.name, spec.name, AlarmLevel.WARN,
                                 f"{dev.name} {spec.name}={v:.2f}{spec.unit} 偏离正常带[{b[0]:.1f},{b[1]:.1f}](超{side}限)",
                                 v, edge, now))

            if len(hist) >= 20:   # 样本太少时线性拟合不可靠，不做趋势预警
                pred = predict_param(p, hist, v, spec.warn_threshold, spec.danger_threshold,
                                     spec.direction, PREDICT_HORIZON)
                slope = pred.trend_slope
                # 只有趋势显著（R² 与 |t| 同时达标）才做趋势预警，噪声拟合不报
                significant = pred.confidence >= TREND_R2 and abs(pred.t_stat) >= TREND_T
                if b and significant and abs(slope) > 1e-9:
                    tt = None
                    target = None
                    if slope > 0 and v <= b[1]:
                        tt = (b[1] - v) / slope
                        target = b[1]
                    elif slope < 0 and v >= b[0]:
                        tt = (b[0] - v) / slope
                        target = b[0]
                    if tt is not None and 0 < tt <= EARLY_WARN_LEAD_TIME:
                        out.append(Alarm(dev.device_id, dev.name, spec.name, AlarmLevel.PREDICT_WARN,
                                         f"预测 {dev.name} {spec.name} 约 {tt:.0f}s 后越出正常带(当前{v:.2f}{spec.unit})",
                                         v, target, now, tt))
                if significant and pred.time_to_danger is not None and 0 < pred.time_to_danger <= EARLY_WARN_LEAD_TIME:
                    out.append(Alarm(dev.device_id, dev.name, spec.name, AlarmLevel.PREDICT_DANGER,
                                     f"预测 {dev.name} {spec.name} 约 {pred.time_to_danger:.0f}s 后超危险线(趋势{slope:.4f}/s)",
                                     v, spec.danger_threshold, now, pred.time_to_danger))
        return out
