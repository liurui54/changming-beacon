"""离线集成验证：自学习基线 + 健康度 + RUL + 告警，全链路不依赖网络。

直接复用 main.collect_once，保证验证的就是服务实际跑的逻辑。
"""
import main
from config import DEVICES, HEALTH_FAIL_LINE


def main_test():
    dev_id = "FAN-001"
    print("== 预热 300 次(学习各工况基线) ==")
    for _ in range(300):
        main.collect_once()
    h = main.state["health"][dev_id]
    print(f"预热后 健康度={h['score']}  RUL状态={main.state['rul'][dev_id]['status']}")

    print("\n== 注入轴承温度故障(factor=20)，运行 300 次 ==")
    main.sim.inject_fault(dev_id, "bearing_temp", factor=20)
    for i in range(1, 301):
        main.collect_once()
        if i % 60 == 0:
            h = main.state["health"][dev_id]
            v = main.store.recent(dev_id, "bearing_temp", 1)[-1][1]
            r = main.state["rul"][dev_id]
            print(f"  第{i}步: 轴承温度={v:.2f} 健康度={h['score']} RUL={r['status']}/{r.get('rul_seconds')}")

    levels = {}
    for a in main.recent_alarms.values():
        levels[a["level"]] = levels.get(a["level"], 0) + 1
    print("\n告警统计(去重):", levels)
    print("末段告警示例:")
    for a in list(main.recent_alarms.values())[-4:]:
        print(f"  [{a['level']}] {a['message']}")
    specs = DEVICES[dev_id].params
    print(f"\n健康度失效线={HEALTH_FAIL_LINE}，轴承温度绝对危险线={specs['bearing_temp'].danger_threshold}")


if __name__ == "__main__":
    main_test()
