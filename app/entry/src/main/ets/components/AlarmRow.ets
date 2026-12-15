import { AlarmItem, emptyAlarm } from '../common/models/Models';
import {
  AppColors,
  alarmStatusColor,
  alarmStatusLabel,
  formatDateTime,
  formatValue,
  levelBg,
  levelColor,
  levelLabel
} from '../common/utils/Theme';

/**
 * 告警列表条目：级别色条、设备/参数、消息、时间、处置状态。
 */
@Component
export struct AlarmRow {
  @Prop alarm: AlarmItem = emptyAlarm();
  tapAction: (id: string) => void = () => {};

  build() {
    Row({ space: 10 }) {
      Column()
        .width(4)
        .height(54)
        .backgroundColor(levelColor(this.alarm.level))
        .borderRadius(2)

      Column({ space: 5 }) {
        Row({ space: 6 }) {
          Text(levelLabel(this.alarm.level))
            .fontSize(9)
            .fontColor(levelColor(this.alarm.level))
            .backgroundColor(levelBg(this.alarm.level))
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(6)
          Text(this.alarm.device_name + ' · ' + this.alarm.param)
            .fontSize(12)
            .fontColor(AppColors.TEXT)
            .layoutWeight(1)
          Text(formatDateTime(this.alarm.timestamp))
            .fontSize(9)
            .fontColor(AppColors.TEXT_MUTED)
        }
        .width('100%')

        Text(this.alarm.message)
          .fontSize(10)
          .fontColor(AppColors.TEXT_SUB)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Row({ space: 8 }) {
          Text('当前 ' + formatValue(this.alarm.value, 2) + ' / 阈值 ' +
            formatValue(this.alarm.threshold, 2))
            .fontSize(9)
            .fontColor(AppColors.TEXT_MUTED)
          Blank()
          Text(alarmStatusLabel(this.alarm.status))
            .fontSize(9)
            .fontColor(alarmStatusColor(this.alarm.status))
        }
        .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .padding(12)
    .backgroundColor(AppColors.CARD)
    .borderRadius(12)
    .border({ width: 1, color: AppColors.BORDER })
    .onClick(() => {
      this.tapAction(this.alarm.id);
    })
  }
}