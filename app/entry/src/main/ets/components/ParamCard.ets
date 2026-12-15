import { ParamView, emptyParamView } from '../common/models/Models';
import {
  AppColors,
  formatValue,
  statusColor,
  statusText,
  trendArrow,
  trendColor
} from '../common/utils/Theme';

/**
 * 参数卡片：名称、当前值+单位、状态色、正常带、趋势箭头、健康度归因小条。
 */
@Component
export struct ParamCard {
  @Prop param: ParamView = emptyParamView();
  tapAction: (key: string) => void = () => {};

  build() {
    Column({ space: 6 }) {
      Row() {
        Text(this.param.name)
          .fontSize(11)
          .fontColor(AppColors.TEXT_SUB)
        Blank()
        Text(this.param.hasFault ? '演示故障' : statusText(this.param.status))
          .fontSize(9)
          .fontColor(this.param.hasFault ? AppColors.PURPLE : statusColor(this.param.status))
      }
      .width('100%')

      Row({ space: 5 }) {
        Text(formatValue(this.param.value, this.param.precision))
          .fontSize(21)
          .fontWeight(FontWeight.Bold)
          .fontColor(statusColor(this.param.status))
        Text(this.param.unit)
          .fontSize(10)
          .fontColor(AppColors.TEXT_MUTED)
          .margin({ top: 7 })
        Blank()
        Text(trendArrow(this.param.trend))
          .fontSize(15)
          .fontColor(trendColor(this.param.trend, this.param.direction))
      }
      .width('100%')

      Text('正常带 [' + this.param.bandLo.toFixed(this.param.precision) + ', ' +
        this.param.bandHi.toFixed(this.param.precision) + ']')
        .fontSize(9)
        .fontColor(AppColors.TEXT_MUTED)

      Row() {
        Row()
          .height(4)
          .layoutWeight(Math.max(1, Math.round(this.param.contributionPct)))
          .backgroundColor(this.param.contributionPct > 0 ? statusColor(this.param.status) : AppColors.BORDER_LIGHT)
          .borderRadius(2)
        Row()
          .height(4)
          .layoutWeight(Math.max(1, 100 - Math.round(this.param.contributionPct)))
          .backgroundColor('#1e293b')
          .borderRadius(2)
      }
      .width('100%')
      .height(4)

      Text('健康度贡献 ' + this.param.contributionPct.toFixed(0) + '%')
        .fontSize(9)
        .fontColor(AppColors.TEXT_MUTED)
    }
    .width('100%')
    .padding(11)
    .backgroundColor(AppColors.CARD_DEEP)
    .borderRadius(10)
    .border({
      width: 1,
      color: this.param.contributionPct > 0 ? statusColor(this.param.status) : AppColors.BORDER
    })
    .onClick(() => {
      this.tapAction(this.param.key);
    })
  }
}