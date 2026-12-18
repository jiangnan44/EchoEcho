import { common } from '@kit.AbilityKit';
import { SavedWord, WordBook } from '../article/WordBook';
import { Library } from '../data/Library';
import { Pronunciation } from '../playback/Pronunciation';
import { standaloneSpeaker } from '../playback/WordVoice';
import { BackAction, Hint, notice } from '../ui/Controls';
import { PronounceButton } from '../ui/PronounceButton';
import { TapGuard } from '../ui/TapGuard';
import { WordStar } from '../ui/WordStar';
import { WordRoute } from './WordPage';

@Component
export struct WordBookPage {
  paths: NavPathStack = new NavPathStack();
  store: Library = new Library();
  @Consume @Watch('filterWords') vocabulary: WordBook;
  @Consume @Watch('foregroundChanged') foreground: boolean;
  @State @Watch('filterWords') private query: string = '';
  @State private filtered: SavedWord[] = [];
  private taps: TapGuard = new TapGuard();
  private speaker?: Pronunciation;
  private visible: boolean = false;
  private opening: boolean = false;

  aboutToAppear(): void {
    this.filterWords();
    this.speaker = standaloneSpeaker(this.getUIContext().getHostContext() as common.UIAbilityContext,
      () => this.store.voicePreference);
  }

  private filterWords(): void {
    this.filtered = this.vocabulary.filter(this.query);
  }

  private foregroundChanged(): void {
    if (!this.foreground) {
      this.speaker?.stop();
    }
  }

  private async open(item: SavedWord): Promise<void> {
    if (this.opening || !this.speaker) {
      return;
    }
    this.opening = true;
    try {
      const details = await this.vocabulary.open(item);
      if (this.visible && this.vocabulary.has(item.word)) {
        const route: WordRoute = { result: details.result, addition: details.addition, speaker: this.speaker };
        this.paths.pushPath({ name: 'word', param: route });
      }
    } catch {
      if (this.visible) {
        notice(this.getUIContext(), '暂时无法打开词条，请重试');
      }
    } finally {
      this.opening = false;
    }
  }

  @Builder
  entryRow(item: SavedWord) {
    Row({ space: 4 }) {
      Column({ space: 6 }) {
        Text(item.word).fontFamily('serif').fontSize(22).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.ink')).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(item.gloss || '暂无释义，点开可在线查询').fontSize(15).lineHeight(22)
          .fontColor($r('app.color.secondary')).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('收藏于 ' + item.collectionDay).fontSize(12).fontColor($r('app.color.secondary'))
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      PronounceButton({ word: item.word, speaker: this.speaker })
      WordStar({ word: item.word, taps: this.taps })
    }.width('100%').padding({ top: 16, bottom: 16 })
    .border({ width: { bottom: 0.6 }, color: $r('app.color.rule') })
    .onClick(this.taps.wrap('open:' + item.key, () => this.open(item)))
  }

  @Builder
  entries() {
    Row() {
      Text((this.query.trim() ? '找到 ' : '共 ') + this.filtered.length + ' 个词语')
        .fontSize(13).fontColor($r('app.color.secondary'))
      Blank()
      Text('最近收藏在前').fontSize(13).fontColor($r('app.color.secondary'))
    }.width('100%').height(46).border({ width: { bottom: 0.6 }, color: $r('app.color.rule') })
    if (this.filtered.length) {
      List() {
        ForEach(this.filtered, (item: SavedWord) => {
          ListItem() { this.entryRow(item) }
        }, (item: SavedWord) => item.key + '/' + item.savedAt + '/' + item.gloss)
      }.layoutWeight(1).width('100%')
    } else {
      Text('没有匹配的词语').fontSize(16).fontColor($r('app.color.secondary')).margin({ top: 38 })
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          BackAction({ paths: this.paths })
          Text('词语本').fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank().width(48)
        }.width('100%').height(60).padding({ left: 8, right: 8 }).justifyContent(FlexAlign.SpaceBetween)
        if (this.vocabulary.items.length) {
          Column() {
            Search({ value: this.query, placeholder: '搜索词语或释义' })
              .height(44).backgroundColor($r('app.color.tint')).fontColor($r('app.color.ink'))
              .placeholderColor($r('app.color.secondary')).margin({ top: 8 })
              .caretStyle({ color: $r('app.color.secondary') })
              .onChange((value: string) => { this.query = value; })
            this.entries()
          }.padding({ left: 21, right: 21 }).layoutWeight(1).width('100%')
        } else {
          Blank().layoutWeight(2)
          if (this.vocabulary.failed) {
            Hint({ title: '词语本暂不可用', detail: '暂时无法读取本机的词语，请重试。', label: '重试',
              action: () => this.vocabulary.load() })
          } else if (this.vocabulary.ready) {
            Hint({ title: '还没有收藏的词语', detail: '阅读时轻点英文单词，再点查词浮窗或词典右上角的星标，就能在这里复习。',
              label: '去读文章', action: () => { this.paths.pop(); } })
          } else {
            LoadingProgress().color($r('app.color.pine')).width(32).height(32)
          }
          Blank().layoutWeight(3)
        }
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }.hideTitleBar(true)
    .onShown(() => { this.visible = true; })
    .onWillHide(() => {
      this.visible = false;
      this.speaker?.stop();
    })
  }
}
