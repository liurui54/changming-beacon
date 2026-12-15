import router from '@ohos.router';
import { AlarmItem } from '../../common/models/Models';
import { AppColors, levelGroup } from '../../common/utils/Theme';
import { MonitorStore } from '../../service/MonitorStore';
import { AlarmRow } from '../AlarmRow';

/**
 * 告警 Tab：全部 / 观看 / 警告 / 紧急 分级筛选 + 告警列表 + 空态。
 */
@Component
export struct AlarmTab {
  private store: MonitorStore = MonitorStore.getInstance();
  @State alarms: AlarmItem[] = [];
  @State filter: string = 'all';
  @State isRefreshing: boolean = false;
  private timerId: number = -1;

  aboutToAppear(): void {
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
    const all: AlarmItem[] = this.store.getAlarmList();
    if (this.filter === 'all') {
      this.alarms = all;
      return;
    }
    const filtered: AlarmItem[] = [];
    for (const alarm of all) {
      if (levelGroup(alarm.level) === this.filter) {
        filtered.push(alarm);
      }
    }
    this.alarms = filtered;
  }

  private setFilter(value: string): void {
    this.filter = value;
    this.refresh();
  }

  private openAlarm(id: string): void {
    AppStorage.setOrCreate('routeAlarmId', id);
    router.pushUrl({ url: 'pages/AlarmHandle' });
  }

  private pendingCount(): number {
    const all: AlarmItem[] = this.store.getAlarmList();
    let count: number = 0;
    for (const alarm of all) {
      if (alarm.status === 'pending') {
        count = count + 1;
      }
    }
    return count;
  }

  private urgentCount(): number {
    const all: AlarmItem[] = this.store.getAlarmList();
    let count: number = 0;
    for (const alarm of all) {
      if (alarm.status === 'pending' && levelGroup(alarm.level) === 'urgent') {
        count = count + 1;
      }
    }
    return count;
  }

  build() {
    Column() {
      this.HeaderPanel()
      this.FilterBar()
      if (this.alarms.length === 0) {
        Column({ space: 8 }) {
          Text('暂无告警')
            .fontSize(16)
            .fontColor(AppColors.TEXT_SUB)
          Text('当前筛选条件下没有告警事件')
            .fontSize(10)
            .fontColor(AppColors.TEXT_MUTED)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Refresh({ refreshing: $$this.isRefreshing }) {
          List({ space: 10 }) {
            ForEach(this.alarms, (alarm: AlarmItem) => {
              ListItem() {
                AlarmRow({
                  alarm: alarm,
                  tapAction: (id: string) => {
                    this.openAlarm(id);
                  }
                })
              }
            }, (alarm: AlarmItem) => alarm.id)
          }
          .width('100%')
          .height('100%')
          .padding({ left: 14, right: 14 })
          .edgeEffect(EdgeEffect.Spring)
        }
        .layoutWeight(1)
        .onRefreshing(() => {
          this.isRefreshing = true;
          this.store.refreshNow();
          this.refresh();
          setTimeout(() => {
            this.isRefreshing = false;
          }, 500);
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG)
  }

  @Builder
  HeaderPanel() {
    Row() {
      Column({ space: 3 }) {
        Text('告警中心')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.TEXT)
        Text('按级别筛选 · 点击进入处置')
          .fontSize(10)
          .fontColor(AppColors.TEXT_MUTED)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Column({ space: 3 }) {
        Text('未处理 ' + this.pendingCount().toString())
          .fontSize(11)
          .fontColor(AppColors.YELLOW)
        Text('紧急 ' + this.urgentCount().toString())
          .fontSize(11)
          .fontColor(AppColors.RED)
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 8 })
  }

  @Builder
  FilterBar() {
    Row({ space: 8 }) {
      this.FilterChip('全部', 'all')
      this.FilterChip('观看', 'watch')
      this.FilterChip('警告', 'warn')
      this.FilterChip('紧急', 'urgent')
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 2, bottom: 10 })
  }

  @Builder
  FilterChip(label: string, value: string) {
    Text(label)
      .fontSize(11)
      .fontColor(this.filter === value ? AppColors.BG : AppColors.TEXT_SUB)
      .backgroundColor(this.filter === value ? AppColors.PRIMARY : AppColors.CARD)
      .padding({ left: 14, right: 14, top: 6, bottom: 6 })
      .borderRadius(14)
      .border({ width: 1, color: this.filter === value ? AppColors.PRIMARY : AppColors.BORDER })
      .onClick(() => {
        this.setFilter(value);
      })
  }
}