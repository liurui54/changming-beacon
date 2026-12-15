import UIAbility from '@ohos.app.ability.UIAbility';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import Want from '@ohos.app.ability.Want';
import window from '@ohos.window';
import hilog from '@ohos.hilog';
import { BusinessError } from '@ohos.base';
import { MonitorStore } from '../service/MonitorStore';

const DOMAIN: number = 0x0000;
const TAG: string = 'DeviceGuard';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    AppStorage.setOrCreate('dataSource', 'Mock');
    AppStorage.setOrCreate('backendUrl', 'http://192.168.1.100:8000');
    AppStorage.setOrCreate('refreshInterval', 1);
    MonitorStore.getInstance().start();
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onCreate');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, '%{public}s', 'loadContent failed: ' + err.code);
        return;
      }
      hilog.info(DOMAIN, TAG, '%{public}s', 'loadContent succeeded');
    });
  }

  onForeground(): void {
    MonitorStore.getInstance().start();
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    MonitorStore.getInstance().stop();
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onBackground');
  }

  onDestroy(): void {
    MonitorStore.getInstance().stop();
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onDestroy');
  }
}