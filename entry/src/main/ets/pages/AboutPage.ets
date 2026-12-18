import { bundleManager } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { BackAction, IconAction, notice } from '../ui/Controls';
import { TapGuard } from '../ui/TapGuard';

@Component
export struct AboutPage {
  paths: NavPathStack = new NavPathStack();
  private taps: TapGuard = new TapGuard();
  @State private version: string = '';
  @State private notices: string = '';
  @State private showingNotices: boolean = false;

  aboutToAppear(): void {
    try {
      this.version = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).versionName;
    } catch {
      this.version = '';
    }
  }

  private async showNotices(): Promise<void> {
    try {
      if (!this.notices) {
        const manager = this.getUIContext().getHostContext()!.resourceManager;
        const data = await manager.getRawFileContent('THIRD_PARTY_NOTICES.txt');
        this.notices = util.TextDecoder.create('utf-8').decodeToString(data);
      }
      this.showingNotices = true;
    } catch {
      notice(this.getUIContext(), '暂时无法读取第三方声明，请重试');
    }
  }

  @Builder
  noticeSheet() {
    Column() {
      Row() {
        Text('第三方组件与许可').fontSize(19).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Blank()
        IconAction({ icon: $r('sys.symbol.xmark'), label: '关闭声明', action: () => { this.showingNotices = false; } })
      }.width('100%').padding({ left: 21, right: 8 })
      Scroll() {
        Text(this.notices).fontSize(14).lineHeight(22).fontColor($r('app.color.ink'))
          .copyOption(CopyOptions.InApp).width('100%').padding({ left: 21, right: 21, top: 10, bottom: 28 })
      }.layoutWeight(1).align(Alignment.Top)
    }.height('100%').width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          BackAction({ paths: this.paths })
          Text('关于').fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank().width(48)
        }.width('100%').height(60).padding({ left: 8, right: 8 }).justifyContent(FlexAlign.SpaceBetween)
        Scroll() {
          Column() {
            Image($r('app.media.echo_badge')).width(82).height(82).margin({ top: 22 }).accessibilityLevel('no')
            Text($r('app.string.app_name')).fontFamily('serif').fontSize(32).fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.ink')).margin({ top: 14 })
            if (this.version) {
              Text('版本 ' + this.version).fontSize(14).fontColor($r('app.color.secondary')).margin({ top: 6 })
            }
            Divider().color($r('app.color.rule')).margin({ top: 32, bottom: 22 })
            Text('EchoEcho 是一款英语阅读与听力应用。收藏喜欢的英文文章，离线阅读，听原声或朗读，轻点单词查看释义和发音。')
              .fontSize(16).lineHeight(27).fontColor($r('app.color.ink')).margin({ bottom: 24 })
            Button({ type: ButtonType.Normal }) {
              Row() {
                Text('第三方组件与许可').fontSize(16).fontColor($r('app.color.ink'))
                Blank()
                SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor([$r('app.color.pine')])
              }.width('100%').padding({ left: 16, right: 16 })
            }.width('100%').height(54).borderRadius(16).backgroundColor($r('app.color.tint'))
            .onClick(this.taps.wrap('notices', () => this.showNotices()))
            .bindSheet($$this.showingNotices, this.noticeSheet(), {
              height: SheetSize.LARGE, backgroundColor: $r('app.color.paper'), showClose: false
            })
          }.width('100%').padding({ left: 21, right: 21, bottom: 28 })
        }.layoutWeight(1).align(Alignment.Top)
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }.hideTitleBar(true)
  }
}
