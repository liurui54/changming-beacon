"""Web 接口逻辑验证 - 进程内直接调用接口函数，不依赖真实网络"""
import main
from config import DEVICES

DEV = "FAN-001"


def main_test():
    print("== 预热300次 ==")
    for _ in range(300):
        main.collect_once()

    print("\n[/api/devices]")
    for d in main.devices():
        print(f"  {d['device_id']} {d['name']} 参数={[p['key'] for p in d['params']]}")

    print("\n注入故障并运行120次...")
    main.sim.inject_fault(DEV, "bearing_temp", factor=20)
    for _ in range(120):
        main.collect_once()

    snap = main.snapshot()[DEV]
    print("\n[/api/snapshot]")
    print(f"  健康度={snap['health']}")
    for p, v in snap["params"].items():
        print(f"  {p}: 值={v['value']} 状态={v['status']} 正常带={v['band']}")

    print("\n[/api/rul]")
    print(f"  {main.get_rul()[DEV]}")

    print("\n[/api/health]")
    print(f"  {main.get_health()[DEV]}")

    print("\n[/api/alarms] 前3条")
    for a in main.alarms()[:3]:
        print(f"  [{a['level']}] {a['message']}")

    print("\n[/api/history] 最近2点")
    print(f"  {main.history(DEV, 'bearing_temp', 2)}")

    print("\n[/api/predictions] 轴承温度")
    print(f"  {main.predictions()[DEV]['bearing_temp']}")


if __name__ == "__main__":
    main_test()