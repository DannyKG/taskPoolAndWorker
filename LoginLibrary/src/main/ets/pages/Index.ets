import { router } from '@kit.ArkUI';

@Entry
@Component
struct Index {
  build() {
    Column({ space: 16 }) {
      Text('LoginLibrary')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .width('100%')

      Text('共享包能力示例入口')
        .fontSize(14)
        .fontColor('#666666')
        .width('100%')

      Button('Worker 多线程 Demo')
        .width('100%')
        .height(48)
        .onClick(() => {
          router.pushUrl({ url: 'pages/WorkerDemo' }).catch((err: Error) => {
            console.error(`跳转 WorkerDemo 失败: ${JSON.stringify(err)}`);
          });
        })
    }
    .width('100%')
    .height('100%')
    .padding(24)
    .justifyContent(FlexAlign.Center)
  }
}
