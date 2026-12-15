"""离线集成验证：自学习基线 + 健康度 + RUL + 告警，全链路不依赖网络"""
from config import DEVICES, HEALTH_FAIL_LINE
from sensors import SensorSimulator
from database import DataStore
from baseline import DynamicBaseline
from health import HealthEngine
from rul import RULTracker
from alarm import AlarmEngine


def main():
    sim = SensorSimulator()
    store = DataStore(":memory:")
    bl = DynamicBaseline()
    he = HealthEngine()
    rul = RULTracker()
    engine = AlarmEngine()

    dev_id = "FAN-001"
    dev = DEVICES[dev_id]
    specs = dev.params

    def step():
        samples = sim.tick()
        store.save(samples)
        values = {s.param: s.value for s in samples if s.device_id == dev_id}
        cur = values.get("current")
        bounds = {}
        for p in specs:
            bl.update(dev_id, p, values[p], cur)
            b = bl.bounds(dev_id, p, cur)
            if b:
                bounds[p] = b
        hi, detail = he.compute(dev_id, values, bounds, specs)
        ts = samples[0].timestamp
        he.record(dev_id, ts, hi)
        rul.update(dev_id, ts, hi)
        hist = {p: store.recent(dev_id, p, 60) for p in specs}
        alarms = engine.evaluate(dev_id, values, bounds, specs, hist)
        return values, bounds, hi, rul.estimate(dev_id), alarms

    print("== 预热300次(学习各工况基线) ==")
    for _ in range(300):
        values, bounds, hi, r, alarms = step()
    print(f"预热后 健康度={hi}  RUL状态={r['status']}")

    print("\n== 注入轴承温度故障(factor=20)，运行300次 ==")
    sim.inject_fault(dev_id, "bearing_temp", factor=20)
    levels = {"warn": 0, "danger": 0, "predict_warn": 0, "predict_danger": 0}
    last_alarms = []
    for i in range(300):
        values, bounds, hi, r, alarms = step()
        for a in alarms:
            levels[a.level.value] = levels.get(a.level.value, 0) + 1
        last_alarms = alarms
        if (i + 1) % 60 == 0:
            rt = f"{r['rul_seconds']:.0f}s" if r.get("rul_seconds") is not None else "-"
            print(f"  第{i+1}步: 轴承温度={values['bearing_temp']:.2f} 健康度={hi} RUL={r['status']}/{rt}")

    print("\n告警统计:", levels)
    print("末步告警示例:")
    for a in last_alarms[:5]:
        print(f"  [{a.level.value}] {a.message}")
    print(f"\n健康度失效线={HEALTH_FAIL_LINE}，轴承温度绝对危险线={specs['bearing_temp'].danger_threshold}")


if __name__ == "__main__":
    main()