import { ErrorEvent, MessageEvents, worker } from '@kit.ArkTS';
import { WorkerRequest, WorkerResponse, WorkerTaskType } from '../workers/WorkerMessages';

/** HSP 内 Worker 路径：{moduleName}/ets/{relativePath} */
const WORKER_SCRIPT = 'LoginLibrary/ets/workers/CalcWorker.ets';
const MAX_LOG = 60;

@Entry
@Component
struct WorkerDemo {
  @State workerReady: boolean = false;
  @State busy: boolean = false;
  @State statusText: string = '尚未创建 Worker';
  @State inputValue: string = '200000';
  @State resultText: string = '-';
  @State costText: string = '-';
  @State logLines: string[] = [];
  @State selectedTask: WorkerTaskType = 'sum';

  private threadWorker?: worker.ThreadWorker;
  private nextRequestId: number = 1;

  aboutToDisappear(): void {
    this.destroyWorker();
  }

  build() {
    Column() {
      Text('Worker 多线程 Demo')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .width('100%')

      Text('耗时计算放到 Worker 线程，避免阻塞 UI')
        .fontSize(13)
        .fontColor('#666666')
        .width('100%')
        .margin({ top: 4, bottom: 8 })

      Text(this.statusText)
        .fontSize(14)
        .fontColor('#0A59F7')
        .width('100%')
        .margin({ bottom: 8 })

      Row({ space: 8 }) {
        Button(this.workerReady ? '重建 Worker' : '创建 Worker')
          .layoutWeight(1)
          .onClick(() => {
            this.createWorker();
          })
        Button('销毁 Worker')
          .layoutWeight(1)
          .enabled(this.workerReady)
          .onClick(() => {
            this.destroyWorker();
          })
      }
      .width('100%')

      Text('任务类型')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .width('100%')
        .margin({ top: 16 })

      Row({ space: 8 }) {
        this.TaskChip('echo', '回声')
        this.TaskChip('sum', '累加')
        this.TaskChip('fib', '斐波那契')
        this.TaskChip('primeCount', '质数统计')
      }
      .width('100%')
      .margin({ top: 8 })

      Text(this.inputHint())
        .fontSize(12)
        .fontColor('#888888')
        .width('100%')
        .margin({ top: 12 })

      TextInput({ text: this.inputValue, placeholder: '输入参数' })
        .height(40)
        .width('100%')
        .margin({ top: 6 })
        .onChange((value: string) => {
          this.inputValue = value;
        })

      Button(this.busy ? '计算中…' : '发送到 Worker')
        .width('100%')
        .height(44)
        .margin({ top: 12 })
        .enabled(this.workerReady && !this.busy)
        .onClick(() => {
          this.postTask();
        })

      Column({ space: 6 }) {
        Text(`结果: ${this.resultText}`)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .width('100%')
        Text(`耗时: ${this.costText}`)
          .fontSize(14)
          .fontColor('#444444')
          .width('100%')
      }
      .width('100%')
      .padding(12)
      .margin({ top: 16 })
      .backgroundColor('#F5F7FA')
      .borderRadius(8)
      .alignItems(HorizontalAlign.Start)

      Text('运行日志')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .width('100%')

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
      .layoutWeight(1)
      .width('100%')
      .padding(8)
      .margin({ top: 6 })
      .backgroundColor('#FAFAFA')
      .borderRadius(8)

      Button('清空日志')
        .width('100%')
        .margin({ top: 8 })
        .onClick(() => {
          this.logLines = [];
        })
    }
    .width('100%')
    .height('100%')
    .padding(16)
    .backgroundColor(Color.White)
  }

  @Builder
  TaskChip(type: WorkerTaskType, label: string) {
    Button(label)
      .fontSize(12)
      .height(32)
      .layoutWeight(1)
      .backgroundColor(this.selectedTask === type ? '#0A59F7' : '#E8E8E8')
      .fontColor(this.selectedTask === type ? Color.White : '#333333')
      .onClick(() => {
        this.selectedTask = type;
        if (type === 'echo') {
          this.inputValue = 'Hello Worker';
        } else if (type === 'fib') {
          this.inputValue = '40';
        } else if (type === 'primeCount') {
          this.inputValue = '50000';
        } else {
          this.inputValue = '200000';
        }
      })
  }

  private inputHint(): string {
    switch (this.selectedTask) {
      case 'echo':
        return '回声：任意字符串，Worker 原样加工后返回';
      case 'sum':
        return '累加：计算 1..n 的和（建议 10万~100万）';
      case 'fib':
        return '斐波那契：计算第 n 项（建议 ≤ 45）';
      case 'primeCount':
        return '质数统计：统计 [2, n] 内质数个数（建议 ≤ 10万）';
      default:
        return '';
    }
  }

  private createWorker(): void {
    this.destroyWorker();
    try {
      this.threadWorker = new worker.ThreadWorker(WORKER_SCRIPT, {name: 'LoginLibraryCalcWorker' })
      this.threadWorker.onmessage = (event: MessageEvents): void => {
        this.busy = false;
        const response = event.data as WorkerResponse;
        if (response.ok) {
          this.resultText = `${response.result}`;
          this.costText = `${response.costMs} ms`;
          this.statusText = '收到 Worker 结果';
          this.appendLog(`#${response.requestId} ${response.type} => ${response.result} (${response.costMs}ms)`);
        } else {
          this.resultText = '-';
          this.costText = '-';
          this.statusText = 'Worker 返回错误';
          this.appendLog(`失败: ${response.message}`);
        }
      };
      this.threadWorker.onmessageerror = (event: MessageEvents): void => {
        this.busy = false;
        this.statusText = '消息错误';
        this.appendLog(`onmessageerror: ${JSON.stringify(event.data)}`);
      };
      this.threadWorker.onerror = (err: ErrorEvent): void => {
        this.busy = false;
        this.workerReady = false;
        this.statusText = 'Worker 异常';
        this.appendLog(`onerror: ${err.message}`);
      };
      this.threadWorker.onexit = (code: number): void => {
        this.busy = false;
        this.workerReady = false;
        this.threadWorker = undefined;
        this.statusText = `Worker 已退出 (code=${code})`;
        this.appendLog(`onexit code=${code}`);
      };
      this.workerReady = true;
      this.statusText = 'Worker 已创建，可发送任务';
      this.appendLog(`已创建: ${WORKER_SCRIPT}`);
    } catch (err) {
      this.workerReady = false;
      this.statusText = '创建 Worker 失败';
      this.appendLog(`创建失败: ${JSON.stringify(err)}`);
    }
  }

  private destroyWorker(): void {
    if (!this.threadWorker) {
      this.workerReady = false;
      return;
    }
    try {
      this.threadWorker.terminate();
      this.appendLog('已调用 terminate()');
    } catch (err) {
      this.appendLog(`销毁异常: ${JSON.stringify(err)}`);
    }
    this.threadWorker = undefined;
    this.workerReady = false;
    this.busy = false;
    this.statusText = 'Worker 已销毁';
  }

  private postTask(): void {
    if (!this.threadWorker || !this.workerReady) {
      this.statusText = '请先创建 Worker';
      return;
    }
    const requestId = this.nextRequestId++;
    const request: WorkerRequest = {
      requestId: requestId,
      type: this.selectedTask,
      value: this.selectedTask === 'echo' ? this.inputValue : this.parseNumber(this.inputValue)
    };
    try {
      this.busy = true;
      this.statusText = `已发送任务 #${requestId}…`;
      this.appendLog(`发送 #${requestId} ${request.type}=${request.value}`);
      this.threadWorker.postMessage(request);
    } catch (err) {
      this.busy = false;
      this.statusText = '发送失败';
      this.appendLog(`postMessage 失败: ${JSON.stringify(err)}`);
    }
  }

  private parseNumber(text: string): number {
    const n = Number.parseInt(text.trim(), 10);
    if (Number.isNaN(n)) {
      return 0;
    }
    return n;
  }

  private appendLog(msg: string): void {
    const stamp = this.nowTime();
    const next = [`[${stamp}] ${msg}`].concat(this.logLines);
    this.logLines = next.slice(0, MAX_LOG);
  }

  private nowTime(): string {
    const d = new Date();
    const hh = d.getHours().toString().padStart(2, '0');
    const mm = d.getMinutes().toString().padStart(2, '0');
    const ss = d.getSeconds().toString().padStart(2, '0');
    return `${hh}:${mm}:${ss}`;
  }
}
