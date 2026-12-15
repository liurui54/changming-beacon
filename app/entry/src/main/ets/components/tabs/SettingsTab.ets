import { DeviceInfo, ParamSpec } from '../../common/models/Models';
import { AppColors } from '../../common/utils/Theme';
import { MonitorStore } from '../../service/MonitorStore';

/**
 * 设置 Tab：数据源、刷新间隔、演示注入故障、关于。
 */
@Component
export struct SettingsTab {
  private store: MonitorStore = MonitorStore.getInstance();
  @StorageLink('dataSource') dataSource: string = 'Mock';
  @StorageLink('backendUrl') backendUrl: string = 'http://192.168.1.100:8000';
  @StorageLink('refreshInterval') refreshInterval: number = 1;
  @State deviceOptions: DeviceInfo[] = [];
  @State paramSpecs: ParamSpec[] = [];
  @State selectedDevice: string = 'FAN-001';
  @State selectedParam: string = 'bearing_temp';
  @State strength: number = 2;
  @State tip: string = '';

  aboutToAppear(): void {
    this.deviceOptions = this.store.getDevices();
    this.syncParams(this.selectedDevice);
  }

  private syncParams(deviceId: string): void {
    const dev: DeviceInfo | null = this.store.getDevice(deviceId);
    if (dev === null) {
      this.paramSpecs = [];
      return;
    }
    this.paramSpecs = dev.params;
    if (dev.params.length > 0) {
      this.selectedParam = dev.params[0].key;
    }
  }

  private selectedDeviceName(): string {
    const dev: DeviceInfo | null = this.store.getDevice(this.selectedDevice);
    return dev === null ? this.selectedDevice : dev.name;
  }

  private selectedParamName(): string {
    for (const spec of this.paramSpecs) {
      if (spec.key === this.selectedParam) {
        return spec.name;
      }
    }
    return this.selectedParam;
  }

  private doInject(): void {
    const ok: boolean = this.store.injectFault(this.selectedDevice, this.selectedParam, this.strength);
    if (ok) {
      this.tip = '已注入故障：' + this.selectedDeviceName() + ' / ' +
        this.selectedParamName() + '（强度 ' + this.strength.toString() + '）';
    } else {
      this.tip = '注入失败，请检查设备与参数';
    }
  }

  private doClear(): void {
    const ok: boolean = this.store.clearFault(this.selectedDevice, this.selectedParam);
    this.tip = ok ? '已清除故障：' + this.selectedDeviceName() + ' / ' + this.selectedParamName() : '清除失败';
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        this.HeaderPanel()

        Column({ space: 10 }) {
          this.SectionTitle('数据源', 'MVP 默认纯本地 Mock')
          Row({ space: 8 }) {
            this.SourceChip('Mock 本地', 'Mock')
            this.SourceChip('后端 API', 'backend')
          }
          .width('100%')
          if (this.dataSource === 'backend') {
            TextInput({ text: this.backendUrl, placeholder: 'http://192.168.1.100:8000' })
              .width('100%')
              .height(40)
              .fontSize(11)
              .fontColor(AppColors.TEXT)
              .backgroundColor(AppColors.CARD_DEEP)
              .borderRadius(8)
              .onChange((value: string) => {
                this.backendUrl = value;
              })
            Text('MVP 阶段后端未接入，切换后仍展示 Mock 数据')
              .fontSize(9)
              .fontColor(AppColors.YELLOW)
          }
        }
        .width('100%')
        .padding(14)
        .backgroundColor(AppColors.CARD)
        .borderRadius(14)
        .border({ width: 1, color: AppColors.BORDER })

        Column({ space: 10 }) {
          this.SectionTitle('刷新间隔', 'Mock 引擎推进频率')
          Row({ space: 8 }) {
            this.IntervalChip(1)
            this.IntervalChip(2)
            this.IntervalChip(5)
          }
          .width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor(AppColors.CARD)
        .borderRadius(14)
        .border({ width: 1, color: AppColors.BORDER })

        Column({ space: 10 }) {
          this.SectionTitle('注入故障（演示）', '让指定参数进入劣化趋势')
          Text('选择设备')
            .fontSize(10)
            .fontColor(AppColors.TEXT_MUTED)
          Row({ space: 8 }) {
            ForEach(this.deviceOptions, (device: DeviceInfo) => {
              this.DeviceChip(device)
            }, (device: DeviceInfo) => device.device_id)
          }
          .width('100%')

          Text('选择参数')
            .fontSize(10)
            .fontColor(AppColors.TEXT_MUTED)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.paramSpecs, (spec: ParamSpec) => {
              this.ParamChip(spec)
            }, (spec: ParamSpec) => spec.key)
          }
          .width('100%')

          Text('劣化强度')
            .fontSize(10)
            .fontColor(AppColors.TEXT_MUTED)
          Row({ space: 8 }) {
            this.StrengthChip(1, '轻度')
            this.StrengthChip(2, '中度')
            this.StrengthChip(3, '重度')
          }
          .width('100%')

          Row({ space: 10 }) {
            Button('注入故障(演示)')
              .layoutWeight(1)
              .height(42)
              .fontSize(12)
              .backgroundColor(AppColors.PRIMARY)
              .fontColor(AppColors.BG)
              .onClick(() => {
                this.doInject();
              })
            Button('清除')
              .width(88)
              .height(42)
              .fontSize(12)
              .backgroundColor(AppColors.CARD_DEEP)
              .fontColor(AppColors.TEXT_SUB)
              .border({ width: 1, color: AppColors.BORDER })
              .onClick(() => {
                this.doClear();
              })
          }
          .width('100%')

          if (this.tip.length > 0) {
            Text(this.tip)
              .fontSize(10)
              .fontColor(AppColors.YELLOW)
              .width('100%')
          }
          Text('提示：注入后回到总览/详情，观察健康度下降、L1 倒计时出现、RUL 转降级、告警分级生成。')
            .fontSize(9)
            .fontColor(AppColors.TEXT_MUTED)
            .width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor(AppColors.CARD)
        .borderRadius(14)
        .border({ width: 1, color: AppColors.BORDER })

        Column({ space: 6 }) {
          this.SectionTitle('关于', '版本信息')
          Text('设备预警 v1.0.0')
            .fontSize(13)
            .fontColor(AppColors.TEXT)
          Text('Stage 模型 · ArkTS + ArkUI · 纯本地 Mock 数据')
            .fontSize(10)
            .fontColor(AppColors.TEXT_SUB)
          Text('算法口径对齐：自学习正常带 / 健康度 / 趋势预测 / RUL / 三重防线告警')
            .fontSize(10)
            .fontColor(AppColors.TEXT_MUTED)
          Text('bundleName: com.ict.deviceguard')
            .fontSize(9)
            .fontColor(AppColors.TEXT_MUTED)
        }
        .width('100%')
        .padding(14)
        .backgroundColor(AppColors.CARD)
        .borderRadius(14)
        .border({ width: 1, color: AppColors.BORDER })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 12, bottom: 24 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG)
    .scrollBar(BarState.Off)
  }

  @Builder
  HeaderPanel() {
    Column({ space: 4 }) {
      Text('设置')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT)
      Text('数据源 · 刷新 · 演示注入故障')
        .fontSize(10)
        .fontColor(AppColors.TEXT_MUTED)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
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
  SourceChip(label: string, value: string) {
    Text(label)
      .fontSize(11)
      .fontColor(this.dataSource === value ? AppColors.BG : AppColors.TEXT_SUB)
      .backgroundColor(this.dataSource === value ? AppColors.PRIMARY : AppColors.CARD_DEEP)
      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
      .borderRadius(12)
      .border({ width: 1, color: this.dataSource === value ? AppColors.PRIMARY : AppColors.BORDER })
      .onClick(() => {
        this.dataSource = value;
        this.tip = value === 'backend' ? '后端 API 未接入，MVP 仍展示 Mock 数据' : '已切换到本地 Mock 数据';
      })
  }

  @Builder
  IntervalChip(seconds: number) {
    Text(seconds.toString() + ' 秒')
      .fontSize(11)
      .fontColor(this.refreshInterval === seconds ? AppColors.BG : AppColors.TEXT_SUB)
      .backgroundColor(this.refreshInterval === seconds ? AppColors.PRIMARY : AppColors.CARD_DEEP)
      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
      .borderRadius(12)
      .border({ width: 1, color: this.refreshInterval === seconds ? AppColors.PRIMARY : AppColors.BORDER })
      .onClick(() => {
        this.refreshInterval = seconds;
        this.store.setRefreshInterval(seconds);
        this.tip = 'Mock 推进间隔已设置为 ' + seconds.toString() + ' 秒';
      })
  }

  @Builder
  DeviceChip(device: DeviceInfo) {
    Text(device.name + ' · ' + device.device_id)
      .fontSize(10)
      .fontColor(this.selectedDevice === device.device_id ? AppColors.BG : AppColors.TEXT_SUB)
      .backgroundColor(this.selectedDevice === device.device_id ? AppColors.PRIMARY : AppColors.CARD_DEEP)
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .borderRadius(12)
      .border({ width: 1, color: this.selectedDevice === device.device_id ? AppColors.PRIMARY : AppColors.BORDER })
      .onClick(() => {
        this.selectedDevice = device.device_id;
        this.syncParams(device.device_id);
        this.tip = '已选择 ' + device.name;
      })
  }

  @Builder
  ParamChip(spec: ParamSpec) {
    Text(spec.name)
      .fontSize(10)
      .fontColor(this.selectedParam === spec.key ? AppColors.BG : AppColors.TEXT_SUB)
      .backgroundColor(this.selectedParam === spec.key ? AppColors.PRIMARY : AppColors.CARD_DEEP)
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .borderRadius(12)
      .border({ width: 1, color: this.selectedParam === spec.key ? AppColors.PRIMARY : AppColors.BORDER })
      .margin({ right: 8, bottom: 8 })
      .onClick(() => {
        this.selectedParam = spec.key;
        this.tip = '已选择参数 ' + spec.name;
      })
  }

  @Builder
  StrengthChip(level: number, label: string) {
    Text(label)
      .fontSize(11)
      .fontColor(this.strength === level ? AppColors.BG : AppColors.TEXT_SUB)
      .backgroundColor(this.strength === level ? AppColors.PRIMARY : AppColors.CARD_DEEP)
      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
      .borderRadius(12)
      .border({ width: 1, color: this.strength === level ? AppColors.PRIMARY : AppColors.BORDER })
      .onClick(() => {
        this.strength = level;
      })
  }
}