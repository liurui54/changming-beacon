/**
 * 深色工业风配色与展示格式化工具。
 */
export class AppColors {
  static readonly BG: string = '#0b1220';
  static readonly CARD: string = '#111827';
  static readonly CARD_DEEP: string = '#0f172a';
  static readonly BORDER: string = '#1f2937';
  static readonly BORDER_LIGHT: string = '#334155';
  static readonly PRIMARY: string = '#38bdf8';
  static readonly GREEN: string = '#4ade80';
  static readonly YELLOW: string = '#fbbf24';
  static readonly ORANGE: string = '#fb923c';
  static readonly RED: string = '#f87171';
  static readonly BLUE: string = '#60a5fa';
  static readonly PURPLE: string = '#c084fc';
  static readonly TEXT: string = '#e2e8f0';
  static readonly TEXT_SUB: string = '#94a3b8';
  static readonly TEXT_MUTED: string = '#64748b';
}

export function healthColor(score: number): string {
  if (score > 80) {
    return AppColors.GREEN;
  }
  if (score >= 60) {
    return AppColors.YELLOW;
  }
  if (score >= 40) {
    return AppColors.ORANGE;
  }
  return AppColors.RED;
}

export function healthBg(score: number): string {
  if (score > 80) {
    return '#052e16';
  }
  if (score >= 60) {
    return '#3f2d05';
  }
  if (score >= 40) {
    return '#3a1c07';
  }
  return '#3f0a0a';
}

export function healthLabel(score: number): string {
  if (score > 80) {
    return '健康';
  }
  if (score >= 60) {
    return '注意';
  }
  if (score >= 40) {
    return '预警';
  }
  return '危险';
}

export function healthStatus(score: number): string {
  if (score > 80) {
    return 'normal';
  }
  if (score >= 60) {
    return 'warn';
  }
  return 'danger';
}

export function statusColor(status: string): string {
  if (status === 'danger') {
    return AppColors.RED;
  }
  if (status === 'warn') {
    return AppColors.YELLOW;
  }
  return AppColors.GREEN;
}

export function statusBg(status: string): string {
  if (status === 'danger') {
    return '#450a0a';
  }
  if (status === 'warn') {
    return '#422006';
  }
  return '#14532d';
}

export function statusText(status: string): string {
  if (status === 'danger') {
    return '危险';
  }
  if (status === 'warn') {
    return '注意';
  }
  return '正常';
}

export function levelColor(level: string): string {
  if (level === 'predict_warn') {
    return AppColors.BLUE;
  }
  if (level === 'warn') {
    return AppColors.YELLOW;
  }
  if (level === 'predict_danger') {
    return AppColors.PURPLE;
  }
  return AppColors.RED;
}

export function levelBg(level: string): string {
  if (level === 'predict_warn') {
    return '#172554';
  }
  if (level === 'warn') {
    return '#422006';
  }
  if (level === 'predict_danger') {
    return '#3b0764';
  }
  return '#450a0a';
}

/** 告警级别中文映射：predict_warn→观看、warn→警告、predict_danger/danger→紧急 */
export function levelLabel(level: string): string {
  if (level === 'predict_warn') {
    return '观看';
  }
  if (level === 'warn') {
    return '警告';
  }
  return '紧急';
}

/** 筛选分组：watch / warn / urgent */
export function levelGroup(level: string): string {
  if (level === 'predict_warn') {
    return 'watch';
  }
  if (level === 'warn') {
    return 'warn';
  }
  return 'urgent';
}

export function alarmStatusLabel(status: string): string {
  if (status === 'handled') {
    return '已处理';
  }
  if (status === 'ignored') {
    return '已忽略';
  }
  return '未处理';
}

export function alarmStatusColor(status: string): string {
  if (status === 'handled') {
    return AppColors.GREEN;
  }
  if (status === 'ignored') {
    return AppColors.TEXT_MUTED;
  }
  return AppColors.YELLOW;
}

export function formatValue(value: number, precision: number): string {
  return value.toFixed(precision);
}

function pad2(value: number): string {
  if (value < 10) {
    return '0' + value.toString();
  }
  return value.toString();
}

export function formatClock(ts: number): string {
  if (ts <= 0) {
    return '--';
  }
  const d: Date = new Date(ts * 1000);
  return pad2(d.getHours()) + ':' + pad2(d.getMinutes()) + ':' + pad2(d.getSeconds());
}

export function formatDateTime(ts: number): string {
  if (ts <= 0) {
    return '--';
  }
  const d: Date = new Date(ts * 1000);
  return pad2(d.getMonth() + 1) + '-' + pad2(d.getDate()) + ' ' +
    pad2(d.getHours()) + ':' + pad2(d.getMinutes()) + ':' + pad2(d.getSeconds());
}

export function formatDuration(sec: number | null): string {
  if (sec === null || sec < 0) {
    return '—';
  }
  const s: number = Math.round(sec);
  if (s < 60) {
    return s.toString() + ' 秒';
  }
  if (s < 3600) {
    const m: number = Math.floor(s / 60);
    const r: number = s % 60;
    if (r > 0) {
      return m.toString() + ' 分 ' + r.toString() + ' 秒';
    }
    return m.toString() + ' 分钟';
  }
  if (s < 86400) {
    const h: number = Math.floor(s / 3600);
    const m: number = Math.floor((s % 3600) / 60);
    return h.toString() + ' 小时 ' + m.toString() + ' 分';
  }
  const d: number = s / 86400;
  return d.toFixed(1) + ' 天';
}

export function formatRul(sec: number | null): string {
  if (sec === null || sec < 0) {
    return '—';
  }
  if (sec >= 86400) {
    return (sec / 86400).toFixed(1) + ' 天';
  }
  if (sec >= 3600) {
    return (sec / 3600).toFixed(1) + ' 小时';
  }
  if (sec >= 60) {
    return Math.floor(sec / 60).toString() + ' 分钟';
  }
  return Math.round(sec).toString() + ' 秒';
}

export function trendArrow(trend: string): string {
  if (trend === 'up') {
    return '↑';
  }
  if (trend === 'down') {
    return '↓';
  }
  return '→';
}

export function trendColor(trend: string, direction: string): string {
  if (trend === 'flat') {
    return AppColors.TEXT_MUTED;
  }
  const isRising: boolean = trend === 'up';
  const isWorse: boolean = (direction === 'up' && isRising) || (direction === 'down' && !isRising);
  return isWorse ? AppColors.ORANGE : AppColors.PRIMARY;
}