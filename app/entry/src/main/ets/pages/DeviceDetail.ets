import router from '@ohos.router';
import {
  AlarmItem,
  BandInfo,
  BreakdownItem,
  DeviceDetailData,
  HistoryPoint,
  ParamView,
  PredictionLine,
  emptyDetail
} from '../common/models/Models';
import {
  AppColors,
  formatClock,
  formatRul,
  levelColor,
  levelLabel,
  statusColor
} from '../common/utils/Theme';
import { MonitorStore } from '../service/MonitorStore';
import { HealthRing } from '../components/HealthRing';
import { StatusBadge } from '../components/StatusBadge';
import { ParamCard } from '../components/ParamCard';
import { TrendChart } from '../components/TrendChart';

/**
 * 设备详情（栈页）：健康度大环、参数卡、健康度分解、L1/L2 预测、最近告警、Canvas 趋势、注入故障。
 */
@Entry
@Component
struct DeviceDetail {
  private store: MonitorStore = MonitorStore.getInstance();
  @State deviceId: string = 'FAN-001';
  @State detail: DeviceDetailData = emptyDetail();
  @State breakdownLoss: BreakdownItem[] = [];
  @State selectedParam: string = '';
  @State chartPoints: HistoryPoint[] = [];
  @State chartBandLo: number = 0;
  @State chartBandHi: number = 0;
  @State chartUnit: string = '';
  @State tip: string = '';
  private timerId: number = -1;

  aboutToAppear(): void {
    const id: string | undefined = AppStorage.get<string>('routeDeviceId');
    if (id !== undefined && id.length > 0) {
      this.deviceId = id;
    }
    this.refresh();
    this.timerId = setInterval(() => {
      this.refresh();
    }, 1000);
  }

  aboutToDisappear(): void {
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private refresh(): void {
    this.detail = this.store.getDetail(this.deviceId);
    if (this.selectedParam.length === 0 && this.detail.params.length > 0) {
      this.selectedParam = this.detail.params[0].key;
    }
    const losses: BreakdownItem[] = [];
    for (const item of this.detail.breakdown) {
      if (item.contribution > 0) {
        losses.push(item);
      }
    }
    this.breakdownLoss = losses;
    this.syncChart();
  }

  private syncChart(): void {
    if (this.selectedParam.length === 0) {
      return;
    }
    this.chartPoints = this.store.getHistory(this.deviceId, this.selectedParam, 90);
    const band: BandInfo | null = this.store.getParamBand(this.deviceId, this.selectedParam);
    if (band !== null) {
      this.chartBandLo = band.lo;
      this.chartBandHi = band.hi;
    }
    for (const p of this.detail.params) {
      if (p.key === this.selectedParam) {
        this.chartUnit = p.unit;
      }
    }
  }

  private selectParam(key: string): void {
    this.selectedParam = key;
    this.syncChart();
  }

  private inject(): void {
    const ok: boolean = this.store.injectFault(this.deviceId, this.selectedParam, 2);
    this.tip = ok ? '已注入故障（强度中），观察健康度、倒计时、RUL 与告警变化' : '注入失败，请重试';
    this.refresh();
  }

  private clearFault(): void {
    const ok: boolean = this.store.clearFault(this.deviceId, this.selectedParam);
    this.tip = ok ? '已清除该参数演示故障，历史漂移保留' : '清除失败';
    this.refresh();
  }

  private predictionText(): string {
    const p: PredictionLine | null = this.detail.prediction;
    if (p === null) {
      return '未来 5 分钟无越界预测';
    }
    return p.text;
  }

  private predictionSub(): string {
    const p: PredictionLine | null = this.detail.prediction;
    if (p === null) {
      return '注入故障后观察倒计时出现';
    }
    return '目标 ' + p.target + ' · 剩余 ' + p.seconds.toString() + ' 秒';
  }

  private predictionColor(): string {
    return this.detail.prediction === null ? AppColors.GREEN : AppColors.ORANGE;
  }

  private rulBig(): string {
    if (this.detail.rul.status === 'degrading') {
      return formatRul(this.detail.rul.rul_seconds);
    }
    if (this.detail.rul.status === 'stable') {
      return '稳定';
    }
    if (this.detail.rul.status === 'failed') {
      return '需检修';
    }
    return '采集中';
  }

  private rulColor(): string {
    if (this.detail.rul.status === 'degrading') {
      return AppColors.ORANGE;
    }
    if (this.detail.rul.status === 'stable') {
      return AppColors.GREEN;
    }
    if (this.detail.rul.status === 'failed') {
      return AppColors.RED;
    }
    return AppColors.TEXT_SUB;
  }

  private bandText(): string {
    for (const p of this.detail.params) {
      if (p.key === this.selectedParam) {
        return '正常带 [' + p.bandLo.toFixed(p.precision) + ', ' + p.bandHi.toFixed(p.precision) +
          '] ' + p.unit;
      }
    }
    return '正常带 --';
  }

  private openAlarm(id: string): void {
    AppStorage.setOrCreate('routeAlarmId', id);
    router.pushUrl({ url: 'pages/AlarmHandle' });
  }

  build() {
    Column() {
      this.TopBar()
      Scroll() {
        Column({ space: 14 }) {
          this.HeroCard()
          this.ParamsSection()
          this.BreakdownSection()
          this.PredictionSection()
          this.AlarmsSection()
          this.ChartSection()
          this.ActionsSection()
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG)
  }

  @Builder
  TopBar() {
    Row({ space: 12 }) {
      Text('←')
        .fontSize(22)
        .fontColor(AppColors.TEXT)
        .onClick(() => {
          router.back();
        })
      Column({ space: 2 }) {
        Text('设备详情')
          .fontSize(16)
          .fontColor(AppColors.TEXT)
          .fontWeight(FontWeight.Medium)
        Text(this.detail.name + ' · ' + this.detail.deviceId)
          .fontSize(10)
          .fontColor(AppColors.TEXT_MUTED)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text(this.detail.dataSource === 'Mock' ? 'Mock' : '后端')
        .fontSize(9)
        .fontColor(AppColors.PRIMARY)
        .backgroundColor('#082f49')
        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        .borderRadius(8)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 8 })
  }

  @Builder
  HeroCard() {
    Row({ space: 16 }) {
      HealthRing({ score: this.detail.health, ringSize: 132, strokeWidth: 11, showUnit: true })
      Column({ space: 7 }) {
        Row({ space: 8 }) {
          Text(this.detail.name)
            .fontSize(18)
            .fontColor(AppColors.TEXT)
            .fontWeight(FontWeight.Medium)
          StatusBadge({ label: this.detail.healthText, state: this.detail.healthStatus })
        }
        Text(this.detail.location + ' · 工况负载 ' + this.detail.loadPct.toFixed(1) + '%')
          .fontSize(11)
          .fontColor(AppColors.TEXT_SUB)
        Text('健康度 ' + this.detail.health.toString() + ' 分 · 越界按偏离幅度扣分')
          .fontSize(9)
          .fontColor(AppColors.TEXT_MUTED)
        Text('更新 ' + this.detail.updateTime)
          .fontSize(9)
          .fontColor(AppColors.TEXT_MUTED)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColors.CARD)
    .borderRadius(16)
    .border({ width: 1, color: AppColors.BORDER })
  }

  @Builder
  SectionTitle(title: string, hint: string) {
    Row() {
      Row()
        .width(3)
        .height(14)
        .backgroundColor(AppColors.PRIMARY)
        .borderRadius(2)
      Text(title)
        .fontSize(13)
        .fontColor(AppColors.TEXT)
        .fontWeight(FontWeight.Medium)
        .margin({ left: 8 })
      Blank()
      Text(hint)
        .fontSize(9)
        .fontColor(AppColors.TEXT_MUTED)
    }
    .width('100%')
  }

  @Builder
  ParamsSection() {
    Column({ space: 8 }) {
      this.SectionTitle('参数状态与正常带', '点击参数切换趋势图')
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        ForEach(this.detail.params, (param: ParamView) => {
          Column() {
            ParamCard({
              param: param,
              tapAction: (key: string) => {
                this.selectParam(key);
              }
            })
          }
          .width('48.5%')
          .margin({ bottom: 8 })
        }, (param: ParamView) => param.key)
      }
      .width('100%')
    }
    .width('100%')
  }

  @Builder
  BreakdownSection() {
    Column({ space: 10 }) {
      this.SectionTitle('健康度分解', '各参数对扣分的贡献')
      if (this.breakdownLoss.length === 0) {
        Text('各参数均在正常带内，健康度无扣分')
          .fontSize(11)
          .fontColor(AppColors.GREEN)
      } else {
        ForEach(this.breakdownLoss, (item: BreakdownItem) => {
          Column({ space: 5 }) {
            Row() {
              Text(item.name)
                .fontSize(11)
                .fontColor(AppColors.TEXT_SUB)
              Blank()
              Text('-' + item.contribution.toFixed(1) + ' 分 · ' + item.percent.toFixed(0) + '%')
                .fontSize(10)
                .fontColor(statusColor(item.status))
            }
            .width('100%')
            Row() {
              Row()
                .height(6)
                .layoutWeight(Math.max(1, Math.round(item.percent)))
                .backgroundColor(statusColor(item.status))
                .borderRadius(3)
              Row()
                .height(6)
                .layoutWeight(Math.max(1, 100 - Math.round(item.percent)))
                .backgroundColor('#1e293b')
                .borderRadius(3)
            }
            .width('100%')
          }
          .width('100%')
        }, (item: BreakdownItem) => item.key)
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(14)
    .border({ width: 1, color: AppColors.BORDER })
  }

  @Builder
  PredictionSection() {
    Column({ space: 10 }) {
      this.SectionTitle('预测与剩余寿命', 'L1 越界倒计时 / L2 RUL')
      Row({ space: 10 }) {
        Column({ space: 5 }) {
          Text('L1 预计越界倒计时')
            .fontSize(10)
            .fontColor(AppColors.TEXT_MUTED)
          Text(this.predictionText())
            .fontSize(12)
            .fontColor(this.predictionColor())
            .fontWeight(FontWeight.Medium)
          Text(this.predictionSub())
            .fontSize(9)
            .fontColor(AppColors.TEXT_MUTED)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .padding(12)
        .backgroundColor(AppColors.CARD_DEEP)
        .borderRadius(10)

        Column({ space: 5 }) {
          Text('L2 剩余寿命 RUL')
            .fontSize(10)
            .fontColor(AppColors.TEXT_MUTED)
          Text(this.rulBig())
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.rulColor())
          Text('撑到下次检修(7天)：' + this.detail.rulCanHold)
            .fontSize(9)
            .fontColor(AppColors.TEXT_MUTED)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .padding(12)
        .backgroundColor(AppColors.CARD_DEEP)
        .borderRadius(10)
      }
      .width('100%')
      Text(this.detail.rulText)
        .fontSize(10)
        .fontColor(AppColors.TEXT_SUB)
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(14)
    .border({ width: 1, color: AppColors.BORDER })
  }

  @Builder
  AlarmsSection() {
    Column({ space: 9 }) {
      this.SectionTitle('最近告警', '前 3 条 · 点击处置')
      if (this.detail.alarms.length === 0) {
        Text('暂无告警')
          .fontSize(11)
          .fontColor(AppColors.TEXT_MUTED)
      } else {
        ForEach(this.detail.alarms, (alarm: AlarmItem) => {
          Row({ space: 8 }) {
            Column()
              .width(3)
              .height(30)
              .backgroundColor(levelColor(alarm.level))
              .borderRadius(2)
            Column({ space: 3 }) {
              Text(levelLabel(alarm.level) + ' · ' + alarm.param)
                .fontSize(11)
                .fontColor(levelColor(alarm.level))
              Text(alarm.message)
                .fontSize(9)
                .fontColor(AppColors.TEXT_SUB)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Text(formatClock(alarm.timestamp))
              .fontSize(9)
              .fontColor(AppColors.TEXT_MUTED)
          }
          .width('100%')
          .padding(9)
          .backgroundColor(AppColors.CARD_DEEP)
          .borderRadius(8)
          .onClick(() => {
            this.openAlarm(alarm.id);
          })
        }, (alarm: AlarmItem) => alarm.id)
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(14)
    .border({ width: 1, color: AppColors.BORDER })
  }

  @Builder
  ChartSection() {
    Column({ space: 8 }) {
      this.SectionTitle('历史趋势', '折线 + 正常带上下限虚线')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.detail.params, (param: ParamView) => {
          Text(param.name)
            .fontSize(9)
            .fontColor(this.selectedParam === param.key ? AppColors.BG : AppColors.TEXT_SUB)
            .backgroundColor(this.selectedParam === param.key ? AppColors.PRIMARY : AppColors.CARD_DEEP)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .borderRadius(10)
            .margin({ right: 6, bottom: 6 })
            .onClick(() => {
              this.selectParam(param.key);
            })
        }, (param: ParamView) => param.key)
      }
      .width('100%')

      TrendChart({
        points: this.chartPoints,
        bandLo: this.chartBandLo,
        bandHi: this.chartBandHi,
        unit: this.chartUnit,
        accent: AppColors.PRIMARY
      })

      Text(this.bandText())
        .fontSize(9)
        .fontColor(AppColors.TEXT_MUTED)
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(14)
    .border({ width: 1, color: AppColors.BORDER })
  }

  @Builder
  ActionsSection() {
    Column({ space: 10 }) {
      if (this.tip.length > 0) {
        Text(this.tip)
          .fontSize(10)
          .fontColor(AppColors.YELLOW)
          .width('100%')
      }
      Row({ space: 10 }) {
        Button('注入故障(演示)')
          .layoutWeight(1)
          .height(42)
          .fontSize(12)
          .backgroundColor(this.store.hasFault(this.deviceId, this.selectedParam) ? AppColors.ORANGE : AppColors.PRIMARY)
          .fontColor(AppColors.BG)
          .onClick(() => {
            this.inject();
          })
        Button('清除故障')
          .layoutWeight(1)
          .height(42)
          .fontSize(12)
          .backgroundColor(AppColors.CARD_DEEP)
          .fontColor(AppColors.TEXT_SUB)
          .border({ width: 1, color: AppColors.BORDER })
          .onClick(() => {
            this.clearFault();
          })
      }
      .width('100%')
      Text('注入后，Mock 引擎会让该参数向危险方向漂移并生成分级告警。')
        .fontSize(9)
        .fontColor(AppColors.TEXT_MUTED)
        .width('100%')
    }
    .width('100%')
  }
}