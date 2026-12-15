import { AppColors } from '../common/utils/Theme';
import { AlarmTab } from '../components/tabs/AlarmTab';
import { OverviewTab } from '../components/tabs/OverviewTab';
import { SettingsTab } from '../components/tabs/SettingsTab';

/**
 * 应用入口：底部 3 Tab（总览 / 告警 / 设置）。
 * 设备详情、告警处置为 router 栈页面。
 */
@Entry
@Component
struct Index {
  @State currentIndex: number = 0;

  @Builder
  TabBarItem(title: string, index: number) {
    Column({ space: 4 }) {
      Text(title)
        .fontSize(13)
        .fontColor(this.currentIndex === index ? AppColors.PRIMARY : AppColors.TEXT_MUTED)
        .fontWeight(this.currentIndex === index ? FontWeight.Medium : FontWeight.Normal)
      Row()
        .width(18)
        .height(3)
        .borderRadius(2)
        .backgroundColor(this.currentIndex === index ? AppColors.PRIMARY : '#00000000')
    }
    .width('100%')
    .height(52)
    .justifyContent(FlexAlign.Center)
  }

  build() {
    Column() {
      Tabs({ barPosition: BarPosition.End }) {
        TabContent() {
          OverviewTab()
        }
        .tabBar(this.TabBarItem('总览', 0))

        TabContent() {
          AlarmTab()
        }
        .tabBar(this.TabBarItem('告警', 1))

        TabContent() {
          SettingsTab()
        }
        .tabBar(this.TabBarItem('设置', 2))
      }
      .onChange((index: number) => {
        this.currentIndex = index;
      })
      .barHeight(56)
      .barBackgroundColor(AppColors.CARD)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG)
  }
}