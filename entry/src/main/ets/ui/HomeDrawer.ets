import { IconAction } from './Controls';
import { TapGuard } from './TapGuard';

@Component
export struct HomeDrawer {
  private taps: TapGuard = new TapGuard();
  @Prop ready: boolean = false;
  dismiss: () => void = () => {};
  select: (name: string) => void = () => {};

  @Builder
  item(name: string, label: string, icon: Resource, enabled: boolean) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 16 }) {
        SymbolGlyph(icon).fontSize(23).fontColor([$r('app.color.pine')])
        Text(label).fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Blank()
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(15).fontColor([$r('app.color.secondary')])
      }.width('100%').padding({ left: 14, right: 14 })
    }.width('100%').height(58).borderRadius(14).backgroundColor(Color.Transparent)
    .accessibilityText(label).enabled(enabled)
    .onClick(this.taps.wrap(name, () => this.select(name)))
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        Image($r('app.media.echo_badge')).width(46).height(46).accessibilityLevel('no')
        Text($r('app.string.app_name')).fontSize(24).fontFamily('serif').fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.ink')).flexShrink(1).maxLines(1)
        Blank()
        IconAction({ icon: $r('sys.symbol.xmark'), label: '关闭菜单', action: this.dismiss })
      }.width('100%').padding({ left: 8, top: 18, bottom: 21 })
      Divider().color($r('app.color.rule')).margin({ bottom: 12 })
      this.item('vocabulary', '词语本', $r('sys.symbol.word_book'), this.ready)
      this.item('dictionary', '词典', $r('sys.symbol.character_book'), this.ready)
      this.item('settings', '设置', $r('sys.symbol.gearshape'), this.ready)
      this.item('about', '关于', $r('sys.symbol.info_circle'), true)
      this.item('sources', '来源与私隐', $r('sys.symbol.info_shield'), true)
    }.width('82%').constraintSize({ maxWidth: 320 }).height('100%')
    .padding({ left: 14, right: 14 }).backgroundColor($r('app.color.paper'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .gesture(PanGesture({ direction: PanDirection.Left, distance: 24 })
      .onActionEnd((event: GestureEvent) => {
        if (event.offsetX < -48) {
          this.dismiss();
        }
      }))
  }
}
