import { DeviceInfo, ParamSpec } from '../models/Models';

/**
 * 样板设备数据，字段与后端 /api/devices 对齐。
 * FAN-001：离心风机；CPA-002：螺杆空压机（用于总览多设备效果）。
 */
export function buildDevices(): DeviceInfo[] {
  const fanParams: ParamSpec[] = [
    {
      key: 'bearing_temp', name: '轴承温度', unit: '℃',
      normal: 65, warn: 75, danger: 85, direction: 'up',
      weight: 1.5, noise: 0.6, driftRate: 0.0015, loadGain: 0.35, precision: 1
    },
    {
      key: 'winding_temp', name: '电机绕组温度', unit: '℃',
      normal: 95, warn: 120, danger: 130, direction: 'up',
      weight: 1.2, noise: 0.8, driftRate: 0.001, loadGain: 0.4, precision: 1
    },
    {
      key: 'vibration', name: '振动速度', unit: 'mm/s',
      normal: 2.8, warn: 7.1, danger: 11, direction: 'up',
      weight: 1.5, noise: 0.15, driftRate: 0.0025, loadGain: 0.3, precision: 2
    },
    {
      key: 'current', name: '电机电流', unit: 'A',
      normal: 40, warn: 44, danger: 46, direction: 'up',
      weight: 1, noise: 0.5, driftRate: 0.001, loadGain: 0.8, precision: 1
    },
    {
      key: 'speed', name: '转速', unit: 'rpm',
      normal: 1480, warn: 1400, danger: 1350, direction: 'down',
      weight: 0.8, noise: 3, driftRate: -0.01, loadGain: 0, precision: 0
    }
  ];

  const compressorParams: ParamSpec[] = [
    {
      key: 'discharge_temp', name: '排气温度', unit: '℃',
      normal: 90, warn: 100, danger: 110, direction: 'up',
      weight: 1.4, noise: 0.7, driftRate: 0.0015, loadGain: 0.3, precision: 1
    },
    {
      key: 'oil_temp', name: '油温', unit: '℃',
      normal: 85, warn: 95, danger: 100, direction: 'up',
      weight: 1.2, noise: 0.6, driftRate: 0.0012, loadGain: 0.2, precision: 1
    },
    {
      key: 'oil_pressure', name: '油压', unit: 'MPa',
      normal: 0.3, warn: 0.2, danger: 0.15, direction: 'down',
      weight: 1.3, noise: 0.004, driftRate: -0.00008, loadGain: 0.05, precision: 3
    },
    {
      key: 'vibration', name: '振动速度', unit: 'mm/s',
      normal: 2.5, warn: 5, danger: 8, direction: 'up',
      weight: 1.5, noise: 0.12, driftRate: 0.002, loadGain: 0.25, precision: 2
    }
  ];

  const devices: DeviceInfo[] = [
    {
      device_id: 'FAN-001',
      name: '离心风机',
      location: 'A区送风间',
      params: fanParams
    },
    {
      device_id: 'CPA-002',
      name: '螺杆空压机',
      location: 'B区空压站',
      params: compressorParams
    }
  ];
  return devices;
}