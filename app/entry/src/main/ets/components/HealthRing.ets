import { AppColors, healthColor } from '../common/utils/Theme';

/**
 * 健康度环形指标：0-100，按分数变色（>80绿 / 60-80黄 / 40-60橙 / <40红）。
 */
@Component
export struct HealthRing {
  @Prop score: number = 0;
  @Prop ringSize: number = 84;
  @Prop strokeWidth: number = 8;
  @Prop showUnit: boolean = false;

  build() {
    Stack() {
      Progress({ value: this.score, type: ProgressType.Ring })
        .width(this.ringSize)
        .height(this.ringSize)
        .color(healthColor(this.score))
        .backgroundColor('#1e293b')
        .style({ strokeWidth: this.strokeWidth })
      Column({ space: 1 }) {
        Text(Math.round(this.score).toString())
          .fontSize(this.ringSize * 0.3)
          .fontWeight(FontWeight.Bold)
          .fontColor(healthColor(this.score))
        if (this.showUnit) {
          Text('分')
            .fontSize(this.ringSize * 0.12)
            .fontColor(AppColors.TEXT_MUTED)
        }
      }
    }
    .width(this.ringSize)
    .height(this.ringSize)
  }
}