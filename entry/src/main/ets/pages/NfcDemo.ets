import { common, bundleManager } from '@kit.AbilityKit';
import { AsyncCallback, BusinessError } from '@kit.BasicServicesKit';
import { cardEmulation, nfcController, tag } from '@kit.ConnectivityKit';
import { util } from '@kit.ArkTS';

/** Demo HCE AID（Other 类型，可按业务替换） */
const DEMO_AID = 'F0010203040506';
const MAX_LOG = 80;

@Entry
@Component
struct NfcDemo {
  @State tabIndex: number = 0;
  @State nfcSupported: boolean = false;
  @State nfcOpen: boolean = false;
  @State hceSupported: boolean = false;
  @State statusText: string = '检查 NFC 能力…';
  @State tagListening: boolean = false;
  @State tagMode: string = 'read'; // read | writeText | writeUri
  @State writeContent: string = 'Hello NFC';
  @State tagInfoText: string = '尚未发现标签';
  @State ndefText: string = '-';
  @State hceRunning: boolean = false;
  @State hceAid: string = DEMO_AID;
  @State apduLog: string = '等待读卡器 APDU…';
  @State logLines: string[] = [];

  private elementName?: bundleManager.ElementName;
  private hceService?: cardEmulation.HceService;
  private textDecoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  private onTagFound: AsyncCallback<tag.TagInfo> = (err: BusinessError, tagInfo: tag.TagInfo) => {
    if (err) {
      this.appendLog(`Tag 回调错误: ${err.code} ${err.message}`);
      return;
    }
    this.handleTagInfo(tagInfo);
  };

  private onHceCmd: AsyncCallback<number[]> = (err: BusinessError, apdu: number[]) => {
    if (err) {
      this.appendLog(`HCE 回调错误: ${err.code} ${err.message}`);
      return;
    }
    if (!apdu || apdu.length === 0) {
      this.appendLog('收到空 APDU');
      return;
    }
    const hex = this.bytesToHex(apdu);
    this.apduLog = `收到: ${hex}`;
    this.appendLog(`HCE << ${hex}`);
    const response = this.buildHceResponse(apdu);
    this.replyHce(response);
  };

  aboutToAppear(): void {
    this.refreshCapability();
    this.initElementName();
  }

  aboutToDisappear(): void {
    this.stopTagListen();
    this.stopHce();
  }

  build() {
    Column() {
      Text('NFC Tag / HCE Demo')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .width('100%')

      Text(this.statusText)
        .fontSize(13)
        .fontColor('#0A59F7')
        .width('100%')
        .margin({ top: 4, bottom: 6 })

      Text(`NFC支持: ${this.nfcSupported ? '是' : '否'}  |  已开启: ${this.nfcOpen ? '是' : '否'}  |  HCE: ${this.hceSupported ? '支持' : '不支持'}`)
        .fontSize(12)
        .fontColor('#666666')
        .width('100%')

      Button('刷新 NFC 状态')
        .width('100%')
        .margin({ top: 8 })
        .onClick(() => {
          this.refreshCapability();
        })

      Tabs({ index: this.tabIndex }) {
        TabContent() {
          this.TagPanel()
        }
        .tabBar('Tag 标签')

        TabContent() {
          this.HcePanel()
        }
        .tabBar('HCE 卡模拟')
      }
      .onChange((index: number) => {
        this.tabIndex = index;
        // Tag 前台监听与 HCE 前台优先建议分开使用，切换时互斥关闭
        if (index === 0) {
          this.stopHce();
        } else {
          this.stopTagListen();
        }
      })
      .layoutWeight(1)
      .width('100%')
      .margin({ top: 8 })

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
      .margin({ top: 4 })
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
  TagPanel() {
    Column({ space: 8 }) {
      Text('前台优先读/写 NFC 标签（亮屏解锁后贴卡）')
        .fontSize(12)
        .fontColor('#666666')
        .width('100%')

      Row({ space: 8 }) {
        this.ModeChip('read', '读取')
        this.ModeChip('writeText', '写文本')
        this.ModeChip('writeUri', '写 URI')
      }
      .width('100%')

      if (this.tagMode !== 'read') {
        TextInput({
          text: this.writeContent,
          placeholder: this.tagMode === 'writeUri' ? 'https://www.example.com' : '写入文本'
        })
          .height(40)
          .width('100%')
          .onChange((value: string) => {
            this.writeContent = value;
          })
      }

      Button(this.tagListening ? '停止 Tag 监听' : '开始 Tag 前台监听')
        .width('100%')
        .height(44)
        .onClick(() => {
          if (this.tagListening) {
            this.stopTagListen();
          } else {
            this.startTagListen();
          }
        })

      Column({ space: 4 }) {
        Text('标签信息')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .width('100%')
        Text(this.tagInfoText)
          .fontSize(12)
          .fontColor('#333333')
          .width('100%')
        Text('NDEF 内容')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .width('100%')
          .margin({ top: 6 })
        Text(this.ndefText)
          .fontSize(12)
          .fontColor('#333333')
          .width('100%')
      }
      .width('100%')
      .padding(10)
      .backgroundColor('#F5F7FA')
      .borderRadius(8)
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding({ top: 8 })
  }

  @Builder
  HcePanel() {
    Column({ space: 8 }) {
      Text('本机模拟卡片，靠近外部 NFC 读卡器收发 APDU')
        .fontSize(12)
        .fontColor('#666666')
        .width('100%')

      Text(`当前 AID: ${this.hceAid}`)
        .fontSize(12)
        .fontColor('#888888')
        .width('100%')

      TextInput({ text: this.hceAid, placeholder: '十六进制 AID，如 F0010203040506' })
        .height(40)
        .width('100%')
        .enabled(!this.hceRunning)
        .onChange((value: string) => {
          this.hceAid = value.replace(/\s+/g, '').toUpperCase();
        })

      Button(this.hceRunning ? '停止 HCE' : '启动 HCE 前台刷卡')
        .width('100%')
        .height(44)
        .enabled(this.hceSupported)
        .onClick(() => {
          if (this.hceRunning) {
            this.stopHce();
          } else {
            this.startHce();
          }
        })

      Column({ space: 4 }) {
        Text('最近 APDU')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .width('100%')
        Text(this.apduLog)
          .fontSize(12)
          .fontColor('#333333')
          .width('100%')
        Text('说明：收到 SELECT AID 后回复 90 00；其它指令默认也回 90 00。')
          .fontSize(11)
          .fontColor('#888888')
          .width('100%')
          .margin({ top: 6 })
      }
      .width('100%')
      .padding(10)
      .backgroundColor('#F5F7FA')
      .borderRadius(8)
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding({ top: 8 })
  }

  @Builder
  ModeChip(mode: string, label: string) {
    Button(label)
      .layoutWeight(1)
      .height(32)
      .fontSize(12)
      .backgroundColor(this.tagMode === mode ? '#0A59F7' : '#E8E8E8')
      .fontColor(this.tagMode === mode ? Color.White : '#333333')
      .onClick(() => {
        this.tagMode = mode;
        if (mode === 'writeUri' && !this.writeContent.startsWith('http')) {
          this.writeContent = 'https://developer.huawei.com';
        } else if (mode === 'writeText' && this.writeContent.startsWith('http')) {
          this.writeContent = 'Hello NFC';
        }
      })
  }

  private refreshCapability(): void {
    try {
      const tagCap = canIUse('SystemCapability.Communication.NFC.Tag');
      const coreCap = canIUse('SystemCapability.Communication.NFC.Core');
      this.nfcSupported = tagCap && nfcController.isNfcSupported();
      this.nfcOpen = this.nfcSupported ? nfcController.isNfcOpen() : false;
      this.hceSupported = coreCap && this.nfcSupported && cardEmulation.hasHceCapability();
      if (!this.nfcSupported) {
        this.statusText = '当前设备不支持 NFC Tag';
      } else if (!this.nfcOpen) {
        this.statusText = '请先在系统设置中打开 NFC';
      } else {
        this.statusText = 'NFC 可用，可开始 Tag 监听或 HCE';
      }
      this.appendLog(`能力刷新: supported=${this.nfcSupported}, open=${this.nfcOpen}, hce=${this.hceSupported}`);
    } catch (err) {
      this.statusText = '读取 NFC 能力失败';
      this.appendLog(`能力检查失败: ${this.errMsg(err)}`);
    }
  }

  private initElementName(): void {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      this.elementName = {
        bundleName: context.abilityInfo.bundleName,
        abilityName: context.abilityInfo.name,
        moduleName: context.abilityInfo.moduleName
      };
    } catch (err) {
      this.appendLog(`初始化 ElementName 失败: ${this.errMsg(err)}`);
    }
  }

  private ensureNfcReady(): boolean {
    this.refreshCapability();
    if (!this.nfcSupported) {
      this.statusText = '设备不支持 NFC';
      return false;
    }
    if (!this.nfcOpen) {
      this.statusText = '请先打开系统 NFC 开关';
      return false;
    }
    if (!this.elementName) {
      this.initElementName();
    }
    if (!this.elementName) {
      this.statusText = '无法获取 Ability 信息';
      return false;
    }
    return true;
  }

  private startTagListen(): void {
    if (!this.ensureNfcReady()) {
      return;
    }
    this.stopHce();
    this.stopTagListen();
    const techList: number[] = [
      tag.NFC_A,
      tag.NFC_B,
      tag.NFC_F,
      tag.NFC_V,
      tag.ISO_DEP,
      tag.NDEF,
      tag.MIFARE_CLASSIC,
      tag.MIFARE_ULTRALIGHT
    ];
    try {
      tag.registerForegroundDispatch(this.elementName as bundleManager.ElementName, techList, this.onTagFound);
      this.tagListening = true;
      this.statusText = this.tagMode === 'read' ?
        'Tag 监听中：请贴靠 NFC 标签读取' :
        'Tag 监听中：请贴靠可写 NDEF 标签写入';
      this.appendLog('已注册 Tag 前台优先监听');
    } catch (err) {
      this.tagListening = false;
      this.statusText = 'Tag 监听注册失败';
      this.appendLog(`registerForegroundDispatch 失败: ${this.errMsg(err)}`);
    }
  }

  private stopTagListen(): void {
    if (!this.elementName) {
      this.tagListening = false;
      return;
    }
    try {
      tag.unregisterForegroundDispatch(this.elementName);
    } catch (_err) {
    }
    if (this.tagListening) {
      this.appendLog('已取消 Tag 前台监听');
    }
    this.tagListening = false;
  }

  private async handleTagInfo(tagInfo: tag.TagInfo): Promise<void> {
    const uid = tagInfo.uid ? this.bytesToHex(tagInfo.uid) : '-';
    const techs = this.techNames(tagInfo.technology);
    this.tagInfoText = `UID: ${uid}\n技术: ${techs.join(', ')}`;
    this.appendLog(`发现标签 UID=${uid} tech=${techs.join('|')}`);

    if (this.tagMode === 'read') {
      await this.readNdef(tagInfo);
      return;
    }
    await this.writeNdef(tagInfo);
  }

  private async readNdef(tagInfo: tag.TagInfo): Promise<void> {
    if (!this.hasTech(tagInfo, tag.NDEF)) {
      this.ndefText = '该标签不支持 NDEF，仅展示 UID/技术类型';
      this.statusText = '已读到标签（非 NDEF）';
      return;
    }
    try {
      const ndefTag = tag.getNdef(tagInfo);
      if (!ndefTag.isConnected()) {
        ndefTag.connect();
      }
      const message = ndefTag.getNdefMessage();
      if (!message) {
        this.ndefText = 'NDEF 消息为空';
        this.statusText = '读取完成（空消息）';
        return;
      }
      const records = message.getNdefRecords();
      const lines: string[] = [];
      for (let i = 0; i < records.length; i++) {
        lines.push(this.formatRecord(records[i], i));
      }
      this.ndefText = lines.length > 0 ? lines.join('\n') : '无 Record';
      this.statusText = 'NDEF 读取成功';
      this.appendLog(`读取到 ${records.length} 条 NDEF Record`);
    } catch (err) {
      this.ndefText = '读取失败';
      this.statusText = 'NDEF 读取失败';
      this.appendLog(`readNdef 失败: ${this.errMsg(err)}`);
    }
  }

  private async writeNdef(tagInfo: tag.TagInfo): Promise<void> {
    if (!this.hasTech(tagInfo, tag.NDEF)) {
      this.statusText = '写入失败：标签不支持 NDEF';
      this.appendLog('目标标签无 NDEF 能力');
      return;
    }
    const content = this.writeContent.trim();
    if (content.length === 0) {
      this.statusText = '请先填写写入内容';
      return;
    }
    try {
      const records: tag.NdefRecord[] = [];
      if (this.tagMode === 'writeUri') {
        records.push(tag.ndef.makeUriRecord(content));
      } else {
        records.push(tag.ndef.makeTextRecord(content, 'en'));
      }
      const message = tag.ndef.createNdefMessage(records);
      const ndefTag = tag.getNdef(tagInfo);
      if (!ndefTag.isNdefWritable()) {
        this.statusText = '该标签不可写';
        this.appendLog('isNdefWritable=false');
        return;
      }
      if (!ndefTag.isConnected()) {
        ndefTag.connect();
      }
      await ndefTag.writeNdef(message);
      this.statusText = 'NDEF 写入成功';
      this.ndefText = `已写入: ${content}`;
      this.appendLog(`写入成功: ${content}`);
    } catch (err) {
      this.statusText = 'NDEF 写入失败';
      this.appendLog(`writeNdef 失败: ${this.errMsg(err)}`);
    }
  }

  private startHce(): void {
    if (!this.ensureNfcReady()) {
      return;
    }
    if (!this.hceSupported) {
      this.statusText = '设备不支持 HCE';
      return;
    }
    if (!this.isValidAid(this.hceAid)) {
      this.statusText = 'AID 格式无效（偶数位十六进制）';
      return;
    }
    this.stopTagListen();
    this.stopHce();
    try {
      this.hceService = new cardEmulation.HceService();
      this.hceService.start(this.elementName as bundleManager.ElementName, [this.hceAid]);
      this.hceService.on('hceCmd', this.onHceCmd);
      this.hceRunning = true;
      this.statusText = `HCE 已启动，AID=${this.hceAid}`;
      this.apduLog = '等待读卡器 SELECT / 其它 APDU…';
      this.appendLog(`HCE start aid=${this.hceAid}`);
    } catch (err) {
      this.hceRunning = false;
      this.statusText = 'HCE 启动失败';
      this.appendLog(`HCE start 失败: ${this.errMsg(err)}`);
    }
  }

  private stopHce(): void {
    if (!this.hceService || !this.elementName) {
      this.hceRunning = false;
      return;
    }
    try {
      this.hceService.off('hceCmd', this.onHceCmd);
      this.hceService.stop(this.elementName);
    } catch (_err) {
    }
    if (this.hceRunning) {
      this.appendLog('HCE 已停止');
    }
    this.hceService = undefined;
    this.hceRunning = false;
  }

  private buildHceResponse(apdu: number[]): number[] {
    // SELECT by AID: 00 A4 04 00 ...
    if (apdu.length >= 5 && apdu[0] === 0x00 && apdu[1] === 0xA4 && apdu[2] === 0x04) {
      return [0x90, 0x00];
    }
    // 默认成功状态字
    return [0x90, 0x00];
  }

  private replyHce(response: number[]): void {
    if (!this.hceService) {
      return;
    }
    this.hceService.transmit(response).then(() => {
      this.appendLog(`HCE >> ${this.bytesToHex(response)}`);
    }).catch((err: BusinessError) => {
      this.appendLog(`HCE transmit 失败: ${err.code} ${err.message}`);
    });
  }

  private formatRecord(record: tag.NdefRecord, index: number): string {
    const payload = record.payload ? this.bytesToHex(record.payload) : '';
    const textGuess = this.guessTextPayload(record.payload);
    return `#${index} TNF=${record.tnf} payload=${payload}${textGuess.length > 0 ? ` text≈${textGuess}` : ''}`;
  }

  private guessTextPayload(payload?: number[]): string {
    if (!payload || payload.length < 3) {
      return '';
    }
    try {
      // Text Record: status(1) + langLen + lang + text
      const status = payload[0];
      const langLen = status & 0x3F;
      if (1 + langLen >= payload.length) {
        return '';
      }
      const textBytes = payload.slice(1 + langLen);
      return this.textDecoder.decodeToString(new Uint8Array(textBytes));
    } catch (_err) {
      return '';
    }
  }

  private hasTech(tagInfo: tag.TagInfo, tech: number): boolean {
    if (!tagInfo.technology) {
      return false;
    }
    return tagInfo.technology.indexOf(tech) >= 0;
  }

  private techNames(techs: number[]): string[] {
    const names: string[] = [];
    techs.forEach((t: number) => {
      switch (t) {
        case tag.NFC_A:
          names.push('NfcA');
          break;
        case tag.NFC_B:
          names.push('NfcB');
          break;
        case tag.NFC_F:
          names.push('NfcF');
          break;
        case tag.NFC_V:
          names.push('NfcV');
          break;
        case tag.ISO_DEP:
          names.push('IsoDep');
          break;
        case tag.NDEF:
          names.push('Ndef');
          break;
        case tag.MIFARE_CLASSIC:
          names.push('MifareClassic');
          break;
        case tag.MIFARE_ULTRALIGHT:
          names.push('MifareUL');
          break;
        default:
          names.push(`${t}`);
          break;
      }
    });
    return names;
  }

  private isValidAid(aid: string): boolean {
    if (aid.length < 10 || aid.length > 32 || aid.length % 2 !== 0) {
      return false;
    }
    return /^[0-9A-F]+$/.test(aid);
  }

  private bytesToHex(bytes: number[]): string {
    return bytes.map((b: number) => {
      const v = b & 0xFF;
      return v.toString(16).padStart(2, '0').toUpperCase();
    }).join(' ');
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

  private errMsg(err: Object): string {
    const business = err as BusinessError;
    if (business && business.code !== undefined) {
      return `${business.code} ${business.message}`;
    }
    return JSON.stringify(err);
  }
}
