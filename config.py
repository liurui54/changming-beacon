"""设备参数、危险边界、以及自学习基线/健康度/RUL 配置；数据库/缓存连接走环境变量"""
import os

from dataclasses import dataclass, field


@dataclass
class ParamSpec:
    name: str
    unit: str
    normal: float
    warn_threshold: float
    danger_threshold: float
    noise: float = 0.0
    drift_rate: float = 0.0
    direction: str = "up"
    weight: float = 1.0
    load_gain: float = 0.0


@dataclass
class DeviceSpec:
    device_id: str
    name: str
    location: str
    params: dict = field(default_factory=dict)


DEVICES = {
    "FAN-001": DeviceSpec(
        device_id="FAN-001",
        name="离心风机",
        location="A区送风间",
        params={
            "bearing_temp": ParamSpec("轴承温度", "℃", 65, 75, 85, noise=0.6, drift_rate=0.0015, weight=1.5, load_gain=0.35),
            "winding_temp": ParamSpec("电机绕组温度", "℃", 95, 120, 130, noise=0.8, drift_rate=0.001, weight=1.2, load_gain=0.4),
            "vibration": ParamSpec("振动速度", "mm/s", 2.8, 7.1, 11.0, noise=0.15, drift_rate=0.0025, weight=1.5, load_gain=0.3),
            "current": ParamSpec("电机电流", "A", 40, 44, 46, noise=0.5, drift_rate=0.001, weight=1.0, load_gain=0.8),
            "speed": ParamSpec("转速", "rpm", 1480, 1400, 1350, noise=3.0, drift_rate=-0.01, direction="down", weight=0.8, load_gain=0.0),
        },
    ),
    "CPA-002": DeviceSpec(
        device_id="CPA-002",
        name="螺杆空压机",
        location="动力间",
        params={
            "discharge_temp": ParamSpec("排气温度", "℃", 90, 100, 110, noise=0.7, drift_rate=0.0015, weight=1.5, load_gain=0.4),
            "oil_temp": ParamSpec("油温", "℃", 85, 95, 100, noise=0.6, drift_rate=0.001, weight=1.2, load_gain=0.35),
            "oil_press": ParamSpec("油压", "MPa", 0.3, 0.2, 0.15, noise=0.004, drift_rate=-0.00002, direction="down", weight=1.2, load_gain=0.2),
            "vibration": ParamSpec("振动", "mm/s", 2.5, 5.0, 8.0, noise=0.12, drift_rate=0.002, weight=1.3, load_gain=0.3),
        },
    ),
}

SAMPLE_INTERVAL = 1.0
PREDICT_WINDOW = 60
PREDICT_HORIZON = 300
EARLY_WARN_LEAD_TIME = 120
BASELINE_WINDOW = 600
BASELINE_MIN_SAMPLES = 150   # 单箱样本不足时回退全局带，避免小样本分位数把带估得过窄
BASELINE_P_LO = 1
BASELINE_P_HI = 99
# 工况负载分箱（按负载率 0~1 分箱，不再是电流绝对值）
LOAD_BIN_EDGES = [0, 0.55, 0.65, 0.75, 1.01]
LOAD_REF = 0.65           # 工况折算的参考负载
ALARM_DEBOUNCE = 3        # 连续越界多少拍才进入“冻结/报警”
FREEZE_RECOVER = 25       # 连续多少拍回到带内且趋势不显著才解冻
BAND_MARGIN = 0.25        # 越界判定裕量（相对半带宽）
TREND_R2 = 0.30           # 趋势显著性：R² 门槛
TREND_T = 4.0             # 趋势显著性：斜率 |t| 门槛
HEALTH_FAIL_LINE = 40
HEALTH_DECAY = 30
RUL_HI_WINDOW = 120

# ====== 云服务连接（本地默认 SQLite/内存；云上改环境变量即接 RDS / Redis）=======
# RDS(MySQL): export DB_URL="mysql+pymysql://user:pass@host:3306/db?charset=utf8mb4"
DB_URL = os.getenv("DB_URL", "sqlite:///monitor.db")
# Redis:      export REDIS_URL="redis://:password@host:6379/0"  （为空则内存降级）
REDIS_URL = os.getenv("REDIS_URL", "")
