import { ARI_HARD, ARI_MEDIUM, ARI_MIN_SENTENCES, ARI_MIN_WORDS } from '../article/Readability';
import { TapGuard } from '../ui/TapGuard';
import { Library, ReadingStyle } from '../data/Library';
import { ListeningSettings } from '../ui/ListeningOptions';
import { VoiceCell } from '../ui/VoiceCell';
import { BackAction, notice } from '../ui/Controls';
import { errorMessage } from '../article/Article';

@Component
export struct SettingsPage {
  private taps: TapGuard = new TapGuard();
  paths: NavPathStack = new NavPathStack();
  store: Library = new Library();
  @Link style: ReadingStyle;
  @State online: boolean = false;
  @State savingLookup: boolean = false;

  aboutToAppear(): void {
    this.online = this.store.onlineLookup;
  }

  private async setOnline(enabled: boolean): Promise<void> {
    if (this.savingLookup || enabled === this.online) {
      return;
    }
    this.savingLookup = true;
    this.online = enabled;
    try {
      await this.store.saveOnlineLookup(enabled);
    } catch {
      this.online = this.store.onlineLookup;
      notice(this.getUIContext(), '在线查词设置未保存，请重试');
    } finally {
      this.savingLookup = false;
    }
  }

  private async select(value: number, font: boolean): Promise<void> {
    const next = new ReadingStyle();
    next.size = font ? value : this.style.size;
    next.spacing = font ? this.style.spacing : value;
    this.style = next;
    try {
      await this.store.saveStyle(next);
    } catch {
      notice(this.getUIContext(), '本次修改暂时无法保存');
    }
  }

  @Builder
  option(name: string, value: number, font: boolean) {
    Button(name).height(42).layoutWeight(1).fontSize(15)
      .fontColor((font ? this.style.size : this.style.spacing) === value ? $r('app.color.on_pine') : $r('app.color.ink'))
      .backgroundColor((font ? this.style.size : this.style.spacing) === value ? $r('app.color.pine') : Color.Transparent)
      .onClick(this.taps.wrap((font ? 'font:' : 'spacing:') + value, () => this.select(value, font)))
  }

  @Builder
  section(title: string) {
    Text(title).fontColor($r('app.color.ink')).fontSize(16).fontWeight(FontWeight.Medium)
      .margin({ top: 24, bottom: 12 })
  }

  @Builder
  difficultyBand(label: string, range: string) {
    Column({ space: 4 }) {
      Text(label).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.pine'))
      Text(range).fontSize(13).fontColor($r('app.color.secondary')).textAlign(TextAlign.Center)
    }.layoutWeight(1)
  }

  @Builder
  difficultyGuide() {
    Column({ space: 10 }) {
      Text('ARI（自动可读性指数）根据平均词长和句长估算难度。分数越高，文章通常越难读。')
        .fontSize(14).lineHeight(23).fontColor($r('app.color.secondary'))
      Row() {
        this.difficultyBand('较易', '低于 ' + ARI_MEDIUM)
        this.difficultyBand('适中', ARI_MEDIUM + ' 至不足 ' + ARI_HARD)
        this.difficultyBand('较难', ARI_HARD + ' 及以上')
      }.width('100%').padding({ top: 14, bottom: 14 }).backgroundColor($r('app.color.tint')).borderRadius(16)
      Text('例如，ARI 8.5 属于「适中」。分档使用原始分数，显示时保留一位小数。正文少于 ' +
        ARI_MIN_WORDS + ' 个词或不足 ' + ARI_MIN_SENTENCES + ' 句时不评分。')
        .fontSize(14).lineHeight(23).fontColor($r('app.color.secondary'))
      Text('选文时也要考虑生词和背景知识。ARI 无法衡量你对话题的熟悉程度。')
        .fontSize(14).lineHeight(23).fontColor($r('app.color.secondary'))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          BackAction({ paths: this.paths })
          Text('设置').fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank().width(48)
        }.width('100%').height(60).padding({ left: 8, right: 8 }).justifyContent(FlexAlign.SpaceBetween)
        Scroll() {
          Column() {
            Text('The sea is still moving. I sit by the window and listen.')
              .fontFamily('serif').fontSize(this.style.size).lineHeight(this.style.size * this.style.spacing)
              .fontColor($r('app.color.ink')).padding(18).backgroundColor($r('app.color.tint'))
              .width('100%').borderRadius(16).margin({ top: 12 })
            this.section('正文字号')
            Row() {
              this.option('小', 16, true)
              this.option('标准', 19, true)
              this.option('大', 22, true)
            }.padding(4).width('100%').backgroundColor($r('app.color.tint')).borderRadius(26)
            this.section('行距')
            Row() {
              this.option('紧凑', 1.5, false)
              this.option('舒适', 1.75, false)
              this.option('宽松', 2, false)
            }.padding(4).width('100%').backgroundColor($r('app.color.tint')).borderRadius(26)
            Row() {
              Text('在线查词').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.online }).selectedColor($r('app.color.pine'))
                .accessibilityText('在线查词').enabled(!this.savingLookup)
                .onChange((enabled: boolean) => this.setOnline(enabled))
            }.width('100%').margin({ top: 22, bottom: 8 })
            Text('阅读时遇到离线未收录的词会自动联网查询。提供参考翻译的 MyMemory 会长期保存收到的词。')
              .fontSize(14).lineHeight(23).fontColor($r('app.color.secondary'))
            this.section('英文语音')
            VoiceCell({ store: this.store })
            this.section('播放偏好')
            ListeningSettings()
            this.section('文章难度说明 · ARI')
            this.difficultyGuide()
          }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 21, right: 21, bottom: 28 })
        }.layoutWeight(1).align(Alignment.Top)
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }.hideTitleBar(true)
  }
}
