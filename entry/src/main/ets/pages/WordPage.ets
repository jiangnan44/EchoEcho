import { DICTIONARY_SITE, OnlineLookup, TRANSLATION_SITE } from '../data/OnlineLookup';
import { Definition, LookupResult, Meaning, OnlineEntry, OnlineSense } from '../article/Lookup';
import { BackAction, notice, SourceLink } from '../ui/Controls';
import { Pronunciation } from '../playback/Pronunciation';
import { PronounceButton } from '../ui/PronounceButton';
import { WordBook, WordDetails } from '../article/WordBook';
import { WordStar } from '../ui/WordStar';
import { TapGuard } from '../ui/TapGuard';

export interface WordRoute {
  result: LookupResult;
  addition?: Meaning;
  onlineFirst?: boolean;
  speaker: Pronunciation;
}

@Component
export struct WordPage {
  @Consume vocabulary: WordBook;
  paths: NavPathStack = new NavPathStack();
  result: LookupResult = new LookupResult('');
  speaker?: Pronunciation;
  allowReference: boolean = false;
  onlineFirst: boolean = false;
  private taps: TapGuard = new TapGuard();
  private online: OnlineLookup = new OnlineLookup();
  private request: number = 0;
  private scroller: Scroller = new Scroller();
  private lastVisible: number = -1;
  private reveal: boolean = false;
  @State addition: Meaning | undefined = undefined;
  @State private loading: boolean = false;
  @State private problem: string = '';

  aboutToAppear(): void {
    if (this.onlineFirst) {
      this.showDefinitions();
    }
  }

  private async showDefinitions(): Promise<void> {
    if (this.loading || this.addition) {
      return;
    }
    const id = ++this.request;
    this.loading = true;
    this.problem = '';
    try {
      const result = await this.online.definitions(this.result.word, this.allowReference, this.result.matches);
      if (id !== this.request) {
        return;
      }
      if (!result.matches.length) {
        this.problem = result.message;
        return;
      }
      // Leave the reader's position alone if they scrolled away while waiting.
      this.reveal = !this.onlineFirst && this.lastVisible === this.onlineIndex();
      this.addition = result.matches[0];
      this.vocabulary.appendOnline(this.result.word, this.addition).catch(() => {
        notice(this.getUIContext(), '在线释义未能保存到词语本');
      });
    } catch {
      if (id === this.request) {
        this.problem = '加载在线释义失败，请重试';
      }
    } finally {
      if (id === this.request) {
        this.loading = false;
      }
    }
  }

  private onlineIndex(): number {
    // The dictionary credits or the missing-entry hint occupy one item.
    return this.result.matches.length + 1;
  }

  @Builder
  onlineSection(item: Meaning) {
    Column() {
      if (!this.onlineFirst) {
        Divider().color($r('app.color.rule'))
      }
      Row({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.character_book')).fontSize(20).fontColor([$r('app.color.pine')])
        Text('在线释义').fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.pine'))
      }.margin({ top: 18 })
      this.meaning(item)
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: this.onlineFirst ? 0 : 24 })
    .onSizeChange(() => {
      if (this.reveal) {
        this.reveal = false;
        this.scroller.scrollToIndex(this.onlineIndex(), true, ScrollAlign.START);
      }
    })
  }

  @Builder
  onlineAction() {
    Column({ space: 8 }) {
      if (this.problem) {
        Text(this.problem).fontSize(14).fontColor($r('app.color.secondary'))
      }
      if (this.loading) {
        Row({ space: 8 }) {
          LoadingProgress().width(19).height(19).color($r('app.color.pine'))
          Text('正在查询在线释义…').fontSize(16).fontColor($r('app.color.pine'))
        }.width('100%').height(46).justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.tint')).borderRadius(23)
      } else {
        Button({ type: ButtonType.Capsule }) {
          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.character_book')).fontSize(19).fontColor([$r('app.color.on_pine')])
            Text(this.problem ? '重新查询' : '在线释义')
              .fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.on_pine'))
          }
        }.width('100%').height(46).backgroundColor($r('app.color.pine'))
        .onClick(this.taps.wrap('definitions', () => this.showDefinitions()))
      }
    }.width('100%').padding({ top: this.onlineFirst ? 16 : 0, bottom: this.onlineFirst ? 0 : 24 })
  }

  @Builder
  onlineContent() {
    if (this.addition) {
      this.onlineSection(this.addition)
    } else {
      this.onlineAction()
    }
  }

  private hasSelectedEntry(): boolean {
    const word = this.result.word.toLowerCase();
    return this.addition?.entry.word.toLowerCase() === word ||
      this.result.matches.some((m: Meaning) => m.entry.word.toLowerCase() === word);
  }

  @Builder
  source(word: string, wiki: boolean) {
    SourceLink({
      label: wiki ? '中文维基词典' : 'WikDict · 英文维基词典',
      url: (wiki ? 'https://zh.wiktionary.org/wiki/' : 'https://en.wiktionary.org/wiki/') +
        encodeURIComponent(word.replace(/ /g, '_')) + (wiki ? '#英語' : '#English')
    })
  }

  private senses(group: string[]): string {
    const glosses = group.slice(1);
    if (glosses.length < 3) {
      return glosses.join('；');
    }
    return glosses.map((gloss: string, i: number) => (i + 1) + '. ' + gloss).join('\n');
  }

  @Builder
  wikiGlosses(entry: Definition) {
    this.source(entry.word, true)
    ForEach(entry.wiki, (group: string[]) => {
      Row({ space: 10 }) {
        if (group[0]) {
          Text(group[0]).fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.pine'))
            .backgroundColor($r('app.color.tint')).borderRadius(6).padding({ left: 8, right: 8, top: 3, bottom: 3 })
        }
        Text(this.senses(group)).layoutWeight(1).fontSize(17).lineHeight(27)
          .fontColor($r('app.color.ink')).copyOption(CopyOptions.InApp)
      }.alignItems(VerticalAlign.Top).width('100%').margin({ bottom: 10 })
    }, (group: string[]) => group[0])
  }

  @Builder
  translations(entry: Definition) {
    this.source(entry.word, false)
    ForEach(entry.wikdict, (group: string[]) => {
      Text(group[0]).fontSize(17).lineHeight(26).fontColor($r('app.color.ink'))
        .fontWeight(FontWeight.Medium).copyOption(CopyOptions.InApp)
      if (group.length > 1) {
        Text(group.slice(1).join(' · ')).fontSize(15).lineHeight(23).fontColor($r('app.color.secondary'))
          .margin({ top: 3 }).copyOption(CopyOptions.InApp)
      }
      Blank().height(12)
    }, (group: string[]) => group[0])
  }

  @Builder
  onlineMeaning(data: OnlineEntry) {
    if (data.reference) {
      Column({ space: 5 }) {
        Text('参考翻译 · MyMemory').fontSize(13).fontColor($r('app.color.pine'))
        Text(data.reference).fontSize(18).lineHeight(26).fontColor($r('app.color.ink')).copyOption(CopyOptions.InApp)
      }.width('100%').alignItems(HorizontalAlign.Start).padding(14)
      .backgroundColor($r('app.color.tint')).borderRadius(12).margin({ top: 14 })
    }
    ForEach(data.senses, (sense: OnlineSense, index: number) => {
      Column({ space: 5 }) {
        Text((index + 1) + '  ' + sense.part).fontColor($r('app.color.pine')).fontSize(15)
          .fontWeight(FontWeight.Medium)
        if (sense.chinese) {
          Text(sense.chinese).fontSize(18).lineHeight(26).fontColor($r('app.color.ink')).copyOption(CopyOptions.InApp)
        }
        Text(sense.english).fontSize(17).fontColor($r('app.color.ink')).lineHeight(26).copyOption(CopyOptions.InApp)
        if (sense.example) {
          Text(sense.example).fontSize(15).fontFamily('serif').fontStyle(FontStyle.Italic)
            .fontColor($r('app.color.secondary')).lineHeight(23).copyOption(CopyOptions.InApp)
            .padding({ left: 12 }).border({ width: { left: 2 }, color: $r('app.color.rule') }).margin({ top: 4 })
        }
      }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: 18 })
    }, (_sense: OnlineSense, index: number) => String(index))
    Flex({ wrap: FlexWrap.Wrap }) {
      if (data.source) {
        SourceLink({ label: 'FreeDictionaryAPI.com', url: DICTIONARY_SITE }).margin({ right: 16 })
        SourceLink({ label: '英文维基词典', url: data.source }).margin({ right: 16 })
        SourceLink({ label: 'CC BY-SA 4.0', url: 'https://creativecommons.org/licenses/by-sa/4.0/' })
          .margin({ right: 16 })
      }
      if (data.reference) {
        SourceLink({ label: 'MyMemory', url: TRANSLATION_SITE })
      }
    }.width('100%').margin({ top: 12 })
    if (data.reference) {
      Text('参考翻译可能与原文语境不同，请结合上下文判断。')
        .fontSize(13).lineHeight(21).fontColor($r('app.color.secondary'))
    }
  }

  @Builder
  meaning(item: Meaning) {
    Column() {
      if (item.label !== '在线释义' && (item.label !== '词条' || this.result.matches.length > 1)) {
        Text(item.label).fontSize(14).fontColor($r('app.color.pine')).margin({ bottom: 5 })
      }
      Row({ space: 4 }) {
        Text(item.entry.word).fontFamily('serif').fontWeight(FontWeight.Bold).fontSize(31)
          .fontColor($r('app.color.ink')).copyOption(CopyOptions.InApp).flexShrink(1)
        PronounceButton({ word: item.entry.word, speaker: this.speaker })
      }.constraintSize({ maxWidth: '100%' })
      if (item.entry.ipa) {
        Text(item.entry.ipa).fontSize(17).fontColor($r('app.color.secondary')).margin({ top: 4 })
      }
      if (item.entry.online) {
        this.onlineMeaning(item.entry.online)
      } else if (item.entry.wiki) {
        this.wikiGlosses(item.entry)
      } else if (item.entry.ipa) {
        SourceLink({ label: '音标 · 中文维基词典',
          url: 'https://zh.wiktionary.org/wiki/' + encodeURIComponent(item.entry.word.replace(/ /g, '_')) + '#英語' })
      }
      if (item.entry.wikdict) {
        this.translations(item.entry)
      }
      Divider().color($r('app.color.rule')).margin({ top: 12 })
    }.alignItems(HorizontalAlign.Start).padding({ top: 16 }).width('100%')
  }

  @Builder
  credits() {
    Column() {
      Text('词典数据').fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text('维基词典贡献者 · WikDict / DBnary（2026-11）与 Kaikki / Wiktextract（2026-12-13）。' +
        'EchoEcho 筛选并合并了释义、音标和词形，补充常用变形并建立离线索引。')
        .fontSize(13).lineHeight(21).fontColor($r('app.color.secondary')).margin({ top: 6 })
      Flex({ wrap: FlexWrap.Wrap }) {
        SourceLink({ label: 'WikDict', url: 'https://www.wikdict.com/page/download' }).margin({ right: 16 })
        SourceLink({ label: 'Kaikki', url: 'https://kaikki.org/zhwiktionary/' }).margin({ right: 16 })
        SourceLink({ label: 'CC BY-SA 4.0', url: 'https://creativecommons.org/licenses/by-sa/4.0/' })
      }
    }.alignItems(HorizontalAlign.Start).width('100%').padding({ top: 20, bottom: 24 })
  }

  build() {
    NavDestination() {
      Column() {
        Row({ space: 6 }) {
          BackAction({ paths: this.paths })
          Text(this.result.matches[0]?.entry.online ? '在线释义' : '英汉词典')
            .fontColor($r('app.color.ink')).fontSize(19).fontWeight(FontWeight.Medium)
          Blank()
          Text(this.result.word).fontColor($r('app.color.secondary')).fontSize(16)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).flexShrink(1)
          if (!this.hasSelectedEntry()) {
            PronounceButton({ word: this.result.word, speaker: this.speaker })
          }
          WordStar({ word: this.result.word, details: () => new WordDetails(this.result, this.addition) })
        }.width('100%').height(58).padding({ left: 8, right: 12 })
        List({ scroller: this.scroller }) {
          if (this.onlineFirst) {
            ListItem() { this.onlineContent() }
            if (this.result.matches.length) {
              ListItem() {
                Text('离线释义').fontSize(17).fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.pine')).margin({ top: 18 })
              }
            }
          }
          ForEach(this.result.matches, (item: Meaning) => {
            ListItem() { this.meaning(item) }
          }, (item: Meaning) => item.entry.word)
          if (!this.result.matches[0]?.entry.online) {
            if (this.result.matches.length) {
              ListItem() { this.credits() }
            } else if (!this.onlineFirst || (!this.loading && !this.addition)) {
              ListItem() {
                Text('离线词典暂未收录这个词').fontSize(15).fontColor($r('app.color.secondary'))
                  .padding({ top: 24, bottom: 24 })
              }
            }
            if (!this.onlineFirst) {
              ListItem() { this.onlineContent() }
            }
          }
        }.width('100%').layoutWeight(1).padding({ left: 21, right: 21 })
        .onScrollIndex((_first: number, last: number) => { this.lastVisible = last; })
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }.hideTitleBar(true)
    .onWillHide(() => {
      this.request++;
      this.reveal = false;
      this.online.cancel();
      this.loading = false;
      this.speaker?.stop();
    })
  }
}
