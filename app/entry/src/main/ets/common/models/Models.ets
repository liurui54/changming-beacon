/**
 * 设备预警 - 数据模型
 * 字段命名与现有 FastAPI 后端 /api/* 接口对齐，MVP 阶段全部由本地 Mock 引擎产生。
 */

export interface ParamSpec {
  key: string;
  name: string;
  unit: string;
  normal: number;
  warn: number;
  danger: number;
  direction: string;
  weight: number;
  noise: number;
  driftRate: number;
  loadGain: number;
  precision: number;
}

export interface DeviceInfo {
  device_id: string;
  name: string;
  location: string;
  params: ParamSpec[];
}

export interface HistoryPoint {
  ts: number;
  value: number;
}

export interface BandInfo {
  lo: number;
  hi: number;
}

export interface ParamSnapshot {
  key: string;
  name: string;
  unit: string;
  value: number;
  status: string;
  band: BandInfo;
  trend: string;
  slope: number;
  contribution: number;
}

export interface Snapshot {
  device_id: string;
  name: string;
  location: string;
  health: number;
  load: number;
  status: string;
  params: ParamSnapshot[];
}

export interface HealthDetailItem {
  param: string;
  dev: number;
  weight: number;
  contribution: number;
  percent: number;
}

export interface HealthInfo {
  device_id: string;
  score: number;
  detail: HealthDetailItem[];
  bounds: Map<string, BandInfo>;
}

export interface RulInfo {
  status: string;
  hi: number | null;
  rul_seconds: number | null;
  slope: number | null;
}

export interface AlarmItem {
  id: string;
  device_id: string;
  device_name: string;
  param: string;
  param_key: string;
  level: string;
  message: string;
  value: number;
  threshold: number;
  timestamp: number;
  time_to: number | null;
  status: string;
  handled_at: number | null;
}

export interface ParamPrediction {
  param: string;
  paramName: string;
  current: number;
  slope: number;
  predicted: number;
  time_to_warn: number | null;
  time_to_danger: number | null;
  confidence: number;
}

export interface KeyParam {
  name: string;
  text: string;
  status: string;
}

export interface OverviewDevice {
  deviceId: string;
  name: string;
  location: string;
  health: number;
  loadPct: number;
  status: string;
  statusText: string;
  alarmCount: number;
  temps: string;
  vib: string;
  keyParams: KeyParam[];
}

export interface OverviewData {
  devices: OverviewDevice[];
  healthyCount: number;
  warningCount: number;
  urgentCount: number;
  totalAlarms: number;
  updateTime: string;
}

export interface ParamView {
  key: string;
  name: string;
  unit: string;
  value: number;
  precision: number;
  status: string;
  bandLo: number;
  bandHi: number;
  trend: string;
  slope: number;
  contribution: number;
  contributionPct: number;
  normal: number;
  warn: number;
  danger: number;
  direction: string;
  hasFault: boolean;
}

export interface BreakdownItem {
  key: string;
  name: string;
  contribution: number;
  percent: number;
  status: string;
}

export interface PredictionLine {
  paramKey: string;
  paramName: string;
  target: string;
  seconds: number;
  text: string;
}

export interface DeviceDetailData {
  deviceId: string;
  name: string;
  location: string;
  health: number;
  healthText: string;
  healthStatus: string;
  loadPct: number;
  alive: boolean;
  dataSource: string;
  updateTime: string;
  params: ParamView[];
  breakdown: BreakdownItem[];
  prediction: PredictionLine | null;
  rul: RulInfo;
  rulText: string;
  rulCanHold: string;
  alarms: AlarmItem[];
}

/**
 * 单参数运行时状态：Mock 引擎每秒更新一次。
 */
export class ParamRuntime {
  spec: ParamSpec;
  value: number = 0;
  drift: number = 0;
  faultStrength: number = 0;
  status: string = 'normal';
  bandLo: number = 0;
  bandHi: number = 0;
  slope: number = 0;
  confidence: number = 0;
  predicted: number = 0;
  timeToWarn: number | null = null;
  timeToDanger: number | null = null;
  history: HistoryPoint[] = [];

  constructor(spec: ParamSpec) {
    this.spec = spec;
    this.value = spec.normal;
    this.predicted = spec.normal;
    this.bandLo = spec.normal * 0.95;
    this.bandHi = spec.normal * 1.05;
  }
}

/**
 * 设备运行时状态。
 */
export class DeviceRuntime {
  info: DeviceInfo;
  params: Map<string, ParamRuntime> = new Map<string, ParamRuntime>();
  health: number = 100;
  healthHistory: HistoryPoint[] = [];
  rul: RulInfo = { status: 'unknown', hi: null, rul_seconds: null, slope: null };
  load: number = 0.65;
  lastUpdate: number = 0;

  constructor(info: DeviceInfo) {
    this.info = info;
    for (const spec of info.params) {
      this.params.set(spec.key, new ParamRuntime(spec));
    }
  }
}

export function emptyParamView(): ParamView {
  return {
    key: '',
    name: '',
    unit: '',
    value: 0,
    precision: 1,
    status: 'normal',
    bandLo: 0,
    bandHi: 0,
    trend: 'flat',
    slope: 0,
    contribution: 0,
    contributionPct: 0,
    normal: 0,
    warn: 0,
    danger: 0,
    direction: 'up',
    hasFault: false
  };
}

export function emptyOverviewDevice(): OverviewDevice {
  const keyParams: KeyParam[] = [];
  return {
    deviceId: '',
    name: '',
    location: '',
    health: 0,
    loadPct: 0,
    status: 'normal',
    statusText: '正常',
    alarmCount: 0,
    temps: '--',
    vib: '--',
    keyParams: keyParams
  };
}

export function emptyAlarm(): AlarmItem {
  return {
    id: '',
    device_id: '',
    device_name: '',
    param: '',
    param_key: '',
    level: 'warn',
    message: '',
    value: 0,
    threshold: 0,
    timestamp: 0,
    time_to: null,
    status: 'pending',
    handled_at: null
  };
}

export function emptyRul(): RulInfo {
  return { status: 'unknown', hi: null, rul_seconds: null, slope: null };
}

export function emptyDetail(): DeviceDetailData {
  const params: ParamView[] = [];
  const breakdown: BreakdownItem[] = [];
  const alarms: AlarmItem[] = [];
  return {
    deviceId: '',
    name: '',
    location: '',
    health: 0,
    healthText: '采集中',
    healthStatus: 'normal',
    loadPct: 0,
    alive: true,
    dataSource: 'Mock',
    updateTime: '--',
    params: params,
    breakdown: breakdown,
    prediction: null,
    rul: emptyRul(),
    rulText: '健康度样本积累中',
    rulCanHold: '—',
    alarms: alarms
  };
}