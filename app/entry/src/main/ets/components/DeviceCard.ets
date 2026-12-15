import { KeyParam, OverviewDevice, emptyOverviewDevice } from '../common/models/Models';
import { AppColors, statusBg, statusColor } from '../common/utils/Theme';
import { HealthRing } from './HealthRing';
import { StatusBadge } from './StatusBadge';

/**
 * 总览设备卡片：设备名/编号/位置 + 健康度环 + 状态徽标 + 关键参数 + 负载 + 告警数。
 */
@Component
export struct DeviceCard {
  @Prop device: OverviewDevice = emptyOverviewDevice();
  tapAction: (deviceId: string) => void = () => {};

  build() {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        HealthRing({ score: this.device.health, ringSize: 76, strokeWidth: 7 })
        Column({ space: 5 }) {
          Row({ space: 8 }) {
            Text(this.device.name)
              .fontSize(17)
              .fontColor(AppColors.TEXT)
              .fontWeight(FontWeight.Medium)
            StatusBadge({ label: this.device.statusText, state: this.device.status })
            Blank()
            Text(this.device.health.toString() + ' 分')
              .fontSize(11)
              .fontColor(statusColor(this.device.status))
          }
          .width('100%')

          Text(this.device.deviceId + ' · ' + this.device.location)
            .fontSize(10)
            .fontColor(AppColors.TEXT_MUTED)

          Row({ space: 12 }) {
            Text(this.device.temps)
              .fontSize(11)
              .fontColor(AppColors.TEXT_SUB)
            Text(this.device.vib)
              .fontSize(11)
              .fontColor(AppColors.TEXT_SUB)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')

      Row({ space: 6 }) {
        Text('工况负载')
          .fontSize(10)
          .fontColor(AppColors.TEXT_MUTED)
        Text(this.device.loadPct.toFixed(1) + '%')
          .fontSize(10)
          .fontColor(AppColors.PRIMARY)
        Blank()
        Text('未处理告警 ' + this.device.alarmCount.toString())
          .fontSize(10)
          .fontColor(this.device.alarmCount > 0 ? AppColors.RED : AppColors.TEXT_MUTED)
      }
      .width('100%')

      Row({ space: 6 }) {
        ForEach(this.device.keyParams, (item: KeyParam) => {
          Text(item.name + ' ' + item.text)
            .fontSize(9)
            .fontColor(statusColor(item.status))
            .backgroundColor(statusBg(item.status))
            .padding({ left: 7, right: 7, top: 3, bottom: 3 })
            .borderRadius(6)
        }, (item: KeyParam) => item.name)
      }
      .width('100%')
    }
    .padding(14)
    .backgroundColor(AppColors.CARD)
    .borderRadius(16)
    .border({ width: 1, color: AppColors.BORDER })
    .onClick(() => {
      this.tapAction(this.device.deviceId);
    })
  }
}