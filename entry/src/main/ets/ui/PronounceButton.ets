import { Pronunciation } from '../playback/Pronunciation';
import { notice } from './Controls';
import { TapGuard } from './TapGuard';

@Component
export struct PronounceButton {
  @Prop word: string;
  speaker?: Pronunciation;
  @State private speaking: boolean = false;
  private taps: TapGuard = new TapGuard();

  private pronounce(): void {
    if (!this.speaker) {
      return;
    }
    this.speaker.play(this.word, (failed: boolean) => {
      this.speaking = false;
      if (failed) {
        notice(this.getUIContext(), '暂时无法发音，请重试');
      }
    });
    this.speaking = true;
  }

  build() {
    Button({ type: ButtonType.Circle }) {
      Stack() {
        SymbolGlyph(this.speaking ? $r('sys.symbol.waveform_1') : $r('sys.symbol.speaker_wave_2_fill'))
          .fontSize(16).fontColor([this.speaking ? $r('app.color.on_pine') : $r('app.color.pine')])
      }.width(28).height(28).borderRadius(14)
      .backgroundColor(this.speaking ? $r('app.color.pine') : $r('app.color.tint'))
    }.width(40).height(40).backgroundColor(Color.Transparent)
    .accessibilityText((this.speaking ? '正在发音，' : '发音，') + this.word)
    .onClick(this.taps.wrap(this.word, () => this.pronounce()))
  }
}
