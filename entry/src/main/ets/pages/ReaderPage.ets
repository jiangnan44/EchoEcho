import { TapGuard } from '../ui/TapGuard';
import { common } from '@kit.AbilityKit';
import { ListeningDefaults, SleepTimer } from '../playback/ListeningOptions';
import { LengthMetrics } from '@kit.ArkUI';
import { RepeatChip, SleepChip, SpeedChip } from '../ui/ListeningOptions';
import { ArticleTags } from '../article/ArticleTags';
import { ArticleMetadata } from '../ui/ArticleMetadata';
import { Block, Story, errorMessage } from '../article/Article';
import { LookupAction, LookupResult, Meaning, WordToken } from '../article/Lookup';
import { OnlineLookup } from '../data/OnlineLookup';
import { Dictionary } from '../data/Dictionary';
import { LookupText, WordHit } from '../ui/LookupText';
import { PronounceButton } from '../ui/PronounceButton';
import { WordDetails } from '../article/WordBook';
import { WordStar } from '../ui/WordStar';
import { WordRoute } from './WordPage';
import { Sentence } from '../article/Text';
import { Library, ReadingStyle } from '../data/Library';
import { timeLabel } from '../playback/OriginalPlayer';
import { Playback } from '../playback/Playback';
import { panelPhase, Phase } from '../playback/PlaybackPhase';
import { BackAction, IconAction, SourceLink, confirmRemoval, notice } from '../ui/Controls';

// The article is an immutable snapshot for the lifetime of this destination.
class Paragraphs implements IDataSource {
  blocks: Block[] = [];

  totalCount(): number {
    return this.blocks.length;
  }

  getData(index: number): Block {
    return this.blocks[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {}
  unregisterDataChangeListener(listener: DataChangeListener): void {}
}

@Component
export struct ReaderPage {
  private taps: TapGuard = new TapGuard();
  paths: NavPathStack = new NavPathStack();
  store: Library = new Library();
  story: Story = new Story();
  style: ReadingStyle = new ReadingStyle();
  refresh: () => void = () => {};
  @Consume @Watch('foregroundChanged') foreground: boolean;
  @Consume listening: ListeningDefaults;
  @Consume sleep: SleepTimer;
  @State repeatTotal: number = 1;
  @State repeatCurrent: number = 1;
  private tags: ArticleTags = new ArticleTags();
  private savedProgress: Promise<void> = Promise.resolve();
  private data: Paragraphs = new Paragraphs();
  private scroll: Scroller = new Scroller();
  private playback?: Playback;
  private manualScroll: boolean = false;
  private visible: boolean = true;
  private removed: boolean = false;
  private lastBlock: number = -1;
  private firstVisible: number = 0;
  private lastVisible: number = 0;
  @State saved: boolean = false;
  @State changing: boolean = false;
  @State phase: Phase = Phase.Closed;
  @State sentenceIndex: number = 0;
  @State sentence: Sentence = new Sentence(-1, 0, 0);
  @State failure: string = '';
  @State follow: boolean = true;
  @State original: boolean = false;
  @State speed: number = 1;
  @State elapsed: number = 0;
  @State duration: number = 0;
  @State dragTime: number = -1;
  private savedSecond: number = -1;
  private dictionary: Dictionary = new Dictionary();
  private online: OnlineLookup = new OnlineLookup();
  private inDetails: boolean = false;
  private viewport?: Area;
  private lookupId: number = 0;
  @State preview: LookupResult = new LookupResult('');
  @State selected: Sentence = new Sentence(-1, 0, 0);
  private anchorX: number = 0;
  private anchorY: number = 0;
  private above: boolean = false;
  private previewWidth: number = 0;

  aboutToAppear(): void {
    this.sleep.beforeExit = async () => {
      await this.playback?.close();
      await this.savedProgress;
    };
    this.data.blocks = this.story.blocks;
    this.tags = ArticleTags.fromStory(this.story);
    this.saved = this.story.savedAt > 0;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const changed = (phase: Phase, sentenceIndex: number, message: string): void => {
      this.repeatCurrent = this.playback?.repeat.current ?? 1;
      this.repeatTotal = this.playback?.repeat.total ?? 1;
      const original = this.playback?.isOriginal ?? false;
      this.phase = panelPhase(this.phase, phase, this.original === original);
      this.original = original;
      this.speed = this.playback?.speed ?? 1;
      if (this.original) {
        this.duration = this.playback?.durationMs ?? 0;
        this.elapsed = this.story.audioMs;
        this.sentence = new Sentence(-1, 0, 0);
        const second = Math.floor(this.elapsed / 1000);
        if (phase !== Phase.Playing || Math.abs(second - this.savedSecond) >= 5) {
          this.savedSecond = second;
          this.checkpoint();
        }
        return;
      }
      this.sentenceIndex = sentenceIndex;
      this.failure = message;
      if (phase === Phase.Closed || phase === Phase.Ended || phase === Phase.Error) {
        this.sentence = new Sentence(-1, 0, 0);
        this.lastBlock = -1;
      } else if (phase === Phase.Playing || phase === Phase.Paused) {
        this.sentence = this.playback?.queue[sentenceIndex] ?? new Sentence(-1, 0, 0);
        if (this.follow && this.visible && !this.preview.word && this.sentence.block !== this.lastBlock) {
          this.locate();
        }
      }
      if (phase !== Phase.Playing || sentenceIndex % 3 === 0) {
        this.savedProgress = this.checkpoint();
      }
    };
    this.playback = new Playback(this.story, context, this.store.voicePreference, this.listening, changed, () => {
      if (this.foreground) {
        notice(this.getUIContext(), '系统暂时无法开启后台播放，离开应用时将暂停');
      } else {
        this.playback?.pause();
      }
    });
  }

  aboutToDisappear(): void {
    this.lookupId++;
    this.online.cancel();
    this.sleep.beforeExit = undefined;
    this.visible = false;
    this.playback?.close();
    this.playback = undefined;
  }

  private foregroundChanged(): void {
    // Navigation to a word hides the reader but the ability remains in the foreground.
    if (!this.foreground && this.playback?.foregroundOnly) {
      this.playback.pause();
    } else if (!this.foreground) {
      this.playback?.words.stop();
    }
  }

  private locate(): void {
    this.follow = true;
    this.manualScroll = false;
    const target = this.sentence.block + 1;
    if (target > 0 && (target <= this.firstVisible || target >= this.lastVisible)) {
      this.scroll.scrollToIndex(target, false, ScrollAlign.CENTER);
    }
    this.lastBlock = this.sentence.block;
  }

  private async checkpoint(): Promise<void> {
    if (this.removed || !this.story.savedAt) {
      return;
    }
    try {
      await this.store.checkpoint(this.story);
    } catch {
      if (this.visible) {
        notice(this.getUIContext(), '进度保存失败');
      }
    }
  }

  private async toggleSaved(): Promise<void> {
    if (this.changing) {
      return;
    }
    this.changing = true;
    try {
      if (this.saved) {
        this.playback?.close();
        await this.store.remove(this.story.key);
        this.removed = true;
        this.refresh();
        if (this.visible) {
          this.paths.pop();
        }
      } else {
        await this.store.save(this.story);
        this.saved = true;
        this.refresh();
        if (this.visible) {
          notice(this.getUIContext(), '已收藏，可离线阅读');
        }
      }
    } catch (e) {
      notice(this.getUIContext(), errorMessage(e as Error, '收藏操作失败'));
    } finally {
      this.changing = false;
    }
  }

  private outsideTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      this.dismissWord();
    }
  }

  private dismissWord(): boolean {
    if (this.selected.block === -1) {
      return false;
    }
    this.lookupId++;
    this.online.cancel();
    this.playback?.words.stop();
    this.retainReadingPosition();
    this.selected = new Sentence(-1, 0, 0);
    this.preview = new LookupResult('');
    return true;
  }

  private retainReadingPosition(): void {
    if (this.sentence.block >= 0 && this.lastBlock !== this.sentence.block) {
      this.follow = false;
    }
  }

  private showWord(index: number, hit: WordHit): void {
    const area = this.viewport;
    if (!area) {
      return;
    }
    const width = Number(area.width);
    const y = Number(area.globalPosition.y);
    const x = hit.x - Number(area.globalPosition.x);
    this.previewWidth = Math.min(296, width - 28);
    const margin = this.previewWidth / 2 + 14;
    this.anchorX = Math.max(margin, Math.min(x, width - margin));
    this.above = (hit.top + hit.bottom) / 2 - y > Number(area.height) / 2;
    this.anchorY = (this.above ? hit.top - 9 : hit.bottom + 9) - y;
    this.selected = new Sentence(index, hit.token.start, hit.token.end);
    this.findWord(hit.token);
  }

  private async findWord(token: WordToken): Promise<void> {
    const request = ++this.lookupId;
    this.online.cancel();
    const loading = new LookupResult(token.word);
    loading.action = LookupAction.Loading;
    loading.message = '正在查词…';
    this.preview = loading;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const local = await this.dictionary.find(context, token);
      if (request !== this.lookupId) {
        return;
      }
      if (local.matches.length) {
        this.preview = local;
        return;
      }
      const searching = new LookupResult(token.word);
      searching.action = LookupAction.Loading;
      searching.message = '在线查词中…';
      this.preview = searching;
      const findBase = async (base: string): Promise<Meaning | undefined> => {
        const saved = await this.dictionary.find(context, new WordToken(base, 0));
        return saved.matches.find((m: Meaning) => m.label === '词条');
      };
      const result = await this.online.complete(local, this.store.onlineLookup, findBase);
      if (request === this.lookupId) {
        this.preview = result;
      }
    } catch {
      if (request === this.lookupId) {
        const error = new LookupResult(token.word);
        error.message = '词典读取失败，请重新点词';
        this.preview = error;
      }
    }
  }

  private async enableLookup(request: number, word: string): Promise<void> {
    try {
      await this.store.saveOnlineLookup(true);
      if (this.lookupId === request) {
        await this.findWord(new WordToken(word, 0));
      }
    } catch {
      notice(this.getUIContext(), '在线查词设置未保存，请重试');
    }
  }

  private openWord(): void {
    const result = this.preview;
    if (result.action === LookupAction.Loading) {
      return;
    }
    if (result.action === LookupAction.Enable) {
      const request = this.lookupId;
      this.getUIContext().showAlertDialog({
        title: '开启在线查词？',
        message: '离线未收录时，自动向 FreeDictionaryAPI.com 查询「' + result.word + '」等单词或原形。' +
          '缺少中文时，MyMemory 会提供参考翻译并长期保存提交的词。不会发送文章。可在设置中关闭。',
        primaryButton: { value: '暂不开启', action: this.taps.wrap('offline', () => { this.dismissWord(); }) },
        secondaryButton: { value: '开启并查询', action: this.taps.wrap('enable', () => this.enableLookup(request, result.word)) }
      });
      return;
    }
    if (result.action === LookupAction.Retry) {
      this.findWord(new WordToken(result.word, 0));
      return;
    }
    this.dismissWord();
    if (result.matches.length && this.playback) {
      this.inDetails = true;
      const route: WordRoute = { result: result, speaker: this.playback.words };
      this.paths.pushPath({ name: 'word', param: route });
    }
  }

  @Builder
  wordPreview() {
    Row({ space: 10 }) {
      Column({ space: 5 }) {
        Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
          Row({ space: 2 }) {
            Text(this.preview.word).fontSize(21).fontWeight(FontWeight.Bold).fontFamily('serif')
              .fontColor($r('app.color.ink')).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
            PronounceButton({ word: this.preview.word, speaker: this.playback?.words })
            if (this.preview.action !== LookupAction.Loading) {
              WordStar({ word: this.preview.word, details: () => new WordDetails(this.preview) })
            }
          }.constraintSize({ maxWidth: '100%' }).margin({ right: 2 })
          if (this.preview.matches.length && this.preview.matches[0].entry.word !== this.preview.word &&
            this.preview.matches[0].label !== '词条' && this.preview.matches[0].label !== '在线释义') {
            Text(this.preview.matches[0].label + ' ' + this.preview.matches[0].entry.word)
              .fontColor($r('app.color.pine')).fontSize(14).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          } else if (this.preview.matches.length && this.preview.matches[0].entry.ipa) {
            Text(this.preview.matches[0].entry.ipa).fontColor($r('app.color.secondary')).fontSize(14)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.width('100%')
        if (this.preview.message || this.preview.matches[0]?.outline()) {
          Text(this.preview.message || this.preview.matches[0].outline()).fontSize(16).lineHeight(23)
            .fontColor($r('app.color.ink')).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        if (this.preview.matches[0]?.entry.online?.reference) {
          Text('参考翻译 · ' + this.preview.matches[0].entry.online!.reference)
            .fontSize(15).fontColor($r('app.color.pine')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        if (this.preview.matches[0]?.entry.online?.source) {
          Text('FreeDictionaryAPI.com').fontSize(12).fontColor($r('app.color.secondary'))
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (this.preview.action === LookupAction.Loading) {
        LoadingProgress().width(20).height(20).color($r('app.color.pine'))
      } else if (this.preview.matches.length || this.preview.action !== LookupAction.None) {
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(17).fontColor([$r('app.color.pine')])
      }
    }.padding({ left: 17, right: 14, top: 13, bottom: 13 }).width(this.previewWidth)
    .backgroundColor($r('app.color.paper')).border({ width: 1, color: $r('app.color.rule') }).borderRadius(16)
    .shadow({ radius: 22, color: '#35132920', offsetY: 4 })
    .position({ x: this.anchorX, y: this.anchorY }).markAnchor({ x: '50%', y: this.above ? '100%' : 0 })
    .accessibilityDescription(this.preview.matches.length ? '查看词条详情' : this.preview.message)
    .onClick(this.taps.wrap('details-' + this.lookupId + '-' + this.preview.action, () => this.openWord()))
  }

  @Builder
  readerBar() {
    Row() {
      BackAction({ paths: this.paths })
      if (this.phase === Phase.Closed && this.sleep.seconds > 0) {
        SleepChip()
      }
      Blank()
      IconAction({
        icon: this.saved ? $r('sys.symbol.bookmark_fill') : $r('sys.symbol.bookmark'),
        label: this.saved ? '移除收藏' : '收藏文章', active: this.saved, disabled: this.changing,
        action: () => {
          if (this.saved) {
            confirmRemoval(this.getUIContext(), () => this.toggleSaved());
          } else {
            this.toggleSaved();
          }
        }
      })
      IconAction({
        icon: this.phase === Phase.Playing ? $r('sys.symbol.waveform_1') : $r('sys.symbol.headphones'),
        label: this.phase === Phase.Playing ? (this.original ? '正在播放，暂停原声' : '正在朗读，回到朗读处') :
          this.phase === Phase.Paused ? '继续播放' : '收听文章',
        active: true,
        action: () => {
          if (this.phase === Phase.Closed) {
            this.follow = true;
            this.dragTime = -1;
            this.playback?.start();
          } else if (this.phase === Phase.Playing && this.original) {
            this.playback?.pause();
          } else if (this.phase === Phase.Paused) {
            this.playback?.start();
          } else if (this.sentence.block >= 0) {
            this.locate();
          }
        }
      })
    }.height(58).width('100%').padding({ left: 8, right: 8 })
    .onTouch((event: TouchEvent) => this.outsideTouch(event))
  }

  @Builder
  heading() {
    Column({ space: 12 }) {
      LookupText({ content: this.story.title, typeSize: 31,
        selectedStart: this.selected.block === -2 ? this.selected.start : -1,
        selectedEnd: this.selected.block === -2 ? this.selected.end : -1,
        select: (hit: WordHit) => this.showWord(-2, hit) })
      ArticleMetadata({ source: this.story.source, author: this.tags.author, published: this.tags.published,
        words: this.tags.words, difficulty: this.tags.difficulty })
      Divider().color($r('app.color.rule')).margin({ top: 6 })
    }.alignItems(HorizontalAlign.Start).padding({ top: 12, bottom: 20 }).width('100%')
  }

  @Builder
  paragraph(block: Block, index: number) {
    LookupText({ content: block.text, typeSize: this.style.size + (block.heading ? 3 : 0),
      spacing: block.heading ? 0 : this.style.spacing,
      spokenStart: this.sentence.block === index ? this.sentence.start : -1,
      spokenEnd: this.sentence.block === index ? this.sentence.end : -1,
      selectedStart: this.selected.block === index ? this.selected.start : -1,
      selectedEnd: this.selected.block === index ? this.selected.end : -1,
      select: (hit: WordHit) => this.showWord(index, hit) })
      .margin({ top: block.heading ? 10 : 0, bottom: block.heading ? 12 : 16 })
  }

  @Builder
  attribution() {
    Column({ space: 10 }) {
      Divider().color($r('app.color.rule'))
      Text(this.story.credit).fontSize(14).lineHeight(21).fontColor($r('app.color.secondary'))
      Text('正文已提取并重新排版，省略图表和部分附录。')
        .fontSize(13).lineHeight(20).fontColor($r('app.color.secondary'))
      Flex({ wrap: FlexWrap.Wrap }) {
        SourceLink({ url: this.story.url, label: '查看原文' }).margin({ right: 14, bottom: 10 })
        if (this.story.revision) {
          SourceLink({ url: this.story.revision, label: '收藏版本' }).margin({ right: 14, bottom: 10 })
        }
        SourceLink({ url: this.story.terms, label: this.story.license })
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 12, bottom: 24 })
  }

  private label(): string {
    switch (this.phase) {
      case Phase.Preparing:
        return this.original ? '正在加载 VOA 原声…' : '准备朗读…';
      case Phase.NeedsVoice:
        return '系统朗读需要英文语音包';
      case Phase.Downloading:
        return '正在下载语音包…';
      case Phase.Error:
        return this.failure;
      case Phase.Ended:
        return '已听完';
      case Phase.Paused:
        return this.original ? 'VOA 原声 · 已暂停' : '已暂停 · 从本句开头继续';
      default:
        if (this.playback?.usesCori) {
          return this.playback.usedFallback ? '原声不可用，Cori 正在朗读' : 'Cori 正在朗读';
        }
        return this.original ? 'VOA 原声，正在播放' : this.playback?.usedFallback ? '原声不可用，正在系统朗读' : '正在系统朗读';
    }
  }

  @Builder
  playbackInfo() {
    Row({ space: 8 }) {
      Row() {
        if (this.phase === Phase.Playing) {
          SymbolGlyph($r('sys.symbol.speaker_wave_2_fill')).fontSize(21).fontColor([$r('app.color.pine')])
        } else {
          SymbolGlyph($r('sys.symbol.speaker_fill')).fontSize(16).fontColor([$r('app.color.secondary')])
          SymbolGlyph($r('sys.symbol.pause_fill')).fontSize(9).fontColor([$r('app.color.secondary')])
            .margin({ left: -3 })
        }
      }.width(21).height(21).justifyContent(FlexAlign.Center)
      .accessibilityGroup(true).accessibilityText(this.label())
      if (this.repeatTotal > 1) {
        Text('第 ' + this.repeatCurrent + ' 遍').fontSize(13).fontColor($r('app.color.secondary'))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).flexShrink(1)
      }
      Blank()
      if (this.original && this.duration > 0) {
        Text(timeLabel(this.dragTime >= 0 ? this.dragTime : this.elapsed) + ' / ' + timeLabel(this.duration))
          .fontSize(13).fontColor($r('app.color.secondary'))
      } else if (!this.original) {
        Text((this.sentenceIndex + 1) + ' / ' + this.playback!.queue.length + ' 句')
          .fontSize(13).fontColor($r('app.color.secondary'))
      }
    }.width('100%').constraintSize({ minHeight: 36 })
  }

  @Builder
  playerBar() {
    Column() {
      Row() {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start,
          space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(6) } }) {
          RepeatChip({ total: this.repeatTotal, setCount: (count: number, remember: boolean) => {
            if (remember) {
              this.listening.repeat = count;
            }
            this.playback?.repeat.reset(count);
            this.repeatTotal = count;
            this.repeatCurrent = 1;
          } })
          if (this.original && canIUse('SystemCapability.Multimedia.Media.VideoPlayer') &&
            (this.phase === Phase.Playing || this.phase === Phase.Paused)) {
            SpeedChip({ rate: this.speed, select: (value: number) => {
              if (!this.playback?.setSpeed(value)) {
                notice(this.getUIContext(), '暂时无法切换原声倍速，请重试');
              }
            } })
          }
          SleepChip()
        }.layoutWeight(1).margin({ top: 6, bottom: 6 })
        IconAction({ icon: $r('sys.symbol.xmark'), label: '关闭播放器', action: () => this.playback?.close() })
      }.width('100%').alignItems(VerticalAlign.Top).padding({ left: 21, right: 8, top: 6 })
      Column() {
        if (!this.follow && this.sentence.block >= 0) {
          Button('回到朗读处').height(38).fontSize(14).fontColor($r('app.color.pine')).backgroundColor($r('app.color.tint'))
            .margin({ top: 6 }).onClick(this.taps.wrap('locate', () => this.locate()))
        }
        if (this.phase === Phase.Playing || this.phase === Phase.Paused) {
          this.playbackInfo()
          if (this.original && this.duration > 0) {
            Slider({ value: this.dragTime >= 0 ? this.dragTime : this.elapsed, min: 0, max: this.duration })
              .selectedColor($r('app.color.pine')).blockColor($r('app.color.pine')).trackColor($r('app.color.rule'))
              .onChange((value: number, mode: SliderChangeMode) => {
                if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                  this.dragTime = -1;
                  this.elapsed = value;
                  this.playback?.seek(value);
                } else {
                  this.dragTime = value;
                }
              })
          } else if (!this.original) {
            Progress({ value: this.sentenceIndex + 1, total: this.playback!.queue.length })
              .color($r('app.color.pine')).backgroundColor($r('app.color.rule')).width('100%')
          }
          Row({ space: 28 }) {
            if (this.original) {
              IconAction({ icon: $r('sys.symbol.gobackward_15'), label: '后退 15 秒', disabled: !this.duration,
                action: () => this.playback?.seek(this.elapsed - 15000) })
            } else {
              IconAction({ icon: $r('sys.symbol.backward_end_fill'), label: '上一句', disabled: this.sentenceIndex === 0,
                action: () => this.playback?.move(-1) })
            }
            Button({ type: ButtonType.Circle }) {
              SymbolGlyph(this.phase === Phase.Playing ? $r('sys.symbol.pause_fill') : $r('sys.symbol.play_fill'))
                .fontColor([$r('app.color.on_pine')]).fontSize(25)
            }.width(56).height(56).backgroundColor($r('app.color.pine'))
            .accessibilityText(this.phase === Phase.Playing ? '暂停' : '继续')
            .onClick(this.taps.wrap('play', () => {
              if (this.phase === Phase.Playing) {
                this.playback?.pause();
              } else {
                this.playback?.start();
              }
            }))
            if (this.original) {
              IconAction({ icon: $r('sys.symbol.goforward_15'), label: '快进 15 秒', disabled: !this.duration,
                action: () => this.playback?.seek(this.elapsed + 15000) })
            } else {
              IconAction({ icon: $r('sys.symbol.forward_end_fill'), label: '下一句',
                disabled: this.sentenceIndex + 1 >= this.playback!.queue.length, action: () => this.playback?.move(1) })
            }
          }.margin({ top: 14 })
        } else {
          Text(this.label()).width('100%').fontColor($r('app.color.pine')).fontSize(14).maxLines(3)
            .margin({ top: 8, bottom: 12 })
          if (this.phase === Phase.NeedsVoice || this.phase === Phase.Error || this.phase === Phase.Ended) {
            Button(this.phase === Phase.NeedsVoice ? '下载并收听' : this.phase === Phase.Ended ? '重播' : '重试')
              .fontColor($r('app.color.on_pine')).backgroundColor($r('app.color.pine'))
              .onClick(this.taps.wrap('retry', () => this.playback?.start(this.phase === Phase.NeedsVoice)))
            if (this.phase === Phase.Error && this.playback?.usesCori) {
              Button('本次改用系统语音').backgroundColor(Color.Transparent).fontColor($r('app.color.pine'))
                .onClick(this.taps.wrap('system', () => this.playback?.retryWithSystem()))
            }
          }
        }
      }.width('100%').padding({ left: 21, right: 21, bottom: 14 })
    }.width('100%')
    .onTouch((event: TouchEvent) => this.outsideTouch(event))
    .border({ width: { top: 0.7 }, color: $r('app.color.rule') })
  }

  build() {
    NavDestination() {
      Column() {
        this.readerBar()
        Stack({ alignContent: Alignment.TopStart }) {
          List({ scroller: this.scroll, initialIndex: this.story.readAt }) {
            ListItem() { this.heading() }
            LazyForEach(this.data, (block: Block, index: number) => {
              ListItem() { this.paragraph(block, index) }
            }, (block: Block, index: number) => String(index))
            ListItem() { this.attribution() }
          }.width('100%').height('100%').padding({ left: 21, right: 21 })
          .onTouch((event: TouchEvent) => {
            this.outsideTouch(event);
            if (event.type === TouchType.Move) {
              this.manualScroll = true;
              this.follow = false;
            }
          })
          .onScrollStart(() => { this.dismissWord(); })
          .onScrollIndex((first: number, last: number) => {
            this.firstVisible = first;
            this.lastVisible = last;
            if (this.manualScroll) {
              this.story.readAt = Math.min(first, this.story.blocks.length);
            }
          })
          .onScrollStop(() => {
            if (this.manualScroll) {
              this.manualScroll = false;
              this.checkpoint();
            }
          })
          if (this.preview.word) {
            this.wordPreview()
          }
        }.width('100%').layoutWeight(1)
        .onAreaChange((_old: Area, area: Area) => {
          this.viewport = area;
          this.dismissWord();
        })
        if (this.phase !== Phase.Closed) {
          this.playerBar()
        }
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .hideTitleBar(true)
    .onBackPressed(() => this.dismissWord())
    .onShown(() => {
      this.visible = true;
      if (this.inDetails) {
        this.inDetails = false;
        this.retainReadingPosition();
      } else if (this.follow && this.sentence.block >= 0) {
        this.locate();
      }
    })
    .onHidden(() => {
      this.visible = false;
      this.dismissWord();
      this.checkpoint().then(() => this.refresh());
    })
  }
}
