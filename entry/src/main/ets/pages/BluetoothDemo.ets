import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { access, ble, constant } from '@kit.ConnectivityKit';
import { util } from '@kit.ArkTS';

/** Demo GATT UUIDs — two phones can talk with the same values. */
const DEMO_SERVICE_UUID = '0000FFF0-0000-1000-8000-00805F9B34FB';
const DEMO_CHAR_UUID = '0000FFF1-0000-1000-8000-00805F9B34FB';
const CCC_DESCRIPTOR_UUID = '00002902-0000-1000-8000-00805F9B34FB';
const MAX_LOG = 80;

interface ScanDeviceItem {
  deviceId: string;
  deviceName: string;
  rssi: number;
}

@Entry
@Component
struct BluetoothDemo {
  @State btStateText: string = '未知';
  @State hasPermission: boolean = false;
  @State roleIndex: number = 0; // 0 = client, 1 = server
  @State statusText: string = '就绪';
  @State isScanning: boolean = false;
  @State isAdvertising: boolean = false;
  @State isConnected: boolean = false;
  @State deviceList: ScanDeviceItem[] = [];
  @State selectedDeviceId: string = '';
  @State connectedDeviceId: string = '';
  @State inputText: string = 'Hello BLE';
  @State chatLines: string[] = [];
  @State logLines: string[] = [];

  private gattClient?: ble.GattClientDevice;
  private gattServer?: ble.GattServer;
  private advHandle: number = -1;
  private notifyEnabled: boolean = false;
  private textEncoder: util.TextEncoder = util.TextEncoder.create('utf-8');
  private textDecoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  private onDeviceFind = (results: Array<ble.ScanResult>): void => {
    results.forEach((item: ble.ScanResult) => {
      const name = item.deviceName && item.deviceName.length > 0 ? item.deviceName : '(无名设备)';
      const existIndex = this.deviceList.findIndex((d: ScanDeviceItem) => d.deviceId === item.deviceId);
      if (existIndex >= 0) {
        const copy = this.deviceList.slice();
        copy[existIndex] = { deviceId: item.deviceId, deviceName: name, rssi: item.rssi };
        this.deviceList = copy;
      } else {
        this.deviceList = this.deviceList.concat([{
          deviceId: item.deviceId,
          deviceName: name,
          rssi: item.rssi
        }]);
      }
    });
  };

  private onClientConnectionChange = (state: ble.BLEConnectionChangeState): void => {
    const connected = state.state === constant.ProfileConnectionState.STATE_CONNECTED;
    this.isConnected = connected;
    this.connectedDeviceId = connected ? state.deviceId : '';
    this.appendLog(`客户端连接状态: ${this.profileStateName(state.state)} (${state.deviceId})`);
    if (connected) {
      this.statusText = '已连接，正在发现服务…';
      this.discoverAndEnableNotify();
    } else {
      this.notifyEnabled = false;
      this.statusText = '连接已断开';
    }
  };

  private onCharacteristicChange = (characteristic: ble.BLECharacteristic): void => {
    const text = this.bufferToText(characteristic.characteristicValue);
    this.appendChat(`对方: ${text}`);
    this.appendLog(`收到通知: ${text}`);
  };

  private onServerConnectionChange = (state: ble.BLEConnectionChangeState): void => {
    const connected = state.state === constant.ProfileConnectionState.STATE_CONNECTED;
    this.isConnected = connected;
    this.connectedDeviceId = connected ? state.deviceId : '';
    this.appendLog(`服务端连接状态: ${this.profileStateName(state.state)} (${state.deviceId})`);
    this.statusText = connected ? `客户端已连接: ${state.deviceId}` : '等待客户端连接';
  };

  private onCharacteristicWrite = (request: ble.CharacteristicWriteRequest): void => {
    const text = this.bufferToText(request.value);
    this.appendChat(`对方: ${text}`);
    this.appendLog(`收到写入: ${text}`);
    if (request.needRsp && this.gattServer) {
      try {
        this.gattServer.sendResponse({
          deviceId: request.deviceId,
          transId: request.transId,
          status: 0,
          offset: request.offset,
          value: request.value
        });
      } catch (err) {
        this.appendLog(`sendResponse 失败: ${this.errMsg(err)}`);
      }
    }
  };

  private onCharacteristicRead = (request: ble.CharacteristicReadRequest): void => {
    if (!this.gattServer) {
      return;
    }
    const payload = this.textToBuffer(this.inputText.length > 0 ? this.inputText : 'BLE Demo');
    try {
      this.gattServer.sendResponse({
        deviceId: request.deviceId,
        transId: request.transId,
        status: 0,
        offset: request.offset,
        value: payload
      });
      this.appendLog('已响应特征值读取');
    } catch (err) {
      this.appendLog(`读响应失败: ${this.errMsg(err)}`);
    }
  };

  aboutToAppear(): void {
    this.refreshBluetoothState();
    this.requestBluetoothPermission();
  }

  aboutToDisappear(): void {
    this.cleanupAll();
  }

  build() {
    Column() {
      Text('蓝牙通讯 Demo')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .width('100%')
        .margin({ bottom: 8 })

      Text(`蓝牙: ${this.btStateText}  |  权限: ${this.hasPermission ? '已授权' : '未授权'}`)
        .fontSize(13)
        .fontColor('#666666')
        .width('100%')

      Text(this.statusText)
        .fontSize(14)
        .fontColor('#0A59F7')
        .width('100%')
        .margin({ top: 4, bottom: 8 })

      Row({ space: 8 }) {
        Button('申请权限')
          .layoutWeight(1)
          .onClick(() => {
            this.requestBluetoothPermission();
          })
        Button('开启蓝牙')
          .layoutWeight(1)
          .onClick(() => {
            this.enableBluetooth();
          })
        Button('刷新状态')
          .layoutWeight(1)
          .onClick(() => {
            this.refreshBluetoothState();
          })
      }
      .width('100%')

      Tabs({ index: this.roleIndex }) {
        TabContent() {
          this.ClientPanel()
        }
        .tabBar('客户端')

        TabContent() {
          this.ServerPanel()
        }
        .tabBar('服务端')
      }
      .onChange((index: number) => {
        this.roleIndex = index;
      })
      .layoutWeight(1)
      .width('100%')
      .margin({ top: 8 })

      Text('收发消息')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .width('100%')
        .margin({ top: 4 })

      TextInput({ text: this.inputText, placeholder: '输入要发送的文本' })
        .height(40)
        .width('100%')
        .margin({ top: 6 })
        .onChange((value: string) => {
          this.inputText = value;
        })

      Row({ space: 8 }) {
        Button('发送')
          .layoutWeight(1)
          .enabled(this.isConnected)
          .onClick(() => {
            this.sendMessage();
          })
        Button('清空日志')
          .layoutWeight(1)
          .onClick(() => {
            this.chatLines = [];
            this.logLines = [];
          })
      }
      .width('100%')
      .margin({ top: 8 })

      Text('会话')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .width('100%')
        .margin({ top: 10 })

      Scroll() {
        Column({ space: 4 }) {
          ForEach(this.chatLines, (line: string, index: number) => {
            Text(line)
              .fontSize(13)
              .width('100%')
          }, (line: string, index: number) => `${index}-${line}`)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .height(90)
      .width('100%')
      .padding(8)
      .backgroundColor('#F5F5F5')
      .borderRadius(8)
      .margin({ top: 4 })

      Text('运行日志')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .width('100%')
        .margin({ top: 8 })

      Scroll() {
        Column({ space: 2 }) {
          ForEach(this.logLines, (line: string, index: number) => {
            Text(line)
              .fontSize(11)
              .fontColor('#444444')
              .width('100%')
          }, (line: string, index: number) => `${index}-${line}`)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .height(120)
      .width('100%')
      .padding(8)
      .backgroundColor('#FAFAFA')
      .borderRadius(8)
      .margin({ top: 4 })
    }
    .width('100%')
    .height('100%')
    .padding(16)
    .backgroundColor(Color.White)
  }

  @Builder
  ClientPanel() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Button(this.isScanning ? '停止扫描' : '开始扫描')
          .layoutWeight(1)
          .onClick(() => {
            if (this.isScanning) {
              this.stopScan();
            } else {
              this.startScan();
            }
          })
        Button(this.isConnected ? '断开连接' : '连接选中')
          .layoutWeight(1)
          .enabled(this.isConnected || this.selectedDeviceId.length > 0)
          .onClick(() => {
            if (this.isConnected) {
              this.disconnectClient();
            } else {
              this.connectSelected();
            }
          })
      }
      .width('100%')

      Text(this.selectedDeviceId.length > 0 ? `已选: ${this.selectedDeviceId}` : '请从下方列表选择设备')
        .fontSize(12)
        .fontColor('#666666')
        .width('100%')

      List({ space: 6 }) {
        ForEach(this.deviceList, (item: ScanDeviceItem) => {
          ListItem() {
            Row() {
              Column() {
                Text(item.deviceName)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                Text(`${item.deviceId}  RSSI ${item.rssi}`)
                  .fontSize(11)
                  .fontColor('#888888')
                  .margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              if (this.selectedDeviceId === item.deviceId) {
                Text('已选')
                  .fontSize(12)
                  .fontColor('#0A59F7')
              }
            }
            .width('100%')
            .padding(10)
            .backgroundColor(this.selectedDeviceId === item.deviceId ? '#E8F1FF' : '#F7F7F7')
            .borderRadius(8)
            .onClick(() => {
              this.selectedDeviceId = item.deviceId;
            })
          }
        }, (item: ScanDeviceItem) => item.deviceId)
      }
      .width('100%')
      .layoutWeight(1)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .padding({ top: 8 })
  }

  @Builder
  ServerPanel() {
    Column({ space: 8 }) {
      Text('本机作为 GATT 服务端广播，另一台设备用客户端扫描连接。')
        .fontSize(12)
        .fontColor('#666666')
        .width('100%')

      Text(`Service: ${DEMO_SERVICE_UUID}`)
        .fontSize(11)
        .fontColor('#888888')
        .width('100%')

      Row({ space: 8 }) {
        Button(this.isAdvertising ? '停止广播' : '开启广播')
          .layoutWeight(1)
          .onClick(() => {
            if (this.isAdvertising) {
              this.stopServer();
            } else {
              this.startServer();
            }
          })
      }
      .width('100%')

      Text(this.connectedDeviceId.length > 0 ?
        `已连接客户端: ${this.connectedDeviceId}` :
        '尚未有客户端连接')
        .fontSize(13)
        .width('100%')
        .margin({ top: 4 })

      Blank()
    }
    .width('100%')
    .height('100%')
    .padding({ top: 8 })
    .alignItems(HorizontalAlign.Start)
  }

  private async requestBluetoothPermission(): Promise<void> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const context = getContext(this) as common.UIAbilityContext;
      const permissions: Array<Permissions> = ['ohos.permission.ACCESS_BLUETOOTH'];
      const result = await atManager.requestPermissionsFromUser(context, permissions);
      this.hasPermission = result.authResults.every(
        (code: number) => code === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
      );
      this.appendLog(this.hasPermission ? '蓝牙权限已授权' : '蓝牙权限被拒绝');
    } catch (err) {
      this.hasPermission = false;
      this.appendLog(`申请权限失败: ${this.errMsg(err)}`);
    }
  }

  private refreshBluetoothState(): void {
    try {
      if (!access.isBluetoothSupported()) {
        this.btStateText = '不支持';
        this.statusText = '当前设备不支持蓝牙';
        return;
      }
      const state = access.getState();
      this.btStateText = this.btStateName(state);
    } catch (err) {
      this.btStateText = '读取失败';
      this.appendLog(`读取蓝牙状态失败: ${this.errMsg(err)}`);
    }
  }

  private enableBluetooth(): void {
    try {
      if (!access.isBluetoothSupported()) {
        this.statusText = '设备不支持蓝牙';
        return;
      }
      const state = access.getState();
      if (state === access.BluetoothState.STATE_ON || state === access.BluetoothState.STATE_TURNING_ON) {
        this.statusText = '蓝牙已开启';
        this.refreshBluetoothState();
        return;
      }
      access.enableBluetooth();
      this.statusText = '已请求开启蓝牙，请在系统弹窗确认';
      this.appendLog('调用 enableBluetooth()');
      setTimeout(() => {
        this.refreshBluetoothState();
      }, 1500);
    } catch (err) {
      this.appendLog(`开启蓝牙失败: ${this.errMsg(err)}`);
    }
  }

  private ensureReady(): boolean {
    if (!this.hasPermission) {
      this.statusText = '请先授权蓝牙权限';
      this.requestBluetoothPermission();
      return false;
    }
    try {
      if (!access.isBluetoothSupported()) {
        this.statusText = '设备不支持蓝牙';
        return false;
      }
      const state = access.getState();
      if (state !== access.BluetoothState.STATE_ON) {
        this.statusText = '请先开启蓝牙';
        this.enableBluetooth();
        return false;
      }
    } catch (err) {
      this.appendLog(`检查蓝牙失败: ${this.errMsg(err)}`);
      return false;
    }
    return true;
  }

  private startScan(): void {
    if (!this.ensureReady()) {
      return;
    }
    this.stopScan();
    this.deviceList = [];
    try {
      ble.on('BLEDeviceFind', this.onDeviceFind);
      const options: ble.ScanOptions = {
        interval: 0,
        dutyMode: ble.ScanDuty.SCAN_MODE_LOW_LATENCY,
        matchMode: ble.MatchMode.MATCH_MODE_AGGRESSIVE
      };
      // null：扫描附近全部可发现的 BLE 设备
      ble.startBLEScan(null, options);
      this.isScanning = true;
      this.statusText = '正在扫描 BLE 设备…';
      this.appendLog('开始 BLE 扫描');
    } catch (err) {
      this.isScanning = false;
      this.appendLog(`开始扫描失败: ${this.errMsg(err)}`);
      this.statusText = '扫描失败';
    }
  }

  private stopScan(): void {
    try {
      ble.off('BLEDeviceFind', this.onDeviceFind);
      ble.stopBLEScan();
    } catch (err) {
      // ignore if not scanning
    }
    if (this.isScanning) {
      this.appendLog('停止 BLE 扫描');
    }
    this.isScanning = false;
  }

  private connectSelected(): void {
    if (!this.ensureReady()) {
      return;
    }
    if (this.selectedDeviceId.length === 0) {
      this.statusText = '请先选择设备';
      return;
    }
    this.stopScan();
    this.disconnectClient(false);
    try {
      this.gattClient = ble.createGattClientDevice(this.selectedDeviceId);
      this.gattClient.on('BLEConnectionStateChange', this.onClientConnectionChange);
      this.gattClient.on('BLECharacteristicChange', this.onCharacteristicChange);
      this.gattClient.connect();
      this.statusText = `正在连接 ${this.selectedDeviceId}…`;
      this.appendLog(`发起连接: ${this.selectedDeviceId}`);
    } catch (err) {
      this.appendLog(`连接失败: ${this.errMsg(err)}`);
      this.statusText = '连接失败';
    }
  }

  private async discoverAndEnableNotify(): Promise<void> {
    if (!this.gattClient) {
      return;
    }
    try {
      const services = await this.gattClient.getServices();
      this.appendLog(`发现服务数量: ${services.length}`);
      let target: ble.BLECharacteristic | undefined = undefined;
      for (let i = 0; i < services.length; i++) {
        const service = services[i];
        if (service.serviceUuid.toUpperCase() !== DEMO_SERVICE_UUID.toUpperCase()) {
          continue;
        }
        for (let j = 0; j < service.characteristics.length; j++) {
          const ch = service.characteristics[j];
          if (ch.characteristicUuid.toUpperCase() === DEMO_CHAR_UUID.toUpperCase()) {
            target = ch;
            break;
          }
        }
      }
      if (!target) {
        this.statusText = '已连接，但未找到 Demo 特征值（仍可尝试发送）';
        this.appendLog('未匹配到 Demo UUID，可连接普通设备但收发需对端支持');
        return;
      }
      this.gattClient.setCharacteristicChangeNotification(target, true, (err: BusinessError) => {
        if (err) {
          this.appendLog(`开启通知失败: ${err.code} ${err.message}`);
          this.statusText = '已连接（通知开启失败）';
          return;
        }
        this.notifyEnabled = true;
        this.statusText = '已连接，可收发消息';
        this.appendLog('已开启特征值通知');
      });
    } catch (err) {
      this.appendLog(`服务发现失败: ${this.errMsg(err)}`);
      this.statusText = '已连接，服务发现失败';
    }
  }

  private disconnectClient(updateStatus: boolean = true): void {
    try {
      if (this.gattClient) {
        this.gattClient.off('BLEConnectionStateChange', this.onClientConnectionChange);
        this.gattClient.off('BLECharacteristicChange', this.onCharacteristicChange);
        this.gattClient.disconnect();
        this.gattClient.close();
      }
    } catch (err) {
      this.appendLog(`断开客户端异常: ${this.errMsg(err)}`);
    }
    this.gattClient = undefined;
    this.notifyEnabled = false;
    this.isConnected = false;
    this.connectedDeviceId = '';
    if (updateStatus) {
      this.statusText = '已断开连接';
      this.appendLog('客户端已断开');
    }
  }

  private startServer(): void {
    if (!this.ensureReady()) {
      return;
    }
    this.stopServer();
    try {
      this.gattServer = ble.createGattServer();
      this.gattServer.on('connectionStateChange', this.onServerConnectionChange);
      this.gattServer.on('characteristicWrite', this.onCharacteristicWrite);
      this.gattServer.on('characteristicRead', this.onCharacteristicRead);

      const cccBuffer = new ArrayBuffer(2);
      const cccValue = new Uint8Array(cccBuffer);
      cccValue[0] = 0;
      cccValue[1] = 0;
      const descriptor: ble.BLEDescriptor = {
        serviceUuid: DEMO_SERVICE_UUID,
        characteristicUuid: DEMO_CHAR_UUID,
        descriptorUuid: CCC_DESCRIPTOR_UUID,
        descriptorValue: cccBuffer
      };
      const charValue = new ArrayBuffer(1);
      const characteristic: ble.BLECharacteristic = {
        serviceUuid: DEMO_SERVICE_UUID,
        characteristicUuid: DEMO_CHAR_UUID,
        characteristicValue: charValue,
        descriptors: [descriptor],
        properties: {
          read: true,
          write: true,
          writeNoResponse: true,
          notify: true,
          indicate: false
        }
      };
      const service: ble.GattService = {
        serviceUuid: DEMO_SERVICE_UUID,
        isPrimary: true,
        characteristics: [characteristic],
        includeServices: []
      };
      this.gattServer.addService(service);

      const setting: ble.AdvertiseSetting = {
        interval: 160,
        txPower: 0,
        connectable: true
      };
      const advData: ble.AdvertiseData = {
        serviceUuids: [DEMO_SERVICE_UUID],
        manufactureData: [],
        serviceData: [],
        includeDeviceName: true
      };
      const advResponse: ble.AdvertiseData = {
        serviceUuids: [],
        manufactureData: [],
        serviceData: []
      };
      const advertisingParams: ble.AdvertisingParams = {
        advertisingSettings: setting,
        advertisingData: advData,
        advertisingResponse: advResponse,
        duration: 0
      };

      ble.startAdvertising(advertisingParams, (err: BusinessError, handle: number) => {
        if (err) {
          this.appendLog(`开启广播失败: ${err.code} ${err.message}`);
          this.statusText = '广播失败';
          this.isAdvertising = false;
          return;
        }
        this.advHandle = handle;
        this.isAdvertising = true;
        this.statusText = '广播中，等待客户端连接…';
        this.appendLog(`广播已开启, handle=${handle}`);
      });
    } catch (err) {
      this.appendLog(`启动服务端失败: ${this.errMsg(err)}`);
      this.statusText = '服务端启动失败';
      this.stopServer();
    }
  }

  private stopServer(): void {
    try {
      if (this.advHandle >= 0) {
        ble.stopAdvertising(this.advHandle, (_err: BusinessError) => {
        });
      }
    } catch (err) {
      // ignore
    }
    this.advHandle = -1;
    this.isAdvertising = false;
    try {
      if (this.gattServer) {
        this.gattServer.off('connectionStateChange', this.onServerConnectionChange);
        this.gattServer.off('characteristicWrite', this.onCharacteristicWrite);
        this.gattServer.off('characteristicRead', this.onCharacteristicRead);
        try {
          this.gattServer.removeService(DEMO_SERVICE_UUID);
        } catch (_e) {
        }
        this.gattServer.close();
      }
    } catch (err) {
      this.appendLog(`关闭服务端异常: ${this.errMsg(err)}`);
    }
    this.gattServer = undefined;
    this.isConnected = false;
    this.connectedDeviceId = '';
  }

  private sendMessage(): void {
    const text = this.inputText.trim();
    if (text.length === 0) {
      this.statusText = '请输入内容';
      return;
    }
    if (this.roleIndex === 0) {
      this.sendAsClient(text);
    } else {
      this.sendAsServer(text);
    }
  }

  private sendAsClient(text: string): void {
    if (!this.gattClient || !this.isConnected) {
      this.statusText = '请先连接设备';
      return;
    }
    const characteristic: ble.BLECharacteristic = {
      serviceUuid: DEMO_SERVICE_UUID,
      characteristicUuid: DEMO_CHAR_UUID,
      characteristicValue: this.textToBuffer(text),
      descriptors: []
    };
    try {
      this.gattClient.writeCharacteristicValue(characteristic, ble.GattWriteType.WRITE, (err: BusinessError) => {
        if (err) {
          this.appendLog(`写入失败: ${err.code} ${err.message}`);
          this.statusText = '发送失败';
          return;
        }
        this.appendChat(`我: ${text}`);
        this.appendLog(`客户端已发送: ${text}`);
        this.statusText = '发送成功';
      });
    } catch (err) {
      this.appendLog(`写入异常: ${this.errMsg(err)}`);
    }
  }

  private sendAsServer(text: string): void {
    if (!this.gattServer || !this.isConnected || this.connectedDeviceId.length === 0) {
      this.statusText = '请先等待客户端连接';
      return;
    }
    const notifyCharacter: ble.NotifyCharacteristic = {
      serviceUuid: DEMO_SERVICE_UUID,
      characteristicUuid: DEMO_CHAR_UUID,
      characteristicValue: this.textToBuffer(text),
      confirm: false
    };
    try {
      this.gattServer.notifyCharacteristicChanged(this.connectedDeviceId, notifyCharacter, (err: BusinessError) => {
        if (err) {
          this.appendLog(`通知失败: ${err.code} ${err.message}`);
          this.statusText = '通知发送失败（客户端需先订阅 notify）';
          return;
        }
        this.appendChat(`我: ${text}`);
        this.appendLog(`服务端已通知: ${text}`);
        this.statusText = '通知已发送';
      });
    } catch (err) {
      this.appendLog(`通知异常: ${this.errMsg(err)}`);
    }
  }

  private cleanupAll(): void {
    this.stopScan();
    this.disconnectClient(false);
    this.stopServer();
  }

  private textToBuffer(text: string): ArrayBuffer {
    const bytes = this.textEncoder.encodeInto(text);
    return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
  }

  private bufferToText(buffer: ArrayBuffer): string {
    try {
      return this.textDecoder.decodeToString(new Uint8Array(buffer));
    } catch (_err) {
      const bytes = new Uint8Array(buffer);
      return Array.from(bytes).map((b: number) => b.toString(16).padStart(2, '0')).join(' ');
    }
  }

  private appendLog(msg: string): void {
    const stamp = this.nowTime();
    const next = [`[${stamp}] ${msg}`].concat(this.logLines);
    this.logLines = next.slice(0, MAX_LOG);
  }

  private appendChat(msg: string): void {
    this.chatLines = this.chatLines.concat([msg]);
  }

  private nowTime(): string {
    const d = new Date();
    const hh = d.getHours().toString().padStart(2, '0');
    const mm = d.getMinutes().toString().padStart(2, '0');
    const ss = d.getSeconds().toString().padStart(2, '0');
    return `${hh}:${mm}:${ss}`;
  }

  private errMsg(err: Object): string {
    const business = err as BusinessError;
    if (business && business.code !== undefined) {
      return `${business.code} ${business.message}`;
    }
    return JSON.stringify(err);
  }

  private btStateName(state: access.BluetoothState): string {
    switch (state) {
      case access.BluetoothState.STATE_OFF:
        return '关闭';
      case access.BluetoothState.STATE_TURNING_ON:
        return '开启中';
      case access.BluetoothState.STATE_ON:
        return '已开启';
      case access.BluetoothState.STATE_TURNING_OFF:
        return '关闭中';
      default:
        return `状态(${state})`;
    }
  }

  private profileStateName(state: ble.ProfileConnectionState): string {
    switch (state) {
      case constant.ProfileConnectionState.STATE_DISCONNECTED:
        return '断开';
      case constant.ProfileConnectionState.STATE_CONNECTING:
        return '连接中';
      case constant.ProfileConnectionState.STATE_CONNECTED:
        return '已连接';
      case constant.ProfileConnectionState.STATE_DISCONNECTING:
        return '断开中';
      default:
        return `状态(${state})`;
    }
  }
}
