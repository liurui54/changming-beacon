import { statusBg, statusColor } from '../common/utils/Theme';

/**
 * 运行状态徽标：normal / warn / danger。
 */
@Component
export struct StatusBadge {
  @Prop label: string = '';
  @Prop state: string = 'normal';

  build() {
    Text(this.label)
      .fontSize(10)
      .fontColor(statusColor(this.state))
      .backgroundColor(statusBg(this.state))
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .borderRadius(10)
      .border({ width: 1, color: statusColor(this.state) })
  }
}