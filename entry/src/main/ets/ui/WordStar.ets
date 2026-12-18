import { WordBook, WordDetails } from '../article/WordBook';
import { notice } from './Controls';
import { TapGuard } from './TapGuard';

@Component
export struct WordStar {
  @Consume vocabulary: WordBook;
  @Prop word: string;
  details?: () => WordDetails;
  taps: TapGuard = new TapGuard();

  private saved(): boolean {
    // Notebook rows are already saved. Avoid scanning the collection for every visible star.
    return !this.details || this.vocabulary.has(this.word);
  }

  private async toggle(): Promise<void> {
    const ui = this.getUIContext();
    const word = this.word;
    const saved = this.vocabulary.has(word);
    try {
      if (saved) {
        await this.vocabulary.remove(word);
        notice(ui, '已从词语本移除');
      } else if (this.details) {
        await this.vocabulary.add(this.details());
        notice(ui, '已加入词语本');
      }
    } catch {
      notice(ui, '词语本更新失败，请重试');
    }
  }

  build() {
    Button({ type: ButtonType.Circle }) {
      SymbolGlyph(this.saved() ? $r('sys.symbol.star_fill') : $r('sys.symbol.star'))
        .fontSize(21).fontColor([$r('app.color.pine')])
    }.width(40).height(40).backgroundColor(Color.Transparent)
    .enabled(this.vocabulary.ready).opacity(this.vocabulary.ready ? 1 : 0.4)
    .accessibilityText((this.saved() ? '从词语本移除，' : '加入词语本，') + this.word)
    .onClick(this.taps.wrap(this.details ? this.word : 'remove', () => this.toggle()))
  }
}
