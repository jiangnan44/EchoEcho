import { common } from '@kit.AbilityKit';
import { LengthMetrics } from '@kit.ArkUI';
import { DictionarySearch, dictionaryInput, recentSearches, singleWord } from '../article/DictionarySearch';
import { LookupResult, WordToken } from '../article/Lookup';
import { Dictionary } from '../data/Dictionary';
import { Library } from '../data/Library';
import { Pronunciation } from '../playback/Pronunciation';
import { standaloneSpeaker } from '../playback/WordVoice';
import { BackAction, notice } from '../ui/Controls';
import { TapGuard } from '../ui/TapGuard';
import { WordRoute } from './WordPage';

@Component
export struct DictionaryPage {
  paths: NavPathStack = new NavPathStack();
  store: Library = new Library();
  @Consume @Watch('foregroundChanged') foreground: boolean;
  private speaker?: Pronunciation;
  private dictionary: Dictionary = new Dictionary();
  private index: DictionarySearch = new DictionarySearch('');
  private controller: SearchController = new SearchController();
  private scroller: Scroller = new Scroller();
  private taps: TapGuard = new TapGuard();
  private revision: number = 0;
  @State private query: string = '';
  @State private suggestions: string[] = [];
  @State private history: string[] = [];
  @State private loading: boolean = true;
  @State private unavailable: boolean = false;
  @State private opening: boolean = false;
  @State private problem: string = '';

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.speaker = standaloneSpeaker(context, () => this.store.voicePreference);
    this.history = this.store.dictionaryHistory;
    this.loadIndex(context);
  }

  private async updateHistory(words: string[]): Promise<void> {
    this.history = words;
    try {
      await this.store.saveDictionaryHistory(words);
    } catch {
      this.history = this.store.dictionaryHistory;
      notice(this.getUIContext(), words.length ? '搜索历史保存失败' : '搜索历史清空失败，请重试');
    }
  }

  private confirmClear(): void {
    this.getUIContext().showAlertDialog({
      title: '清空搜索历史？',
      message: '词语本中的收藏会保留。',
      primaryButton: { value: '取消', fontColor: $r('app.color.secondary'), action: this.taps.wrap('cancel-clear', () => {}) },
      secondaryButton: { value: '清空', fontColor: '#C34930',
        action: this.taps.wrap('confirm-clear', () => this.updateHistory([])) }
    });
  }

  private async loadIndex(context: common.UIAbilityContext): Promise<void> {
    try {
      this.index = await this.dictionary.prefixIndex(context);
      this.suggestions = this.index.suggest(this.query);
    } catch {
      this.unavailable = true;
    } finally {
      this.loading = false;
    }
  }

  private foregroundChanged(): void {
    if (!this.foreground) {
      this.speaker?.stop();
    }
  }

  private change(value: string): void {
    if (value === this.query) {
      return;
    }
    this.revision++;
    this.opening = false;
    this.query = value;
    this.problem = '';
    if (this.suggestions.length) {
      this.scroller.scrollToIndex(0);
    }
    this.suggestions = this.index.suggest(value);
  }

  private async search(value: string): Promise<void> {
    if (this.loading || this.opening || !this.speaker || !value.trim()) {
      return;
    }
    const word = this.index.resolve(value);
    if (!word) {
      this.problem = '请输入英文单词，或选择收录的短语';
      return;
    }
    const request = ++this.revision;
    this.opening = true;
    this.problem = '';
    this.controller.stopEditing();
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    let result: LookupResult;
    try {
      result = await this.dictionary.find(context, new WordToken(word, 0));
      result.preferExactSpelling();
    } catch {
      if (request !== this.revision) {
        return;
      }
      if (!singleWord(word)) {
        this.opening = false;
        this.problem = '暂时无法核对离线短语，请重试';
        return;
      }
      notice(this.getUIContext(), '离线词典暂不可用，正在查询在线释义');
      result = new LookupResult(word);
    }
    if (request !== this.revision) {
      return;
    }
    this.opening = false;
    const route: WordRoute = { result: result, speaker: this.speaker, onlineFirst: true };
    this.paths.pushPath({ name: 'word', param: route });
    if (this.history[0] !== word) {
      this.updateHistory(recentSearches([word, ...this.history]));
    }
  }

  @Builder
  historySection() {
    Row() {
      Text('最近搜索').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Blank()
      Button({ type: ButtonType.Capsule }) {
        Row({ space: 5 }) {
          SymbolGlyph($r('sys.symbol.trash')).fontSize(15).fontColor([$r('app.color.secondary')])
          Text('清空').fontSize(14).fontColor($r('app.color.secondary'))
        }
      }.height(44).padding({ left: 12, right: 4 }).backgroundColor(Color.Transparent)
      .accessibilityText('清空搜索历史').enabled(!this.opening)
      .onClick(this.taps.wrap('clear', () => this.confirmClear()))
    }.width('100%').margin({ top: 12, bottom: 6 })
    Scroll() {
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(10) } }) {
        ForEach(this.history, (word: string) => {
          Button({ type: ButtonType.Capsule }) {
            Text(word).fontFamily('serif').fontSize(18).fontColor($r('app.color.pine'))
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          }.constraintSize({ minHeight: 44, maxWidth: '100%' }).padding({ left: 16, right: 16, top: 8, bottom: 8 })
          .backgroundColor($r('app.color.tint')).accessibilityText('查询 ' + word)
          .onClick(this.taps.wrap('open:' + word, () => this.search(word)))
        }, (word: string) => word)
      }.width('100%').padding({ bottom: 16 })
    }.width('100%').layoutWeight(1).align(Alignment.Top)
  }

  @Builder
  suggestion(word: string) {
    Row({ space: 12 }) {
      Text() {
        Span(word.slice(0, dictionaryInput(this.query).length)).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.pine'))
        Span(word.slice(dictionaryInput(this.query).length)).fontColor($r('app.color.ink'))
      }.layoutWeight(1).fontFamily('serif').fontSize(20).maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(15).fontColor([$r('app.color.secondary')])
    }.width('100%').constraintSize({ minHeight: 55 }).padding({ top: 10, bottom: 10, right: 12 })
    .border({ width: { bottom: 0.6 }, color: $r('app.color.rule') })
    .accessibilityText('查询 ' + word)
    .onClick(this.taps.wrap('open:' + word, () => this.search(word)))
  }

  @Builder
  hint() {
    Column({ space: 12 }) {
      Stack() {
        SymbolGlyph($r('sys.symbol.character_book')).fontSize(35).fontColor([$r('app.color.pine')])
      }.width(76).height(76).borderRadius(38).backgroundColor($r('app.color.tint'))
      Text(this.query.trim() ? '没有匹配的离线建议' : '查词与发音')
        .fontSize(19).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text(this.query.trim() ? '仍可点「搜索」查询这个英文单词。' : '输入时仅匹配本机词库。\n选词或搜索后，自动加载在线释义。')
        .fontSize(15).lineHeight(24).fontColor($r('app.color.secondary')).textAlign(TextAlign.Center)
    }.padding({ left: 24, right: 24, top: 42 }).width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          BackAction({ paths: this.paths })
          Text('英汉词典').fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank().width(48)
        }.width('100%').height(60).padding({ left: 8, right: 8 }).justifyContent(FlexAlign.SpaceBetween)
        Column() {
          Row({ space: 10 }) {
            Search({ value: this.query, placeholder: '输入英文单词或短语', controller: this.controller })
              .height(44).layoutWeight(1).backgroundColor($r('app.color.tint')).fontColor($r('app.color.ink'))
              .placeholderColor($r('app.color.secondary')).enterKeyType(EnterKeyType.Search)
              .caretStyle({ color: $r('app.color.secondary') })
              .defaultFocus(true).onChange((value: string) => this.change(value))
              .onSubmit((value: string) => this.taps.wrap('submit', () => this.search(value))())
            Button('搜索').height(44).padding({ left: 16, right: 16 }).fontSize(16)
              .fontColor($r('app.color.on_pine')).backgroundColor($r('app.color.pine'))
              .enabled(!this.loading && !this.opening && !!this.query.trim())
              .onClick(this.taps.wrap('submit', () => this.search(this.query)))
          }.width('100%').margin({ top: 8 })
          if (this.problem || this.unavailable) {
            Text(this.problem || '离线建议暂不可用，仍可搜索英文单词。').fontSize(14).lineHeight(22)
              .fontColor($r('app.color.secondary')).margin({ top: 16 })
          }
          if (this.loading) {
            LoadingProgress().width(32).height(32).color($r('app.color.pine')).margin({ top: 32 })
          } else if (!this.query.trim() && this.history.length) {
            this.historySection()
          } else if (this.suggestions.length) {
            Row() {
              Text('离线建议').fontSize(13).fontColor($r('app.color.secondary'))
              Blank()
              Text(this.suggestions.length + ' 个').fontSize(13).fontColor($r('app.color.secondary'))
            }.height(44).width('100%').border({ width: { bottom: 0.6 }, color: $r('app.color.rule') })
            List({ scroller: this.scroller }) {
              ForEach(this.suggestions, (word: string) => {
                ListItem() { this.suggestion(word) }
              }, (word: string) => word)
            }.width('100%').layoutWeight(1)
          } else if (!this.problem && !this.unavailable) {
            this.hint()
          }
        }.layoutWeight(1).padding({ left: 21, right: 21 }).width('100%')
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }.hideTitleBar(true)
    .onWillHide(() => {
      this.revision++;
      this.opening = false;
      this.speaker?.stop();
    })
  }
}
