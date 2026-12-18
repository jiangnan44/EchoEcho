import { TapGuard } from './TapGuard';
import { textToSpeech } from '@kit.CoreSpeechKit';
import { errorMessage } from '../article/Article';
import { CORI_ID } from '../playback/CoriAudio';
import { Library } from '../data/Library';
import { VoiceCatalog, voiceDetails, voiceId, voiceLocale, voiceName, voiceStatus } from '../playback/VoiceCatalog';
import { installVoice, listVoices } from '../playback/Voices';
import { IconAction } from './Controls';

type Voice = textToSpeech.VoiceInfo;

@Component
export struct VoiceCell {
  private taps: TapGuard = new TapGuard();
  store: Library = new Library();
  @State private catalog: VoiceCatalog = new VoiceCatalog();
  @State private preferred: string = '';
  @State private checking: boolean = false;
  @State private choosing: boolean = false;
  @State private pending: string = '';
  @State private problem: string = '';

  aboutToAppear(): void {
    this.preferred = this.store.voicePreference;
    this.refresh();
  }

  private async refresh(): Promise<void> {
    if (this.checking || this.pending) {
      return;
    }
    this.checking = true;
    this.problem = '';
    try {
      this.catalog = await listVoices();
    } catch (error) {
      this.problem = errorMessage(error as Error, '暂时无法检查系统音色');
    } finally {
      this.checking = false;
    }
  }

  private async select(voice?: Voice): Promise<void> {
    if ((voice && this.checking) || this.pending) {
      return;
    }
    const key = voice ? voiceId(voice) : CORI_ID;
    this.pending = key;
    this.problem = '';
    try {
      if (voice?.status === 'GA') {
        this.catalog = await installVoice(voice);
        this.catalog.requireInstalled(key);
      }
      await this.store.saveVoice(key);
      this.preferred = key;
      this.choosing = false;
    } catch (error) {
      this.problem = errorMessage(error as Error, '暂时无法使用该音色，请重试');
    } finally {
      this.pending = '';
    }
  }

  private currentLabel(): string {
    if (this.preferred === CORI_ID) {
      return 'Cori · 英式英语';
    }
    const current = this.catalog.selected(this.preferred);
    if (current) {
      return voiceName(current) + ' · ' + voiceLocale(current);
    }
    return this.checking ? '正在检查音色…' : '选择英文朗读音色';
  }

  private statusLabel(): string {
    if (this.preferred === CORI_ID) {
      return '应用内';
    }
    const current = this.catalog.selected(this.preferred);
    return current ? voiceStatus(current) : '查看';
  }

  private selected(voice: Voice): boolean {
    const current = this.catalog.selected(this.preferred);
    return this.preferred !== CORI_ID && current !== undefined && voiceId(current) === voiceId(voice);
  }

  @Builder
  englishRow(voice: Voice) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Text(voiceName(voice)).fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(voiceDetails(voice) + (voice.status === 'GA' ? '' : ' · ' + voiceStatus(voice)))
            .fontSize(13).fontColor($r('app.color.secondary'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.pending === voiceId(voice)) {
          LoadingProgress().width(24).height(24).color($r('app.color.pine'))
        } else if (voice.status === 'GA') {
          Text('下载并使用').fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.pine'))
        } else if (this.selected(voice)) {
          SymbolGlyph($r('sys.symbol.checkmark_circle_fill')).fontSize(24).fontColor([$r('app.color.pine')])
        }
      }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    }.width('100%').borderRadius(18).enabled(!this.checking && !this.pending)
    .backgroundColor(this.selected(voice) ? $r('app.color.tint') : Color.Transparent)
    .accessibilityText(voiceName(voice) + '，' + voiceDetails(voice) + '，' +
      (voice.status === 'GA' ? '下载并使用' : this.selected(voice) ? '已选中' : '使用此音色'))
    .onClick(this.taps.wrap('voice:' + voiceId(voice), () => this.select(voice)))
  }

  @Builder
  coriRow() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Text('Cori').fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
          Text('英式英语 · 女声 · 应用内离线').fontSize(13).fontColor($r('app.color.secondary'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.pending === CORI_ID) {
          LoadingProgress().width(24).height(24).color($r('app.color.pine'))
        } else if (this.preferred === CORI_ID) {
          SymbolGlyph($r('sys.symbol.checkmark_circle_fill')).fontSize(24).fontColor([$r('app.color.pine')])
        }
      }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    }.width('100%').borderRadius(18).enabled(!this.pending)
    .backgroundColor(this.preferred === CORI_ID ? $r('app.color.tint') : Color.Transparent)
    .accessibilityText('Cori，英式英语，应用内离线，' + (this.preferred === CORI_ID ? '已选中' : '使用此音色'))
    .onClick(this.taps.wrap('voice:' + CORI_ID, () => this.select()))
  }

  @Builder
  picker() {
    Column() {
      Row() {
        Text('朗读音色').fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Blank()
        IconAction({ icon: $r('sys.symbol.xmark'), label: '关闭音色选择', action: () => { this.choosing = false; } })
      }.width('100%')
      Text('单词发音和没有原声的文章朗读使用所选音色。')
        .fontSize(14).lineHeight(21).fontColor($r('app.color.secondary')).margin({ bottom: 16 })
      this.coriRow()
      Divider().color($r('app.color.rule')).margin({ top: 16, bottom: 16 })
      Text('系统英文音色').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        .margin({ bottom: 8 })
      if (this.problem) {
        Text(this.problem).fontSize(14).fontColor($r('app.color.pine'))
        Button('重新检查').height(42).margin({ top: 8, bottom: 12 }).backgroundColor($r('app.color.tint'))
          .fontColor($r('app.color.pine')).onClick(this.taps.wrap('refresh', () => this.refresh()))
      } else if (this.checking && !this.catalog.english.length) {
        LoadingProgress().width(32).height(32).color($r('app.color.pine'))
      } else if (!this.catalog.english.length) {
        Text('当前系统没有可用的英文音色').fontSize(15).fontColor($r('app.color.ink'))
      }
      ForEach(this.catalog.english, (voice: Voice) => {
        this.englishRow(voice)
      }, (voice: Voice) => voiceId(voice) + ':' + voice.status)
      if (this.catalog.others.length) {
        Divider().color($r('app.color.rule')).margin({ top: 22, bottom: 18 })
        Text('其他系统音色').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Text('以下音色不用于英文朗读。').fontSize(13).fontColor($r('app.color.secondary')).margin({ top: 6 })
        ForEach(this.catalog.others, (voice: Voice) => {
          Row({ space: 10 }) {
            Text(voiceName(voice)).fontSize(15).fontColor($r('app.color.ink'))
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).flexShrink(1)
            Text(voiceDetails(voice)).fontSize(13).fontColor($r('app.color.secondary'))
            Blank()
            Text(voiceStatus(voice)).fontSize(13).fontColor($r('app.color.secondary'))
          }.width('100%').constraintSize({ minHeight: 46 })
        }, (voice: Voice) => voiceId(voice) + ':' + voice.status)
      }
    }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 22, right: 22, top: 8, bottom: 24 })
  }

  build() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        SymbolGlyph($r('sys.symbol.waveform_1')).fontSize(21).fontColor([$r('app.color.pine')])
        Text(this.currentLabel()).layoutWeight(1).fontSize(16).fontColor($r('app.color.ink'))
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.statusLabel()).fontSize(14).fontColor($r('app.color.pine'))
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(17).fontColor([$r('app.color.secondary')])
      }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 12, top: 10, bottom: 10 })
    }.width('100%').borderRadius(18).backgroundColor($r('app.color.tint'))
    .accessibilityText('选择朗读音色，' + this.currentLabel() + '，' + this.statusLabel())
    .onClick(this.taps.wrap('voices', () => {
      this.choosing = true;
      this.refresh();
    }))
    .bindSheet($$this.choosing, this.picker(), {
      height: SheetSize.FIT_CONTENT, backgroundColor: $r('app.color.paper'), showClose: false
    })
  }
}
