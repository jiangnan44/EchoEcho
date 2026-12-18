import { text } from '@kit.ArkGraphics2D';
import { WordToken, wordAt } from '../article/Lookup';
import { TapGuard } from './TapGuard';

export class WordHit {
  token: WordToken;
  x: number;
  top: number;
  bottom: number;

  constructor(token: WordToken, x: number, top: number, bottom: number) {
    this.token = token;
    this.x = x;
    this.top = top;
    this.bottom = bottom;
  }
}

// Keep one layout per paragraph. Only split the selected word and the current spoken sentence.
@Component
export struct LookupText {
  content: string = '';
  typeSize: number = 18;
  spacing: number = 0;
  @Prop spokenStart: number = -1;
  @Prop spokenEnd: number = -1;
  @Prop selectedStart: number = -1;
  @Prop selectedEnd: number = -1;
  select: (hit: WordHit) => void = () => {};
  private controller: TextController = new TextController();
  private taps: TapGuard = new TapGuard();

  private tap(event: ClickEvent): void {
    const ui = this.getUIContext();
    const x = ui.vp2px(event.x);
    const y = ui.vp2px(event.y);
    const layout = this.controller.getLayoutManager();
    const token = wordAt(this.content, layout.getGlyphPositionAtCoordinate(x, y).position);
    if (!token) {
      return;
    }
    const boxes = layout.getRectsForRange({ start: token.start, end: token.end },
      text.RectWidthStyle.TIGHT, text.RectHeightStyle.TIGHT);
    for (const box of boxes) {
      const r = box.rect;
      if (x >= r.left && x <= r.right && y >= r.top && y <= r.bottom) {
        const top = event.windowY - event.y;
        const center = event.windowX - event.x + ui.px2vp((r.left + r.right) / 2);
        const hit = new WordHit(token, center, top + ui.px2vp(r.top), top + ui.px2vp(r.bottom));
        this.taps.wrap('word-' + token.start, () => this.select(hit))();
        return;
      }
    }
  }

  private breaks(): number[] {
    const points = [0, this.content.length];
    for (const offset of [this.selectedStart, this.selectedEnd, this.spokenStart, this.spokenEnd]) {
      if (offset > 0 && offset < this.content.length && !points.includes(offset)) {
        points.push(offset);
      }
    }
    return points.sort((a: number, b: number) => a - b);
  }

  build() {
    Text(undefined, { controller: this.controller }) {
      ForEach(this.breaks().slice(1), (end: number, index: number) => {
        Span(this.content.slice(this.breaks()[index], end))
          .fontWeight(!this.spacing ? FontWeight.Bold :
            end > this.spokenStart && end <= this.spokenEnd ? FontWeight.Medium : FontWeight.Normal)
          .fontColor(end > this.selectedStart && end <= this.selectedEnd ? $r('app.color.pine') : $r('app.color.ink'))
          .decoration({ type: end > this.selectedStart && end <= this.selectedEnd ?
            TextDecorationType.Underline : TextDecorationType.None, color: $r('app.color.pine') })
          .textBackgroundStyle({ color: end > this.spokenStart && end <= this.spokenEnd ?
            $r('app.color.highlight') : Color.Transparent, radius: 4 })
      }, (end: number) => end + '-' + this.spokenStart + '-' + this.spokenEnd + '-' +
        this.selectedStart + '-' + this.selectedEnd)
    }.fontSize(this.typeSize).fontFamily('serif').lineHeight(this.spacing ? this.typeSize * this.spacing : undefined)
    .width('100%').copyOption(CopyOptions.InApp)
    .onClick((event: ClickEvent) => this.tap(event))
  }
}
