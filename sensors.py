"""模拟传感器 - 含负载工况波动、老化漂移、噪声；用模拟时钟保证可复现"""
import math
import random
from dataclasses import dataclass

from config import DEVICES, SAMPLE_INTERVAL

LOAD_REF = 0.65  # 参数基准值对应的参考负载


@dataclass
class Sample:
    device_id: str
    param: str
    value: float
    timestamp: float
    load: float


class SensorSimulator:
    """模拟传感器：负载波动叠加在基准值上，老化漂移缓慢累积"""

    def __init__(self):
        self._drift = {}
        self._faults = {}
        self.t = 0.0
        self._start = 1_000_000.0
        for dev_id, dev in DEVICES.items():
            for p in dev.params:
                self._drift[(dev_id, p)] = 0.0

    def inject_fault(self, device_id: str, param: str, factor: float = 5.0):
        """注入故障：加速该参数向危险方向漂移"""
        self._faults[(device_id, param)] = factor

    def clear_fault(self, device_id: str, param: str):
        self._faults.pop((device_id, param), None)

    def current_load(self) -> float:
        """负载在 0.45~0.9 波动，周期约 2 分钟"""
        base = LOAD_REF + 0.22 * math.sin(self.t * 0.05)
        return max(0.45, min(0.9, base + random.gauss(0, 0.02)))

    def tick(self) -> list:
        self.t += SAMPLE_INTERVAL
        load = self.current_load()
        ts = self._start + self.t
        samples = []
        for dev_id, dev in DEVICES.items():
            for p, spec in dev.params.items():
                key = (dev_id, p)
                # 仅注入故障后才产生劣化漂移；正常工况不设默认老化，避免自己把自己漂出正常带
                self._drift[key] += spec.drift_rate * self._faults.get(key, 0) * SAMPLE_INTERVAL
                base = spec.normal * (1 + spec.load_gain * (load - LOAD_REF))
                value = base + self._drift[key] + random.gauss(0, spec.noise)
                samples.append(Sample(dev_id, p, round(value, 3), ts, round(load, 3)))
        return samples

    def current_snapshot(self) -> dict:
        return {}
