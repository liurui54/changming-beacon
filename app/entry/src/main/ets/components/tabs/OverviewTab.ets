import router from '@ohos.router';
import { OverviewData, OverviewDevice } from '../../common/models/Models';
import { AppColors } from '../../common/utils/Theme';
import { MonitorStore } from '../../service/MonitorStore';
import { DeviceCard } from '../DeviceCard';

/**
 * 总览 Tab：全局状态条 + 设备卡片列表 + 下拉刷新。
 */
@Component
export struct OverviewTab {
  private store: MonitorStore = MonitorStore.getInstance();
  @State data: OverviewData = {
    devices: [],
    healthyCount: 0,
    warningCount: 0,
    urgentCount: 0,
    totalAlarms: 0,
    updateTime: '--'
  };
  @State dataSource: string = 'Mock';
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
    this.data = this.store.getOverview();
    const ds: string | undefined = AppStorage.get<string>('dataSource');
    if (ds !== undefined && ds.length > 0) {
      this.dataSource = ds;
    }
  }

  private openDevice(deviceId: string): void {
    AppStorage.setOrCreate('routeDeviceId', deviceId);
    router.pushUrl({ url: 'pages/DeviceDetail' });
  }

  build() {
    Refresh({ refreshing: $$this.isRefreshing }) {
      List({ space: 12 }) {
        ListItem() {
          this.HeaderPanel()
        }
        ListItem() {
          Row({ space: 8 }) {
            this.StatChip('健康设备', this.data.healthyCount.toString(), AppColors.GREEN)
            this.StatChip('未处理告警', this.data.totalAlarms.toString(), AppColors.YELLOW)
            this.StatChip('紧急', this.data.urgentCount.toString(), AppColors.RED)
          }
          .width('100%')
        }
        ForEach(this.data.devices, (device: OverviewDevice) => {
          ListItem() {
            DeviceCard({
              device: device,
              tapAction: (deviceId: string) => {
                this.openDevice(deviceId);
              }
            })
          }
        }, (device: OverviewDevice) => device.deviceId)
        ListItem() {
          Text('下拉刷新 · Mock 数据每秒更新 · 点击卡片查看详情')
            .fontSize(9)
            .fontColor(AppColors.TEXT_MUTED)
            .width('100%')
            .textAlign(TextAlign.Center)
            .padding({ top: 4, bottom: 12 })
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 14, right: 14, top: 10 })
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG)
    .onRefreshing(() => {
      this.isRefreshing = true;
      this.store.refreshNow();
      this.refresh();
      setTimeout(() => {
        this.isRefreshing = false;
      }, 500);
    })
  }

  @Builder
  HeaderPanel() {
    Row({ space: 10 }) {
      Column({ space: 4 }) {
        Text('设备预警')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.PRIMARY)
        Text('工业设备健康度 · 分级预警 · 剩余寿命')
          .fontSize(10)
          .fontColor(AppColors.TEXT_MUTED)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Column({ space: 4 }) {
        Text(this.dataSource === 'Mock' ? '数据源 Mock' : '数据源 后端')
          .fontSize(9)
          .fontColor(AppColors.PRIMARY)
          .backgroundColor('#082f49')
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(8)
        Text('刷新 ' + this.data.updateTime)
          .fontSize(9)
          .fontColor(AppColors.TEXT_MUTED)
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding({ top: 4, bottom: 2 })
  }

  @Builder
  StatChip(label: string, value: string, color: string) {
    Column({ space: 2 }) {
      Text(value)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(color)
      Text(label)
        .fontSize(9)
        .fontColor(AppColors.TEXT_MUTED)
    }
    .layoutWeight(1)
    .padding({ top: 10, bottom: 10 })
    .backgroundColor(AppColors.CARD)
    .borderRadius(12)
    .border({ width: 1, color: AppColors.BORDER })
  }
}