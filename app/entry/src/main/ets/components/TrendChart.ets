import { HistoryPoint } from '../common/models/Models';
import { AppColors } from '../common/utils/Theme';

/**
 * 纯 Canvas 自绘折线图：数值折线 + 正常带上下限虚线 + 正常带浅色填充。
 * 不引入第三方图表库。
 */
@Component
export struct TrendChart {
  @Prop @Watch('onDataChanged') points: HistoryPoint[] = [];
  @Prop bandLo: number = 0;
  @Prop bandHi: number = 0;
  @Prop unit: string = '';
  @Prop accent: string = '#38bdf8';

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private ready: boolean = false;

  private onDataChanged(propName: string): void {
    this.drawChart();
  }

  private yOf(value: number, minV: number, maxV: number, top: number, plotH: number): number {
    const span: number = Math.max(maxV - minV, 0.0001);
    return top + plotH * (1 - (value - minV) / span);
  }

  private precisionOf(minV: number, maxV: number): number {
    const span: number = maxV - minV;
    if (span > 20) {
      return 0;
    }
    if (span > 2) {
      return 1;
    }
    return 2;
  }

  private drawChart(): void {
    if (!this.ready || this.points.length < 2) {
      return;
    }
    const w: number = this.ctx.width;
    const h: number = this.ctx.height;
    if (w <= 0 || h <= 0) {
      return;
    }

    const left: number = 38;
    const right: number = 12;
    const top: number = 14;
    const bottom: number = 24;
    const plotW: number = Math.max(w - left - right, 10);
    const plotH: number = Math.max(h - top - bottom, 10);

    let minV: number = this.bandLo;
    let maxV: number = this.bandHi;
    for (const point of this.points) {
      minV = Math.min(minV, point.value);
      maxV = Math.max(maxV, point.value);
    }
    if (maxV - minV < 0.001) {
      maxV = minV + 1;
    }
    const padV: number = (maxV - minV) * 0.15;
    minV = minV - padV;
    maxV = maxV + padV;

    this.ctx.clearRect(0, 0, w, h);
    this.ctx.fillStyle = AppColors.BG;
    this.ctx.fillRect(0, 0, w, h);

    const yHi: number = this.yOf(this.bandHi, minV, maxV, top, plotH);
    const yLo: number = this.yOf(this.bandLo, minV, maxV, top, plotH);
    this.ctx.fillStyle = 'rgba(74,222,128,0.08)';
    this.ctx.fillRect(left, Math.min(yHi, yLo), plotW, Math.max(Math.abs(yLo - yHi), 0));

    this.ctx.strokeStyle = AppColors.BORDER;
    this.ctx.lineWidth = 1;
    for (let i = 0; i <= 3; i++) {
      const gy: number = top + plotH * i / 3;
      this.ctx.beginPath();
      this.ctx.moveTo(left, gy);
      this.ctx.lineTo(left + plotW, gy);
      this.ctx.stroke();
    }

    this.ctx.setLineDash([5, 4]);
    this.ctx.strokeStyle = AppColors.RED;
    this.ctx.beginPath();
    this.ctx.moveTo(left, yHi);
    this.ctx.lineTo(left + plotW, yHi);
    this.ctx.stroke();
    this.ctx.strokeStyle = AppColors.GREEN;
    this.ctx.beginPath();
    this.ctx.moveTo(left, yLo);
    this.ctx.lineTo(left + plotW, yLo);
    this.ctx.stroke();
    this.ctx.setLineDash([]);

    this.ctx.strokeStyle = this.accent;
    this.ctx.lineWidth = 2;
    this.ctx.beginPath();
    for (let i = 0; i < this.points.length; i++) {
      const px: number = left + plotW * i / (this.points.length - 1);
      const py: number = this.yOf(this.points[i].value, minV, maxV, top, plotH);
      if (i === 0) {
        this.ctx.moveTo(px, py);
      } else {
        this.ctx.lineTo(px, py);
      }
    }
    this.ctx.stroke();

    const lastValue: number = this.points[this.points.length - 1].value;
    const lastY: number = this.yOf(lastValue, minV, maxV, top, plotH);
    this.ctx.fillStyle = this.accent;
    this.ctx.beginPath();
    this.ctx.arc(left + plotW, lastY, 3, 0, Math.PI * 2);
    this.ctx.fill();

    const precision: number = this.precisionOf(minV, maxV);
    this.ctx.fillStyle = AppColors.TEXT_MUTED;
    this.ctx.font = '10px sans-serif';
    this.ctx.fillText(maxV.toFixed(precision), 2, top + 6);
    this.ctx.fillText(minV.toFixed(precision), 2, top + plotH);
    this.ctx.fillStyle = this.accent;
    this.ctx.fillText(lastValue.toFixed(precision) + this.unit, left, top + 10);
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height(210)
      .backgroundColor(AppColors.BG)
      .onReady(() => {
        this.ready = true;
        this.drawChart();
      })
  }
}