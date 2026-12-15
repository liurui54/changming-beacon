import router from '@ohos.router';
import {
  AlarmItem,
  BandInfo,
  DeviceInfo,
  HistoryPoint,
  ParamSpec,
  emptyAlarm
} from '../common/models/Models';
import {
  AppColors,
  alarmStatusColor,
  alarmStatusLabel,
  formatDateTime,
  formatDuration,
  formatValue,
  levelBg,
  levelColor,
  levelLabel
} from '../common/utils/Theme';
import { SopItem, sopFor } from '../common/utils/Sop';
import { MonitorStore } from '../service/MonitorStore';
import { TrendChart } from '../components/TrendChart';

/**
 * 告警处置（栈页）：完整信息 + 按参数类型的 SOP + 标记已处理/忽略 + 关联趋势。
 */
@Entry
@Component
struct AlarmHandle {
  private store: MonitorStore = MonitorStore.getInstance();
  @State alarm: AlarmItem = emptyAlarm();
  @State found: boolean = false;
  @State statusValue: string = 'pending';
  @State historyPoints: HistoryPoint[] = [];
  @State historyBandLo: number = 0;
  @State historyBandHi: number = 0;
  @State historyUnit: string = '';
  @State tip: string = '';

  aboutToAppear(): void {
    const id: string | undefined = AppStorage.get<string>('routeAlarmId');
    if (id === undefined || id.length === 0) {
      return;
    }
    const alarm: AlarmItem | null = this.store.getAlarmById(id);
    if (alarm === null) {
      return;
    }
    this.alarm = alarm;
    this.found = true;
    this.statusValue = alarm.status;
    this.historyPoints = this.store.getHistory(alarm.device_id, alarm.param_key, 90);
    const band: BandInfo | null = this.store.getParamBand(alarm.device_id, alarm.param_key);
    if (band !== null) {
      this.historyBandLo = band.lo;
      this.historyBandHi = band.hi;
    }
    this.historyUnit = this.unitOf(alarm);
  }

  private specOf(alarm: AlarmItem): ParamSpec | null {
    const dev: DeviceInfo | null = this.store.getDevice(alarm.device_id);
    if (dev === null) {
      return null;
    }
    for (const spec of dev.params) {
      if (spec.key === alarm.param_key) {
        return spec;
      }
    }
    return null;
  }

  private unitOf(alarm: AlarmItem): string {
    const spec: ParamSpec | null = this.specOf(alarm);
    return spec === null ? '' : spec.unit;
  }

  private precisionOf(alarm: AlarmItem): number {
    const spec: ParamSpec | null = this.specOf(alarm);
    return spec === null ? 2 : spec.precision;
  }

  private valueText(): string {
    return formatValue(this.alarm.value, this.precisionOf(this.alarm)) + this.unitOf(this.alarm);
  }

  private thresholdText(): string {
    return formatValue(this.alarm.threshold, this.precisionOf(this.alarm)) + this.unitOf(this.alarm);
  }

  private timeToText(): string {
    if (this.alarm.time_to === null) {
      return '—';
    }
    return formatDuration(this.alarm.time_to) + ' 后';
  }

  private handle(status: string): void {
    const ok: boolean = this.store.setAlarmStatus(this.alarm.id, status);
    if (!ok) {
      this.tip = '处置失败，告警可能已归档';
      return;
    }
    this.alarm.status = status;
    this.statusValue = status;
    this.tip = status === 'handled' ? '已标记处理，返回列表可查看状态' : '已忽略该告警';
  }

  private openDevice(): void {
    AppStorage.setOrCreate('routeDeviceId', this.alarm.device_id);
    router.pushUrl({ url: 'pages/DeviceDetail' });
  }

  build() {
    Column() {
      this.TopBar()
      if (!this.found) {
        Column({ space: 12 }) {
          Text('告警不存在或已归档')
            .fontSize(16)
            .fontColor(AppColors.TEXT_SUB)
          Button('返回列表')
            .height(40)
            .fontSize(12)
            .backgroundColor(AppColors.PRIMARY)
            .fontColor(AppColors.BG)
            .onClick(() => {
              router.back();
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll() {
          Column({ space: 14 }) {
            this.LevelCard()
            this.InfoCard()
            this.SopCard()
            this.ChartCard()
            this.ActionCard()
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 10, bottom: 24 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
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
        Text('告警处置')
          .fontSize(16)
          .fontColor(AppColors.TEXT)
          .fontWeight(FontWeight.Medium)
        Text(this.found ? this.alarm.device_name + ' · ' + this.alarm.param : '记录不可用')
          .fontSize(10)
          .fontColor(AppColors.TEXT_MUTED)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 8 })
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
  LevelCard() {
    Row({ space: 12 }) {
      Column({ space: 2 }) {
        Text(levelLabel(this.alarm.level))
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(levelColor(this.alarm.level))
        Text(this.alarm.level)
          .fontSize(8)
          .fontColor(AppColors.TEXT_MUTED)
      }
      .alignItems(HorizontalAlign.Start)
      .width(74)

      Column({ space: 5 }) {
        Text(this.alarm.message)
          .fontSize(12)
          .fontColor(AppColors.TEXT)
          .width('100%')
        Row({ space: 8 }) {
          Text('处置状态：' + alarmStatusLabel(this.statusValue))
            .fontSize(10)
            .fontColor(alarmStatusColor(this.statusValue))
          Text('发生 ' + formatDateTime(this.alarm.timestamp))
            .fontSize(9)
            .fontColor(AppColors.TEXT_MUTED)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .padding(14)
    .backgroundColor(levelBg(this.alarm.level))
    .borderRadius(14)
    .border({ width: 1, color: levelColor(this.alarm.level) })
  }

  @Builder
  InfoRow(label: string, value: string, color: string) {
    Row() {
      Text(label)
        .fontSize(10)
        .fontColor(AppColors.TEXT_MUTED)
        .width(92)
      Text(value)
        .fontSize(11)
        .fontColor(color)
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  InfoCard() {
    Column({ space: 2 }) {
      this.SectionTitle('完整信息', '与后端告警字段对齐')
      this.InfoRow('级别', levelLabel(this.alarm.level) + ' · ' + this.alarm.level, levelColor(this.alarm.level))
      this.InfoRow('设备', this.alarm.device_name + ' · ' + this.alarm.device_id, AppColors.TEXT)
      this.InfoRow('参数', this.alarm.param + '（' + this.alarm.param_key + '）', AppColors.TEXT)
      this.InfoRow('当前值', this.valueText(), AppColors.RED)
      this.InfoRow('阈值', this.thresholdText(), AppColors.YELLOW)
      this.InfoRow('发生时间', formatDateTime(this.alarm.timestamp), AppColors.TEXT_SUB)
      this.InfoRow('预计越界', this.timeToText(), AppColors.ORANGE)
      this.InfoRow('处置状态', alarmStatusLabel(this.statusValue), alarmStatusColor(this.statusValue))
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(14)
    .border({ width: 1, color: AppColors.BORDER })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  SopCard() {
    Column({ space: 9 }) {
      this.SectionTitle('处置建议 SOP', '按参数类型生成')
      ForEach(sopFor(this.alarm.param_key), (item: SopItem, index: number) => {
        Row({ space: 8 }) {
          Text((index + 1).toString())
            .fontSize(9)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.BG)
            .width(18)
            .height(18)
            .textAlign(TextAlign.Center)
            .backgroundColor(AppColors.PRIMARY)
            .borderRadius(9)
          Column({ space: 2 }) {
            Text(item.title)
              .fontSize(11)
              .fontColor(AppColors.TEXT)
              .fontWeight(FontWeight.Medium)
            Text(item.detail)
              .fontSize(10)
              .fontColor(AppColors.TEXT_SUB)
              .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
      }, (item: SopItem) => item.title)
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(14)
    .border({ width: 1, color: AppColors.BORDER })
  }

  @Builder
  ChartCard() {
    Column({ space: 8 }) {
      this.SectionTitle('参数趋势', '最近 90 个采样点')
      TrendChart({
        points: this.historyPoints,
        bandLo: this.historyBandLo,
        bandHi: this.historyBandHi,
        unit: this.historyUnit,
        accent: levelColor(this.alarm.level)
      })
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(14)
    .border({ width: 1, color: AppColors.BORDER })
  }

  @Builder
  ActionCard() {
    Column({ space: 10 }) {
      if (this.tip.length > 0) {
        Text(this.tip)
          .fontSize(10)
          .fontColor(AppColors.YELLOW)
          .width('100%')
      }
      Row({ space: 10 }) {
        Button('标记已处理')
          .layoutWeight(1)
          .height(42)
          .fontSize(12)
          .backgroundColor(AppColors.GREEN)
          .fontColor(AppColors.BG)
          .onClick(() => {
            this.handle('handled');
          })
        Button('忽略')
          .layoutWeight(1)
          .height(42)
          .fontSize(12)
          .backgroundColor(AppColors.CARD_DEEP)
          .fontColor(AppColors.TEXT_SUB)
          .border({ width: 1, color: AppColors.BORDER })
          .onClick(() => {
            this.handle('ignored');
          })
      }
      .width('100%')
      Button('查看设备详情')
        .width('100%')
        .height(38)
        .fontSize(12)
        .backgroundColor('#082f49')
        .fontColor(AppColors.PRIMARY)
        .onClick(() => {
          this.openDevice();
        })
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(14)
    .border({ width: 1, color: AppColors.BORDER })
  }
}