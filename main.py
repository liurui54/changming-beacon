"""FastAPI 服务 - 采集/基线/健康度/RUL/告警；数据层可切 RDS(SQLAlchemy)，缓存层可切 Redis"""
import json
import threading
import time
from collections import OrderedDict

from fastapi import FastAPI
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

from config import (
    DEVICES, SAMPLE_INTERVAL, PREDICT_HORIZON, REDIS_URL, DB_URL,
    LOAD_REF, ALARM_DEBOUNCE, FREEZE_RECOVER, BAND_MARGIN, TREND_R2, TREND_T,
)
from sensors import SensorSimulator
from database import DataStore
from cache import Cache
from alarm import AlarmEngine
from baseline import DynamicBaseline
from health import HealthEngine
from rul import RULTracker
from predictor import predict_param

app = FastAPI(title="工业设备智能监测预警系统")

sim = SensorSimulator()
store = DataStore()
cache = Cache()
engine = AlarmEngine()
baseline = DynamicBaseline()
health = HealthEngine()
rul = RULTracker()

recent_alarms: "OrderedDict[tuple, dict]" = OrderedDict()
running = True

state = {"health": {}, "rul": {}, "load": 0.0}

# 基线“冻结”状态：出现显著退化趋势或连续越界后暂停学习，防止缓慢劣化被吸收成新正常
frozen_flag = {}   # (device_id, param) -> bool
out_cnt = {}       # (device_id, param) -> 连续越界拍数
in_cnt = {}        # (device_id, param) -> 连续回带拍数


def _alarm_dict(a) -> dict:
    return {
        "device_id": a.device_id, "device_name": a.device_name, "param": a.param,
        "level": a.level.value, "message": a.message, "value": a.value,
        "threshold": a.threshold, "timestamp": a.timestamp, "time_to": a.time_to,
    }


def collect_once():
    samples = sim.tick()
    ts = samples[0].timestamp if samples else time.time()
    load = samples[0].load if samples else LOAD_REF
    # 工况折算：扣除负载波动带来的偏移，得到参考负载下的等效值（显示与判据统一用折算值）
    for s in samples:
        spec = DEVICES[s.device_id].params[s.param]
        s.value = s.value - spec.normal * spec.load_gain * (load - LOAD_REF)
    store.save(samples)
    current_alarms = OrderedDict()
    for dev_id, dev in DEVICES.items():
        values = {s.param: s.value for s in samples if s.device_id == dev_id}
        if not values:
            continue
        bounds = {}
        for p, spec in dev.params.items():
            key = (dev_id, p)
            v = values[p]
            b = baseline.bounds(dev_id, p, load)
            hist_p = store.recent(dev_id, p, 60)
            trend = False
            if b is not None and len(hist_p) >= 20:
                pred = predict_param(p, hist_p, v, spec.warn_threshold, spec.danger_threshold,
                                     spec.direction, PREDICT_HORIZON)
                trend = (abs(pred.trend_slope) > 1e-4 and pred.confidence >= TREND_R2
                         and abs(pred.t_stat) >= TREND_T)
            if b is not None:
                lo, hi = b
                half = max((hi - lo) / 2, 1e-6)
                outside = (v > hi + BAND_MARGIN * half) or (v < lo - BAND_MARGIN * half)
                out_cnt[key] = out_cnt.get(key, 0) + 1 if outside else 0
                if (trend or out_cnt[key] >= ALARM_DEBOUNCE) and not frozen_flag.get(key):
                    frozen_flag[key] = True
                    out_cnt[key] = 0
                if frozen_flag.get(key):
                    # 冻结期间不学习；连续 FREEZE_RECOVER 拍回带且趋势不显著才解冻
                    if (not outside) and (not trend):
                        in_cnt[key] = in_cnt.get(key, 0) + 1
                        if in_cnt[key] >= FREEZE_RECOVER:
                            frozen_flag[key] = False
                            in_cnt[key] = 0
                            out_cnt[key] = 0
                    else:
                        in_cnt[key] = 0
                else:
                    in_cnt[key] = 0
                    baseline.update(dev_id, p, v, load)
            else:
                baseline.update(dev_id, p, v, load)
                frozen_flag[key] = False
            b = baseline.bounds(dev_id, p, load)
            if b:
                bounds[p] = b
        sustained = {p for p in dev.params if frozen_flag.get((dev_id, p))}
        state.setdefault("frozen", {})[dev_id] = sorted(sustained)
        hist = {p: store.recent(dev_id, p, 60) for p in dev.params}
        for a in engine.evaluate(dev_id, values, bounds, dev.params, hist, frozen=sustained):
            key = (a.device_id, a.param, a.level.value)
            current_alarms[key] = _alarm_dict(a)
        hi, detail = health.compute(dev_id, values, bounds, dev.params, sustained=sustained)
        health.record(dev_id, ts, hi)
        rul.update(dev_id, ts, hi)
        r = rul.estimate(dev_id)
        state["health"][dev_id] = {
            "score": hi, "detail": detail,
            "bounds": {p: [round(b[0], 2), round(b[1], 2)] for p, b in bounds.items()},
        }
        state["rul"][dev_id] = r
        state["load"] = round(load, 3)
    # 只保留当前仍然成立的告警（与前端一致），避免旧告警长期挂在列表里
    recent_alarms.clear()
    recent_alarms.update(current_alarms)
    while len(recent_alarms) > 200:
        recent_alarms.popitem(last=False)
    # 写入缓存层（本地内存 / 云上 Redis）
    try:
        cache.set("ict:state", json.dumps({
            "health": state["health"], "rul": state["rul"], "load": state["load"],
        }, ensure_ascii=False), ttl=15)
        cache.set("ict:alarms", json.dumps(list(recent_alarms.values())[-50:], ensure_ascii=False), ttl=15)
    except Exception:
        pass


def collect_loop():
    global running
    while running:
        collect_once()
        time.sleep(SAMPLE_INTERVAL)


@app.on_event("startup")
def _start():
    threading.Thread(target=collect_loop, daemon=True).start()


@app.on_event("shutdown")
def _stop():
    global running
    running = False


@app.get("/api/devices")
def devices():
    result = []
    for dev_id, dev in DEVICES.items():
        params = [{"key": p, "name": s.name, "unit": s.unit, "normal": s.normal,
                   "warn": s.warn_threshold, "danger": s.danger_threshold, "direction": s.direction}
                  for p, s in dev.params.items()]
        result.append({"device_id": dev_id, "name": dev.name, "location": dev.location, "params": params})
    return result


@app.get("/api/snapshot")
def snapshot():
    result = {}
    for dev_id, dev in DEVICES.items():
        h = state["health"].get(dev_id, {})
        bounds = h.get("bounds", {})
        params = {}
        for p, spec in dev.params.items():
            hist = store.recent(dev_id, p, 1)
            v = hist[-1][1] if hist else None
            status = "normal"
            if v is not None:
                if (spec.direction == "up" and v >= spec.danger_threshold) or \
                   (spec.direction == "down" and v <= spec.danger_threshold):
                    status = "danger"
                elif p in bounds and (v > bounds[p][1] or v < bounds[p][0]):
                    status = "warn"
            params[p] = {"value": v, "status": status, "band": bounds.get(p)}
        result[dev_id] = {"name": dev.name, "health": h.get("score"), "params": params}
    return result


@app.get("/api/health")
def get_health():
    return state["health"]


@app.get("/api/rul")
def get_rul():
    return state["rul"]


@app.get("/api/alarms")
def alarms():
    return sorted(recent_alarms.values(), key=lambda a: a["timestamp"], reverse=True)


@app.get("/api/history/{device_id}/{param}")
def history(device_id: str, param: str, n: int = 120):
    return store.recent(device_id, param, n)


@app.get("/api/predictions")
def predictions():
    result = {}
    for dev_id, dev in DEVICES.items():
        result[dev_id] = {}
        for p, spec in dev.params.items():
            hist = store.recent(dev_id, p, 60)
            if not hist:
                continue
            pred = predict_param(p, hist, hist[-1][1], spec.warn_threshold,
                                 spec.danger_threshold, spec.direction, PREDICT_HORIZON)
            result[dev_id][p] = {
                "current": pred.current_value, "slope": pred.trend_slope,
                "predicted": pred.predicted_value, "time_to_warn": pred.time_to_warn,
                "time_to_danger": pred.time_to_danger, "confidence": pred.confidence,
            }
    return result


@app.get("/api/infra")
def infra():
    """云服务接入状态（演示 RDS/Redis 是否已生效）"""
    return {
        "db_url": DB_URL.split("@")[-1] if "@" in DB_URL else DB_URL,  # 隐藏账号密码
        "db_backend": "sqlite" if DB_URL.startswith("sqlite") else "cloud-rds",
        "cache": cache.info(),
    }


@app.post("/api/fault/{device_id}/{param}")
def inject_fault(device_id: str, param: str, factor: float = 20.0):
    sim.inject_fault(device_id, param, factor)
    return {"ok": True, "msg": f"已注入故障 {device_id}/{param} factor={factor}"}


@app.post("/api/fault/{device_id}/{param}/clear")
def clear_fault(device_id: str, param: str):
    sim.clear_fault(device_id, param)
    return {"ok": True, "msg": f"已清除故障 {device_id}/{param}"}


@app.get("/")
def index():
    """首页：优先返回演示页，缺省时给出提示而不是 500。"""
    from pathlib import Path
    for candidate in ("webapp/index.html", "static/index.html"):
        if Path(candidate).is_file():
            return FileResponse(candidate)
    return {"ok": True, "msg": "演示页未找到，请检查 webapp/index.html", "api": "/api/infra"}


# 早期看板目录可能不存在，存在才挂载（否则 import 阶段就会报错）
if __import__("pathlib").Path("static").is_dir():
    app.mount("/static", StaticFiles(directory="static"), name="static")
