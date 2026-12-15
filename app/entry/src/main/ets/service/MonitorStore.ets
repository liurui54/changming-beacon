import {
  AlarmItem,
  BandInfo,
  BreakdownItem,
  DeviceDetailData,
  DeviceInfo,
  DeviceRuntime,
  HealthDetailItem,
  HealthInfo,
  HistoryPoint,
  KeyParam,
  OverviewData,
  OverviewDevice,
  ParamPrediction,
  ParamRuntime,
  ParamSnapshot,
  ParamSpec,
  Snapshot,
  ParamView,
  PredictionLine,
  RulInfo
} from '../common/models/Models';
import { buildDevices } from '../common/mock/DeviceCatalog';
import {
  formatClock,
  formatDuration,
  formatRul,
  formatValue,
  healthLabel,
  healthStatus,
  levelGroup,
  statusText
} from '../common/utils/Theme';

interface LinearFit {
  slope: number;
  intercept: number;
  r2: number;
  lastValue: number;
}


const HISTORY_MAX: number = 180;
const HEALTH_HISTORY_MAX: number = 240;
const PREDICT_WINDOW: number = 20;
const PREDICT_HORIZON: number = 60;
const EARLY_WARN_LEAD: number = 120;
const HEALTH_FAIL_LINE: number = 40;
const HEALTH_DECAY: number = 35;
const NEXT_MAINTENANCE_SECONDS: number = 7 * 86400;
const PREHEAT_POINTS: number = 40;
const MIN_TREND_SLOPE: number = 0.015;

/**
 * 纯本地 Mock 监测引擎（单例）。
 * 每秒推进一次：负载波动 → 参数抖动/漂移 → 动态正常带 → 健康度 → 趋势预测 → RUL → 分级告警。
 * 算法口径与后端 health.py / predictor.py / rul.py / alarm.py 对齐，数值做了演示化简化。
 */
export class MonitorStore {
  private static instance: MonitorStore | null = null;
  private devices: DeviceInfo[] = [];
  private runtimes: Map<string, DeviceRuntime> = new Map<string, DeviceRuntime>();
  private alarmMap: Map<string, AlarmItem> = new Map<string, AlarmItem>();
  private timerId: number = -1;
  private intervalSeconds: number = 1;
  private lastTs: number = 0;
  private suppressAlarms: boolean = false;

  private constructor() {
    this.devices = buildDevices();
    for (const dev of this.devices) {
      this.runtimes.set(dev.device_id, new DeviceRuntime(dev));
    }
    this.preheat();
  }

  public static getInstance(): MonitorStore {
    if (MonitorStore.instance === null) {
      MonitorStore.instance = new MonitorStore();
    }
    return MonitorStore.instance;
  }

  // ==================== 生命周期 ====================

  public start(): void {
    if (this.timerId >= 0) {
      return;
    }
    this.timerId = setInterval(() => {
      this.tick();
    }, this.intervalSeconds * 1000);
  }

  public stop(): void {
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  public setRefreshInterval(seconds: number): void {
    const next: number = Math.max(1, Math.round(seconds));
    if (next === this.intervalSeconds) {
      return;
    }
    this.intervalSeconds = next;
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
      this.timerId = -1;
      this.start();
    }
  }

  public refreshNow(): void {
    this.tick();
  }

  // ==================== 数据访问 ====================

  public getDevices(): DeviceInfo[] {
    return this.devices;
  }

  public getDevice(deviceId: string): DeviceInfo | null {
    for (const dev of this.devices) {
      if (dev.device_id === deviceId) {
        return dev;
      }
    }
    return null;
  }

  public getOverview(): OverviewData {
    const alarmList: AlarmItem[] = this.alarmItems();
    const deviceAlarmCount: Map<string, number> = new Map<string, number>();
    let totalAlarms: number = 0;
    let warningCount: number = 0;
    let urgentCount: number = 0;
    for (const alarm of alarmList) {
      if (alarm.status !== 'pending') {
        continue;
      }
      totalAlarms = totalAlarms + 1;
      const group: string = levelGroup(alarm.level);
      if (group === 'urgent') {
        urgentCount = urgentCount + 1;
      } else if (group === 'warn') {
        warningCount = warningCount + 1;
      }
      const old: number | undefined = deviceAlarmCount.get(alarm.device_id);
      deviceAlarmCount.set(alarm.device_id, old === undefined ? 1 : old + 1);
    }

    const list: OverviewDevice[] = [];
    let healthyCount: number = 0;
    for (const dev of this.devices) {
      const rt: DeviceRuntime | undefined = this.runtimes.get(dev.device_id);
      if (rt === undefined) {
        continue;
      }
      const status: string = this.deviceStatus(rt);
      if (rt.health > 80 && status === 'normal') {
        healthyCount = healthyCount + 1;
      }
      const alarmsForDevice: number | undefined = deviceAlarmCount.get(dev.device_id);
      const keyParams: KeyParam[] = this.buildKeyParams(dev, rt);
      const item: OverviewDevice = {
        deviceId: dev.device_id,
        name: dev.name,
        location: dev.location,
        health: Math.round(rt.health),
        loadPct: Math.round(rt.load * 1000) / 10,
        status: status,
        statusText: statusText(status),
        alarmCount: alarmsForDevice === undefined ? 0 : alarmsForDevice,
        temps: this.summaryOf(dev, rt, true),
        vib: this.summaryOf(dev, rt, false),
        keyParams: keyParams
      };
      list.push(item);
    }

    const result: OverviewData = {
      devices: list,
      healthyCount: healthyCount,
      warningCount: warningCount,
      urgentCount: urgentCount,
      totalAlarms: totalAlarms,
      updateTime: formatClock(this.lastTs)
    };
    return result;
  }

  public getDetail(deviceId: string): DeviceDetailData {
    const dev: DeviceInfo | null = this.getDevice(deviceId);
    if (dev === null) {
      const empty: DeviceDetailData = {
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
        params: [],
        breakdown: [],
        prediction: null,
        rul: { status: 'unknown', hi: null, rul_seconds: null, slope: null },
        rulText: '设备不存在',
        rulCanHold: '—',
        alarms: []
      };
      return empty;
    }
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      const empty: DeviceDetailData = {
        deviceId: dev.device_id,
        name: dev.name,
        location: dev.location,
        health: 0,
        healthText: '采集中',
        healthStatus: 'normal',
        loadPct: 0,
        alive: true,
        dataSource: this.dataSource(),
        updateTime: '--',
        params: [],
        breakdown: [],
        prediction: null,
        rul: { status: 'unknown', hi: null, rul_seconds: null, slope: null },
        rulText: '健康度样本积累中',
        rulCanHold: '—',
        alarms: []
      };
      return empty;
    }

    const breakdown: BreakdownItem[] = this.calcBreakdown(rt);
    const lossMap: Map<string, BreakdownItem> = new Map<string, BreakdownItem>();
    for (const b of breakdown) {
      lossMap.set(b.key, b);
    }

    const params: ParamView[] = [];
    for (const spec of dev.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      const loss: BreakdownItem | undefined = lossMap.get(spec.key);
      const view: ParamView = {
        key: spec.key,
        name: spec.name,
        unit: spec.unit,
        value: p.value,
        precision: spec.precision,
        status: p.status,
        bandLo: p.bandLo,
        bandHi: p.bandHi,
        trend: this.trendOf(p.slope),
        slope: p.slope,
        contribution: loss === undefined ? 0 : loss.contribution,
        contributionPct: loss === undefined ? 0 : loss.percent,
        normal: spec.normal,
        warn: spec.warn,
        danger: spec.danger,
        direction: spec.direction,
        hasFault: p.faultStrength > 0
      };
      params.push(view);
    }

    const prediction: PredictionLine | null = this.buildPredictionLine(rt);
    const rul: RulInfo = rt.rul;
    const result: DeviceDetailData = {
      deviceId: dev.device_id,
      name: dev.name,
      location: dev.location,
      health: Math.round(rt.health),
      healthText: healthLabel(rt.health),
      healthStatus: healthStatus(rt.health),
      loadPct: Math.round(rt.load * 1000) / 10,
      alive: rul.status !== 'failed',
      dataSource: this.dataSource(),
      updateTime: formatClock(this.lastTs),
      params: params,
      breakdown: breakdown,
      prediction: prediction,
      rul: rul,
      rulText: this.rulTextOf(rul),
      rulCanHold: this.rulCanHoldOf(rul),
      alarms: this.getAlarmsOf(deviceId, 3)
    };
    return result;
  }

  public getAlarmList(): AlarmItem[] {
    return this.alarmItems();
  }

  public getAlarmsOf(deviceId: string, limit: number): AlarmItem[] {
    const all: AlarmItem[] = this.alarmItems();
    const out: AlarmItem[] = [];
    for (const alarm of all) {
      if (alarm.device_id !== deviceId) {
        continue;
      }
      out.push(alarm);
      if (out.length >= limit) {
        break;
      }
    }
    return out;
  }

  public getAlarmById(id: string): AlarmItem | null {
    const item: AlarmItem | undefined = this.alarmMap.get(id);
    if (item === undefined) {
      return null;
    }
    return item;
  }

  public setAlarmStatus(id: string, status: string): boolean {
    const item: AlarmItem | undefined = this.alarmMap.get(id);
    if (item === undefined) {
      return false;
    }
    item.status = status;
    item.handled_at = Math.floor(Date.now() / 1000);
    return true;
  }

  public getHistory(deviceId: string, paramKey: string, count: number): HistoryPoint[] {
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return [];
    }
    const p: ParamRuntime | undefined = rt.params.get(paramKey);
    if (p === undefined) {
      return [];
    }
    const from: number = Math.max(0, p.history.length - count);
    return p.history.slice(from);
  }

  public getParamBand(deviceId: string, paramKey: string): BandInfo | null {
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return null;
    }
    const p: ParamRuntime | undefined = rt.params.get(paramKey);
    if (p === undefined) {
      return null;
    }
    return { lo: p.bandLo, hi: p.bandHi };
  }

  public injectFault(deviceId: string, paramKey: string, strength: number): boolean {
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return false;
    }
    const p: ParamRuntime | undefined = rt.params.get(paramKey);
    if (p === undefined) {
      return false;
    }
    p.faultStrength = Math.max(1, Math.min(4, strength));
    this.tick();
    return true;
  }

  public clearFault(deviceId: string, paramKey: string): boolean {
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return false;
    }
    const p: ParamRuntime | undefined = rt.params.get(paramKey);
    if (p === undefined) {
      return false;
    }
    p.faultStrength = 0;
    return true;
  }

  public hasFault(deviceId: string, paramKey: string): boolean {
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return false;
    }
    const p: ParamRuntime | undefined = rt.params.get(paramKey);
    if (p === undefined) {
      return false;
    }
    return p.faultStrength > 0;
  }

  // ==================== 后端同构接口 ====================

  public getSnapshot(deviceId: string): Snapshot | null {
    const dev: DeviceInfo | null = this.getDevice(deviceId);
    if (dev === null) {
      return null;
    }
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return null;
    }
    const params: ParamSnapshot[] = [];
    for (const spec of dev.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      const item: ParamSnapshot = {
        key: spec.key,
        name: spec.name,
        unit: spec.unit,
        value: p.value,
        status: p.status,
        band: { lo: p.bandLo, hi: p.bandHi },
        trend: this.trendOf(p.slope),
        slope: p.slope,
        contribution: 0
      };
      params.push(item);
    }
    const snapshot: Snapshot = {
      device_id: dev.device_id,
      name: dev.name,
      location: dev.location,
      health: Math.round(rt.health),
      load: rt.load,
      status: this.deviceStatus(rt),
      params: params
    };
    return snapshot;
  }

  public getHealth(deviceId: string): HealthInfo | null {
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return null;
    }
    const detail: HealthDetailItem[] = [];
    const bounds: Map<string, BandInfo> = new Map<string, BandInfo>();
    for (const spec of rt.info.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      const contribution: BreakdownItem | null = this.lossOfParam(rt, spec.key);
      const item: HealthDetailItem = {
        param: spec.key,
        dev: contribution === null ? 0 : Math.round(contribution.contribution * 10) / 10,
        weight: spec.weight,
        contribution: contribution === null ? 0 : contribution.contribution,
        percent: contribution === null ? 0 : contribution.percent
      };
      detail.push(item);
      bounds.set(spec.key, { lo: p.bandLo, hi: p.bandHi });
    }
    const result: HealthInfo = {
      device_id: deviceId,
      score: Math.round(rt.health),
      detail: detail,
      bounds: bounds
    };
    return result;
  }

  public getRul(deviceId: string): RulInfo | null {
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return null;
    }
    return rt.rul;
  }

  public getPredictions(deviceId: string): ParamPrediction[] {
    const dev: DeviceInfo | null = this.getDevice(deviceId);
    if (dev === null) {
      return [];
    }
    const rt: DeviceRuntime | undefined = this.runtimes.get(deviceId);
    if (rt === undefined) {
      return [];
    }
    const list: ParamPrediction[] = [];
    for (const spec of dev.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      const item: ParamPrediction = {
        param: spec.key,
        paramName: spec.name,
        current: p.value,
        slope: p.slope,
        predicted: p.predicted,
        time_to_warn: p.timeToWarn,
        time_to_danger: p.timeToDanger,
        confidence: p.confidence
      };
      list.push(item);
    }
    return list;
  }

  // ==================== Mock 推进 ====================

  private preheat(): void {
    const now: number = Math.floor(Date.now() / 1000);
    this.lastTs = now - PREHEAT_POINTS;
    this.suppressAlarms = true;
    for (let i = 0; i < PREHEAT_POINTS; i++) {
      this.tickInternal(now - PREHEAT_POINTS + i);
    }
    this.suppressAlarms = false;
  }

  private tick(): void {
    const now: number = Math.floor(Date.now() / 1000);
    this.tickInternal(now);
  }

  private tickInternal(inputTs: number): void {
    let ts: number = inputTs;
    if (ts <= this.lastTs) {
      ts = this.lastTs + 1;
    }
    this.lastTs = ts;
    const load: number = this.currentLoad(ts);

    for (const dev of this.devices) {
      const rt: DeviceRuntime | undefined = this.runtimes.get(dev.device_id);
      if (rt === undefined) {
        continue;
      }
      rt.load = load;
      rt.lastUpdate = ts;
      for (const spec of dev.params) {
        const p: ParamRuntime | undefined = rt.params.get(spec.key);
        if (p === undefined) {
          continue;
        }
        this.updateParam(dev, rt, spec, p, load, ts);
      }
      rt.health = this.calcHealth(rt);
      rt.healthHistory.push({ ts: ts, value: rt.health });
      if (rt.healthHistory.length > HEALTH_HISTORY_MAX) {
        rt.healthHistory.shift();
      }
      rt.rul = this.estimateRul(rt);
      this.evaluateAlarms(dev, rt);
    }
  }

  private currentLoad(ts: number): number {
    const wave: number = 0.65 + 0.22 * Math.sin(ts * 0.05);
    const jitter: number = (Math.random() * 2 - 1) * 0.02;
    const load: number = wave + jitter;
    return Math.max(0.45, Math.min(0.9, load));
  }

  private updateParam(dev: DeviceInfo, rt: DeviceRuntime, spec: ParamSpec,
                      p: ParamRuntime, load: number, ts: number): void {
    const dirSign: number = spec.direction === 'down' ? -1 : 1;
    p.drift = p.drift + spec.driftRate;
    if (p.faultStrength > 0) {
      const span: number = Math.max(Math.abs(spec.warn - spec.normal), Math.abs(spec.danger - spec.normal));
      const step: number = Math.max(span, 0.05) * 0.01 * p.faultStrength;
      p.drift = p.drift + dirSign * step;
    }

    const center: number = spec.normal * (1 + spec.loadGain * (load - 0.65));
    const margin: number = Math.max(Math.abs(spec.warn - spec.normal) * 0.6, spec.noise * 4);
    p.bandLo = center - margin;
    p.bandHi = center + margin;

    const noise: number = (Math.random() * 2 - 1) * spec.noise;
    const rawValue: number = center + p.drift + noise;
    p.value = Math.round(rawValue * 1000) / 1000;

    const exceededDanger: boolean = spec.direction === 'down' ? p.value <= spec.danger : p.value >= spec.danger;
    const exceededWarn: boolean = spec.direction === 'down' ? p.value <= spec.warn : p.value >= spec.warn;
    const outOfBand: boolean = p.value > p.bandHi || p.value < p.bandLo;
    if (exceededDanger) {
      p.status = 'danger';
    } else if (exceededWarn || outOfBand) {
      p.status = 'warn';
    } else {
      p.status = 'normal';
    }

    p.history.push({ ts: ts, value: p.value });
    if (p.history.length > HISTORY_MAX) {
      p.history.shift();
    }

    const fit: LinearFit = this.fitRecent(p.history, PREDICT_WINDOW);
    p.slope = fit.slope;
    p.confidence = fit.r2;
    p.predicted = Math.round((fit.lastValue + fit.slope * PREDICT_HORIZON) * 1000) / 1000;

    if (Math.abs(p.slope) < MIN_TREND_SLOPE) {
      p.timeToWarn = null;
      p.timeToDanger = null;
      return;
    }
    const warnTarget: number = spec.direction === 'down' ? p.bandLo : p.bandHi;
    p.timeToWarn = this.timeToReach(p.value, p.slope, warnTarget, spec.direction);
    p.timeToDanger = this.timeToReach(p.value, p.slope, spec.danger, spec.direction);
  }

  private fitRecent(history: HistoryPoint[], window: number): LinearFit {
    const from: number = Math.max(0, history.length - window);
    const points: HistoryPoint[] = history.slice(from);
    const n: number = points.length;
    if (n < 3) {
      const last: number = n > 0 ? points[n - 1].value : 0;
      return { slope: 0, intercept: last, r2: 0, lastValue: last };
    }
    const t0: number = points[0].ts;
    let sumX: number = 0;
    let sumY: number = 0;
    let sumXX: number = 0;
    let sumXY: number = 0;
    for (const point of points) {
      const x: number = point.ts - t0;
      sumX = sumX + x;
      sumY = sumY + point.value;
      sumXX = sumXX + x * x;
      sumXY = sumXY + x * point.value;
    }
    const denom: number = n * sumXX - sumX * sumX;
    let slope: number = 0;
    if (Math.abs(denom) > 1e-9) {
      slope = (n * sumXY - sumX * sumY) / denom;
    }
    const intercept: number = (sumY - slope * sumX) / n;
    let ssRes: number = 0;
    let ssTot: number = 0;
    const meanY: number = sumY / n;
    for (const point of points) {
      const predicted: number = slope * (point.ts - t0) + intercept;
      ssRes = ssRes + (point.value - predicted) * (point.value - predicted);
      ssTot = ssTot + (point.value - meanY) * (point.value - meanY);
    }
    let r2: number = 1;
    if (ssTot > 1e-9) {
      r2 = 1 - ssRes / ssTot;
    }
    r2 = Math.max(0, Math.min(1, r2));
    return {
      slope: slope,
      intercept: intercept,
      r2: r2,
      lastValue: points[n - 1].value
    };
  }

  private timeToReach(current: number, slope: number, target: number, direction: string): number | null {
    if (Math.abs(slope) < 1e-9) {
      return null;
    }
    if (direction === 'down') {
      if (current <= target) {
        return 0;
      }
      if (slope >= 0) {
        return null;
      }
      const t: number = (target - current) / slope;
      return t > 0 ? t : 0;
    }
    if (current >= target) {
      return 0;
    }
    if (slope <= 0) {
      return null;
    }
    const t: number = (target - current) / slope;
    return t > 0 ? t : 0;
  }

  private calcHealth(rt: DeviceRuntime): number {
    let weightedDev: number = 0;
    let weightSum: number = 0;
    for (const spec of rt.info.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      const half: number = Math.max((p.bandHi - p.bandLo) / 2, 0.0001);
      let dev: number = 0;
      if (p.value > p.bandHi) {
        dev = (p.value - p.bandHi) / half;
      } else if (p.value < p.bandLo) {
        dev = (p.bandLo - p.value) / half;
      }
      weightedDev = weightedDev + spec.weight * dev;
      weightSum = weightSum + spec.weight;
    }
    if (weightSum <= 0) {
      return 100;
    }
    const d: number = weightedDev / weightSum;
    const score: number = 100 - HEALTH_DECAY * d;
    return Math.max(0, Math.min(100, Math.round(score * 10) / 10));
  }

  private calcBreakdown(rt: DeviceRuntime): BreakdownItem[] {
    let realWeightSum: number = 0;
    for (const spec of rt.info.params) {
      realWeightSum = realWeightSum + spec.weight;
    }
    let totalLoss: number = 0;
    const items: BreakdownItem[] = [];
    for (const spec of rt.info.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      const dev: number = this.deviationOf(p);
      const loss: number = realWeightSum > 0 ? (spec.weight * dev / realWeightSum) * HEALTH_DECAY : 0;
      totalLoss = totalLoss + loss;
      items.push({
        key: spec.key,
        name: spec.name,
        contribution: Math.round(loss * 10) / 10,
        percent: 0,
        status: p.status
      });
    }
    if (totalLoss > 0.001) {
      for (const item of items) {
        item.percent = Math.round(item.contribution / totalLoss * 1000) / 10;
      }
    }
    items.sort((a: BreakdownItem, b: BreakdownItem): number => b.contribution - a.contribution);
    return items;
  }

  private lossOfParam(rt: DeviceRuntime, paramKey: string): BreakdownItem | null {
    const all: BreakdownItem[] = this.calcBreakdown(rt);
    for (const item of all) {
      if (item.key === paramKey) {
        return item;
      }
    }
    return null;
  }

  private deviationOf(p: ParamRuntime): number {
    const half: number = Math.max((p.bandHi - p.bandLo) / 2, 0.0001);
    if (p.value > p.bandHi) {
      return (p.value - p.bandHi) / half;
    }
    if (p.value < p.bandLo) {
      return (p.bandLo - p.value) / half;
    }
    return 0;
  }

  private estimateRul(rt: DeviceRuntime): RulInfo {
    const history: HistoryPoint[] = rt.healthHistory;
    if (history.length < 10) {
      return { status: 'unknown', hi: null, rul_seconds: null, slope: null };
    }
    const count: number = history.length;
    const n: number = Math.min(count, 90);
    const from: number = count - n;
    const xs: number[] = [];
    const ys: number[] = [];
    let ema: number = history[from].value;
    for (let i = from; i < count; i++) {
      ema = 0.25 * history[i].value + 0.75 * ema;
      xs.push(history[i].ts - history[from].ts);
      ys.push(ema);
    }
    const slope: number = this.linearSlope(xs, ys);
    const hi: number = ys[ys.length - 1];
    const roundedHi: number = Math.round(hi * 10) / 10;
    const roundedSlope: number = Math.round(slope * 10000) / 10000;
    if (hi <= HEALTH_FAIL_LINE) {
      return { status: 'failed', hi: roundedHi, rul_seconds: 0, slope: roundedSlope };
    }
    if (hi >= 95 || slope >= -0.0001) {
      return { status: 'stable', hi: roundedHi, rul_seconds: null, slope: roundedSlope };
    }
    const seconds: number = (HEALTH_FAIL_LINE - hi) / slope;
    if (!Number.isFinite(seconds) || seconds <= 0) {
      return { status: 'stable', hi: roundedHi, rul_seconds: null, slope: roundedSlope };
    }
    const capped: number = Math.min(seconds, 365 * 86400);
    return { status: 'degrading', hi: roundedHi, rul_seconds: Math.round(capped), slope: roundedSlope };
  }

  private linearSlope(xs: number[], ys: number[]): number {
    const n: number = xs.length;
    if (n < 2) {
      return 0;
    }
    let sumX: number = 0;
    let sumY: number = 0;
    let sumXX: number = 0;
    let sumXY: number = 0;
    for (let i = 0; i < n; i++) {
      sumX = sumX + xs[i];
      sumY = sumY + ys[i];
      sumXX = sumXX + xs[i] * xs[i];
      sumXY = sumXY + xs[i] * ys[i];
    }
    const denom: number = n * sumXX - sumX * sumX;
    if (Math.abs(denom) < 1e-9) {
      return 0;
    }
    return (n * sumXY - sumX * sumY) / denom;
  }

  // ==================== 告警 ====================

  private evaluateAlarms(dev: DeviceInfo, rt: DeviceRuntime): void {
    if (this.suppressAlarms) {
      return;
    }
    for (const spec of dev.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      const valueText: string = formatValue(p.value, spec.precision);
      const warnTarget: number = spec.direction === 'down' ? p.bandLo : p.bandHi;
      if (p.status === 'danger') {
        const message: string = dev.name + ' ' + spec.name + '=' + valueText + spec.unit +
          ' 超危险线 ' + spec.danger + spec.unit;
        this.addOrUpdateAlarm(dev, p, 'danger', message, spec.danger, null);
        continue;
      }
      if (p.status === 'warn') {
        const beyondWarn: boolean = spec.direction === 'down' ? p.value <= spec.warn : p.value >= spec.warn;
        let message: string = '';
        let threshold: number = warnTarget;
        if (beyondWarn) {
          message = dev.name + ' ' + spec.name + '=' + valueText + spec.unit +
            ' 超警告线 ' + spec.warn + spec.unit;
          threshold = spec.warn;
        } else {
          message = dev.name + ' ' + spec.name + '=' + valueText + spec.unit +
            ' 偏离正常带[' + p.bandLo.toFixed(1) + ',' + p.bandHi.toFixed(1) + ']';
        }
        this.addOrUpdateAlarm(dev, p, 'warn', message, threshold, null);
        continue;
      }
      const timeToWarn: number | null = p.timeToWarn;
      const timeToDanger: number | null = p.timeToDanger;
      if (timeToDanger !== null && timeToDanger > 0 && timeToDanger <= EARLY_WARN_LEAD) {
        const message: string = '预测 ' + dev.name + ' ' + spec.name + ' 约 ' +
          formatDuration(timeToDanger) + ' 后超危险线';
        this.addOrUpdateAlarm(dev, p, 'predict_danger', message, spec.danger, timeToDanger);
      }
      if (timeToWarn !== null && timeToWarn > 0 && timeToWarn <= EARLY_WARN_LEAD) {
        const message: string = '预测 ' + dev.name + ' ' + spec.name + ' 约 ' +
          formatDuration(timeToWarn) + ' 后越出正常带';
        this.addOrUpdateAlarm(dev, p, 'predict_warn', message, warnTarget, timeToWarn);
      }
    }
  }

  private addOrUpdateAlarm(dev: DeviceInfo, p: ParamRuntime, level: string,
                           message: string, threshold: number, timeTo: number | null): void {
    const id: string = level + '|' + dev.device_id + '|' + p.spec.key;
    const existing: AlarmItem | undefined = this.alarmMap.get(id);
    if (existing !== undefined) {
      existing.value = p.value;
      existing.threshold = threshold;
      existing.message = message;
      existing.timestamp = this.lastTs;
      existing.time_to = timeTo;
      return;
    }
    const item: AlarmItem = {
      id: id,
      device_id: dev.device_id,
      device_name: dev.name,
      param: p.spec.name,
      param_key: p.spec.key,
      level: level,
      message: message,
      value: p.value,
      threshold: threshold,
      timestamp: this.lastTs,
      time_to: timeTo,
      status: 'pending',
      handled_at: null
    };
    this.alarmMap.set(id, item);
  }

  private alarmItems(): AlarmItem[] {
    const items: AlarmItem[] = [];
    this.alarmMap.forEach((item: AlarmItem) => {
      items.push(item);
    });
    items.sort((a: AlarmItem, b: AlarmItem): number => b.timestamp - a.timestamp);
    return items;
  }

  // ==================== 展示辅助 ====================

  private deviceStatus(rt: DeviceRuntime): string {
    let hasWarn: boolean = false;
    let hasDanger: boolean = false;
    for (const spec of rt.info.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      if (p.status === 'danger') {
        hasDanger = true;
      } else if (p.status === 'warn') {
        hasWarn = true;
      }
    }
    if (hasDanger || rt.health < 40) {
      return 'danger';
    }
    if (hasWarn || rt.health < 60) {
      return 'warn';
    }
    return 'normal';
  }

  private trendOf(slope: number): string {
    if (Math.abs(slope) < 0.003) {
      return 'flat';
    }
    return slope > 0 ? 'up' : 'down';
  }

  private buildKeyParams(dev: DeviceInfo, rt: DeviceRuntime): KeyParam[] {
    const list: KeyParam[] = [];
    for (const spec of dev.params) {
      if (list.length >= 3) {
        break;
      }
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined) {
        continue;
      }
      list.push({
        name: spec.name,
        text: formatValue(p.value, spec.precision) + spec.unit,
        status: p.status
      });
    }
    return list;
  }

  private summaryOf(dev: DeviceInfo, rt: DeviceRuntime, wantTemp: boolean): string {
    if (wantTemp) {
      for (const spec of dev.params) {
        if (spec.key.indexOf('temp') >= 0) {
          const p: ParamRuntime | undefined = rt.params.get(spec.key);
          if (p !== undefined) {
            return spec.name + ' ' + formatValue(p.value, spec.precision) + spec.unit;
          }
        }
      }
      return '温度 --';
    }
    const p: ParamRuntime | undefined = rt.params.get('vibration');
    if (p === undefined) {
      return '振动 --';
    }
    return '振动 ' + formatValue(p.value, 2) + ' mm/s';
  }

  private buildPredictionLine(rt: DeviceRuntime): PredictionLine | null {
    let best: PredictionLine | null = null;
    for (const spec of rt.info.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined || p.timeToDanger === null || p.timeToDanger <= 0) {
        continue;
      }
      if (best === null || p.timeToDanger < best.seconds) {
        best = {
          paramKey: spec.key,
          paramName: spec.name,
          target: '危险线',
          seconds: Math.round(p.timeToDanger),
          text: '预计 ' + formatDuration(p.timeToDanger) + ' 后越界（' + spec.name + '）'
        };
      }
    }
    if (best !== null) {
      return best;
    }
    for (const spec of rt.info.params) {
      const p: ParamRuntime | undefined = rt.params.get(spec.key);
      if (p === undefined || p.timeToWarn === null || p.timeToWarn <= 0) {
        continue;
      }
      if (best === null || p.timeToWarn < best.seconds) {
        best = {
          paramKey: spec.key,
          paramName: spec.name,
          target: '正常带',
          seconds: Math.round(p.timeToWarn),
          text: '预计 ' + formatDuration(p.timeToWarn) + ' 后越界（' + spec.name + '）'
        };
      }
    }
    return best;
  }

  private rulTextOf(rul: RulInfo): string {
    if (rul.status === 'degrading') {
      return '预计还能运行 ' + formatRul(rul.rul_seconds);
    }
    if (rul.status === 'failed') {
      return '健康度已低于失效线，建议立即检修';
    }
    if (rul.status === 'stable') {
      return '运行稳定，未检出退化趋势';
    }
    return '健康度样本积累中';
  }

  private rulCanHoldOf(rul: RulInfo): string {
    if (rul.status === 'stable') {
      return 'Y';
    }
    if (rul.status === 'failed') {
      return 'N';
    }
    if (rul.status === 'degrading' && rul.rul_seconds !== null) {
      return rul.rul_seconds >= NEXT_MAINTENANCE_SECONDS ? 'Y' : 'N';
    }
    return '—';
  }

  private dataSource(): string {
    const ds: string | undefined = AppStorage.get<string>('dataSource');
    if (ds === undefined || ds.length === 0) {
      return 'Mock';
    }
    return ds;
  }
}
