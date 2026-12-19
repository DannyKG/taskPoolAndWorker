import { router } from '@kit.ArkUI';

@Entry
@Component
struct Index {
  build() {
    Column({ space: 16 }) {
      Text('Harmony SDK Demo')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .width('100%')

      Text('选择要体验的能力示例')
        .fontSize(14)
        .fontColor('#666666')
        .width('100%')

      Button('蓝牙通讯 Demo')
        .width('100%')
        .height(48)
        .onClick(() => {
          router.pushUrl({ url: 'pages/BluetoothDemo' }).catch((err: Error) => {
            console.error(`跳转蓝牙 Demo 失败: ${JSON.stringify(err)}`);
          });
        })

      Button('NFC Tag / HCE Demo')
        .width('100%')
        .height(48)
        .onClick(() => {
          router.pushUrl({ url: 'pages/NfcDemo' }).catch((err: Error) => {
            console.error(`跳转 NFC Demo 失败: ${JSON.stringify(err)}`);
          });
        })
    }
    .width('100%')
    .height('100%')
    .padding(24)
    .justifyContent(FlexAlign.Center)
  }
}
