import { common } from '@kit.AbilityKit';
import { TapGuard } from './TapGuard';

@Component
export struct IconAction {
  @Consume navigationTaps: TapGuard;
  private taps: TapGuard = new TapGuard();
  navigationKey: string = '';
  @Prop icon: Resource;
  @Prop label: string;
  @Prop active: boolean = false;
  @Prop loading: boolean = false;
  @Prop disabled: boolean = false;
  action: () => void = () => {
  };

  build() {
    Button({ type: ButtonType.Circle }) {
      if (this.loading) {
        LoadingProgress().width(28).height(28).color($r('app.color.pine'))
      } else {
        SymbolGlyph(this.icon).fontSize(23)
          .fontColor([this.active ? $r('app.color.pine') : $r('app.color.ink')])
      }
    }
    .width(48)
    .height(48)
    .backgroundColor(Color.Transparent)
    .enabled(!this.disabled && !this.loading)
    .opacity(this.disabled ? 0.35 : 1)
    .accessibilityText(this.label)
    .onClick(this.navigationKey ? this.navigationTaps.wrap(this.navigationKey, this.action) :
      this.taps.wrap('icon', this.action))
  }
}

@Component
export struct BackAction {
  paths: NavPathStack = new NavPathStack();

  build() {
    IconAction({
      navigationKey: 'leading',
      icon: $r('sys.symbol.arrow_left'), label: '返回', action: () => {
        this.paths.pop();
      }
    })
  }
}

@Component
export struct Hint {
  private taps: TapGuard = new TapGuard();
  @Prop title: string;
  @Prop detail: string;
  @Prop label: string;
  action: () => void = () => {
  };

  build() {
    Column({ space: 14 }) {
      Stack() {
        SymbolGlyph($r('sys.symbol.book')).fontSize(35).fontColor([$r('app.color.pine')])
      }
      .width(80)
      .height(80)
      .borderRadius(40)
      .backgroundColor($r('app.color.tint'))
      .margin({ bottom: 6 })

      Text(this.title).fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
      Text(this.detail).fontSize(15).lineHeight(24).textAlign(TextAlign.Center).fontColor($r('app.color.secondary'))
      Button(this.label)
        .height(48)
        .padding({ left: 28, right: 28 })
        .margin({ top: 10 })
        .backgroundColor($r('app.color.pine'))
        .fontColor($r('app.color.on_pine'))
        .onClick(this.taps.wrap('hint', this.action))
    }.width('100%').padding({ left: 28, right: 28 })
  }
}

export function notice(ctx: UIContext, text: string): void {
  try {
    ctx.getPromptAction().showToast({ message: text });
  } catch {
    // The window may have closed while a request was in flight.
  }
}

export function confirmRemoval(ctx: UIContext, remove: () => void): void {
  const taps = new TapGuard();
  ctx.showAlertDialog({
    title: '移除收藏？',
    message: '将删除这篇文章的本机正文、原声缓存和阅读、收听进度。',
    primaryButton: {
      value: '取消', fontColor: $r('app.color.secondary'), action: taps.wrap('cancel', () => {})
    },
    secondaryButton: { value: '移除', fontColor: '#C34930', action: taps.wrap('remove', remove) }
  });
}

@Component
export struct SourceLink {
  private taps: TapGuard = new TapGuard();
  url: string = '';
  label: string = '';

  private async open(): Promise<void> {
    if (!this.url.startsWith('https://')) {
      return;
    }
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await context.openLink(this.url);
    } catch {
      notice(this.getUIContext(), '无法在浏览器中打开链接');
    }
  }

  build() {
    Text(this.label).fontSize(15).fontColor($r('app.color.pine')).decoration({ type: TextDecorationType.Underline })
      .constraintSize({ minHeight: 40 })
      .onClick(this.taps.wrap('link', () => this.open()))
  }
}
