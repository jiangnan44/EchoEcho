import { ArticleTags, byline } from '../article/ArticleTags';
import { ArticleMetadata } from '../ui/ArticleMetadata';
import { LessonCandidates, suggestions } from '../data/SearchOptions';
import { TapGuard } from '../ui/TapGuard';
import { Book, Hit, SearchResult, Source, Story, errorMessage } from '../article/Article';
import { Library } from '../data/Library';
import { isNews, loadNews, News } from '../data/News';
import { Network } from '../data/Network';
import { loadWiki, searchWiki } from '../data/MediaWiki';
import { LessonPreview, Lessons, previewLesson, topicKeyword } from '../data/VoA';
import { LessonPreviews } from '../data/LessonPreviews';
import { BackAction, IconAction, notice } from '../ui/Controls';

@Component
export struct SearchPage {
  private taps: TapGuard = new TapGuard();
  @Consume navigationTaps: TapGuard;
  paths: NavPathStack = new NavPathStack();
  store: Library = new Library();
  @Link books: Book[];
  read: (story: Story) => void = () => {};
  refresh: () => Promise<void> = async () => {};
  private net: Network = new Network();
  private news: News = new News();
  private lessons: Lessons = new Lessons();
  private generation: number = 0;
  private visible = new Map<string, Hit>();
  private batchStart: number = 0;
  private measuring: number = -1;
  private shown: boolean = true;
  private firstShow: boolean = true;
  private candidates: LessonCandidates = new LessonCandidates();
  @State checking: boolean = false;
  @State hasBatch: boolean = false;
  @State failedChecks: boolean = false;
  @State batchIndex: number = 0;
  private previews: LessonPreviews = new LessonPreviews(
    (net: Network, hit: Hit) => this.measure(net, hit),
    (key: string, result?: LessonPreview) => this.report(key, result));
  @State labels: Map<string, ArticleTags> = new Map();
  private scroller: Scroller = new Scroller();
  @State source: Source = Source.UK;
  @State query: string = '';
  @State hits: Hit[] = [];
  @State online: Map<string, string> = new Map();
  @State resolved: Map<string, string> = new Map();
  @State next: string = '';
  @State searching: boolean = false;
  @State submitted: boolean = false;
  @State opening: string = '';
  @State problem: string = '';
  @State warning: string = '';

  private report(key: string, preview?: LessonPreview): void {
    if (this.source === Source.VOA) {
      if (preview?.story) {
        this.labels.set(key, preview.tags);
      }
      const accepted = this.candidates.finish(key, preview ? !!preview.story : undefined);
      if (accepted.length) {
        this.hits = this.hits.concat(accepted);
      }
      this.checking = this.candidates.pending().length > 0;
      this.failedChecks = this.candidates.hasFailures();
      if (this.shown && !this.checking && !this.failedChecks && this.hits.length > 0 &&
        this.hits.length === this.batchStart) {
        notice(this.getUIContext(), '这批没有新的可收藏文章');
      }
      return;
    }
    this.labels.set(key, preview?.tags ?? new ArticleTags());
    if (preview?.onlineReason) {
      this.online.set(key, preview.onlineReason);
    }
  }

  private async measure(net: Network, hit: Hit): Promise<LessonPreview> {
    if (this.saved(hit.key())) {
      const story = await this.store.find(this.resolved.get(hit.key()) ?? hit.key());
      if (story) {
        return new LessonPreview(story);
      }
    }
    if (hit.source === Source.VOA) {
      return previewLesson(net, hit);
    }
    if (isNews(hit.source)) {
      const story = await loadNews(net, hit);
      return new LessonPreview(story, story ? '' : '正文或授权信息无法确认');
    }
    return new LessonPreview(await loadWiki(net, hit));
  }

  private rowVisibility(hit: Hit, visible: boolean): void {
    if (hit.source === Source.VOA || hit.source !== this.source) {
      return;
    }
    if (visible) {
      this.visible.set(hit.key(), hit);
    } else {
      this.visible.delete(hit.key());
    }
    this.schedule();
  }

  private schedule(): void {
    clearTimeout(this.measuring);
    if (!this.shown || this.opening) {
      return;
    }
    if (this.source === Source.VOA) {
      this.previews.show(this.candidates.pending());
      return;
    }
    // Let fast swipes pass before requesting the visible article pages.
    this.measuring = setTimeout(() => {
      const needed: Hit[] = [];
      this.visible.forEach((hit: Hit, key: string) => {
        if (!this.labels.has(key)) {
          needed.push(hit);
        }
      });
      this.previews.show(needed);
    }, 250);
  }

  private checkBatch(retry: boolean = false): void {
    this.batchStart = this.hits.length;
    if (retry) {
      this.candidates.retry();
    } else {
      this.candidates.begin();
    }
    this.checking = this.candidates.pending().length > 0;
    this.hasBatch = this.candidates.hasMore();
    this.failedChecks = this.candidates.hasFailures();
    this.schedule();
  }

  private cancel(): void {
    this.generation++;
    clearTimeout(this.measuring);
    this.visible.clear();
    this.previews.clear();
    this.net.cancel();
    this.lessons.cancel();
    this.searching = false;
    this.opening = '';
  }

  private reset(): void {
    this.cancel();
    this.submitted = false;
    this.candidates = new LessonCandidates();
    this.checking = false;
    this.hasBatch = false;
    this.failedChecks = false;
    this.hits = [];
    this.labels.clear();
    this.online.clear();
    this.next = '';
    this.problem = '';
    this.warning = '';
  }

  private async search(more: boolean = false): Promise<void> {
    const keyword = this.query.trim();
    if (this.opening || (more && (this.searching || this.checking || (!this.next && !this.hasBatch)))) {
      return;
    }
    if (more && this.hasBatch) {
      this.checkBatch();
      return;
    }
    if (!keyword && this.source !== Source.VOA && !isNews(this.source)) {
      notice(this.getUIContext(), '请先输入英文关键词');
      return;
    }
    this.getUIContext().getFocusController().clearFocus();
    if (!more) {
      this.reset();
    }
    const current = ++this.generation;
    this.searching = true;
    this.problem = '';
    try {
      const result: SearchResult = this.source === Source.VOA ? await this.lessons.search(keyword, this.next) :
        isNews(this.source) ? await this.news.search(this.net, this.source, keyword, this.next) :
        await searchWiki(this.net, this.source, keyword, this.next);
      if (current !== this.generation) {
        return;
      }
      this.next = result.next;
      this.warning = result.warning;
      this.submitted = true;
      if (this.source === Source.VOA) {
        const added = this.candidates.append(result.items);
        if (more && !added && result.items.length) {
          this.next = '';
          this.warning = 'VOA 返回了重复内容，请尝试其他关键词。';
        }
        this.checkBatch();
      } else {
        const existing = new Set(this.hits.map(item => item.key()));
        const added = result.items.filter(item => !existing.has(item.key()));
        this.hits = this.hits.concat(added);
      }
      if (!more) {
        this.scroller.scrollToIndex(0);
      }
    } catch (error) {
      if (current === this.generation) {
        this.problem = errorMessage(error as Error, '无法加载文章，请稍后重试。');
      }
    } finally {
      if (current === this.generation) {
        this.searching = false;
      }
    }
  }

  private saved(key: string): boolean {
    const resolved = this.resolved.get(key) ?? key;
    return this.books.some(b => b.key === resolved);
  }

  private active(): boolean {
    const names = this.paths.getAllPathName();
    return this.shown && names[names.length - 1] === 'search';
  }

  private async remove(hit: Hit): Promise<void> {
    if (this.opening || !this.active() || !this.saved(hit.key())) {
      return;
    }
    const current = ++this.generation;
    this.opening = hit.key();
    try {
      await this.store.remove(this.resolved.get(hit.key()) ?? hit.key());
      await this.refresh();
      if (current === this.generation) {
        if (hit.source !== Source.VOA) {
          this.labels.delete(hit.key());
        }
        notice(this.getUIContext(), '已移除收藏');
      }
    } catch {
      if (current === this.generation) {
        notice(this.getUIContext(), '暂时无法移除收藏');
      }
    } finally {
      if (current === this.generation) {
        this.opening = '';
        this.schedule();
      }
    }
  }

  private toggleBookmark(hit: Hit): void {
    if (this.opening || this.searching || !this.active()) {
      return;
    }
    if (this.saved(hit.key())) {
      this.remove(hit);
    } else {
      this.open(hit, true);
    }
  }

  private readOnline(hit: Hit): void {
    if (this.active()) {
      this.paths.pushPath({ name: 'online', param: hit });
    }
  }

  private async open(hit: Hit, saveOnly: boolean): Promise<void> {
    const key = hit.key();
    if (this.opening || this.searching || !this.active()) {
      return;
    }
    if (isNews(hit.source) && !this.saved(key) && this.online.has(key)) {
      this.readOnline(hit);
      return;
    }
    clearTimeout(this.measuring);
    this.opening = key;
    const current = ++this.generation;
    try {
      let story = await this.store.find(this.resolved.get(key) ?? key);
      if (current !== this.generation) {
        return;
      }
      if (!story) {
        const preview = await this.previews.take(hit);
        if (current !== this.generation) {
          return;
        }
        story = preview.story;
        if (!story) {
          if (hit.source === Source.VOA) {
            this.hits = this.hits.filter(item => item.key() !== key);
            this.labels.delete(key);
            notice(this.getUIContext(), '该文章已不支持收藏');
            return;
          }
          this.report(key, preview);
          if (saveOnly) {
            notice(this.getUIContext(), '暂不支持收藏，点击文章可在线阅读');
          } else {
            this.readOnline(hit);
          }
          return;
        }
        this.labels.set(key, preview.tags);
        if (story.key !== key) {
          this.resolved.set(key, story.key);
          story = await this.store.find(story.key) ?? story;
        }
      }
      if (current !== this.generation || !this.active()) {
        return;
      }
      if (hit.source === Source.VOA && !story.published) {
        story.published = hit.published;
      }
      if (!saveOnly) {
        this.read(story);
      } else if (!story.savedAt) {
        await this.store.save(story);
        await this.refresh();
        if (current === this.generation) {
          notice(this.getUIContext(), '已收藏，可离线阅读');
        }
      }
    } catch (error) {
      if (current === this.generation) {
        if (!saveOnly && isNews(hit.source) && hit.url) {
          notice(this.getUIContext(), '正文暂不可用，尝试在线打开原文');
          this.readOnline(hit);
        } else {
          notice(this.getUIContext(), errorMessage(error as Error, '无法打开文章，请重试。'));
        }
      }
    } finally {
      if (current === this.generation) {
        this.opening = '';
        this.schedule();
      }
    }
  }

  private emptyText(): string {
    if (!this.submitted) {
      return '输入英文关键词，或试试上方推荐词';
    }
    if (this.source === Source.VOA) {
      return this.hasBatch || this.next ? '这批没有可收藏的文章，请加载更多' : '没有可收藏的文章，试试其他关键词';
    }
    if (this.source === Source.NIST || this.source === Source.Fed) {
      return '近期订阅中没有匹配的新闻，试试其他关键词';
    }
    return '没有匹配的文章，试试其他关键词';
  }

  private description(): string {
    if (this.source === Source.VOA) {
      return (this.query.trim() ? '按相关性排序' : '六个栏目的近期文章') + ' · 仅显示可收藏文章';
    }
    if (this.source === Source.UK) {
      return 'GOV.UK · 英国政府新闻，支持关键词搜索和翻页';
    }
    if (this.source === Source.NIST || this.source === Source.Fed) {
      return this.source + ' · 仅在近期新闻的标题和摘要中搜索';
    }
    return this.source === Source.Simple ? 'Simple English Wikipedia' : 'English Wikipedia';
  }

  @Builder
  option(source: Source, label: string, group: boolean) {
    Button(label).layoutWeight(1).height(38).fontSize(14).padding({ left: 3, right: 3 })
      .fontColor((group ? isNews(this.source) : this.source === source) ?
        $r('app.color.on_pine') : $r('app.color.secondary'))
      .backgroundColor((group ? isNews(this.source) : this.source === source) ?
        $r('app.color.pine') : Color.Transparent)
      .onClick(this.taps.wrap('source:' + label, () => {
        if (group ? !isNews(this.source) : this.source !== source) {
          this.reset();
          this.source = source;
          this.batchIndex = 0;
          if (this.query.trim() || source === Source.VOA || isNews(source)) {
            this.search();
          }
        }
      }))
  }

  @Builder
  keywordRow() {
    Row({ space: 6 }) {
      ForEach(suggestions(this.source, this.batchIndex), (word: string) => {
        Button(word).layoutWeight(1).height(36).fontSize(14).padding({ left: 3, right: 3 })
          .fontColor(topicKeyword(this.query) === topicKeyword(word) ? $r('app.color.on_pine') : $r('app.color.pine'))
          .backgroundColor(topicKeyword(this.query) === topicKeyword(word) ? $r('app.color.pine') : $r('app.color.tint'))
          .onClick(this.taps.wrap('suggestion:' + word, () => {
            this.query = word === '科学' || word === '商业' ? topicKeyword(word) : word;
            this.search();
          }))
      }, (word: string) => word)
      Button('换一批').height(36).fontSize(14).padding({ left: 7, right: 4 })
        .fontColor($r('app.color.pine')).backgroundColor(Color.Transparent)
        .onClick(this.taps.wrap('suggestions', () => { this.batchIndex++; }))
    }.width('90%').margin({ bottom: 10 })
  }

  @Builder
  metadata(hit: Hit) {
    ArticleMetadata({
      source: hit.source, section: hit.section,
      author: this.labels.get(hit.key())?.author || hit.author || byline(hit.source, ''),
      published: this.labels.get(hit.key())?.published || hit.published,
      words: this.labels.get(hit.key())?.words || hit.words,
      approximate: !this.labels.get(hit.key())?.words && hit.words > 0,
      difficulty: this.labels.get(hit.key())?.difficulty ?? '',
      pending: !this.labels.has(hit.key()) && !this.online.has(hit.key())
    })
  }

  @Builder
  result(hit: Hit) {
    Row() {
      Column({ space: 8 }) {
        Text(hit.title).fontSize(20).fontFamily('serif').fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        if (hit.summary) {
          Text(hit.summary).fontSize(15).lineHeight(22).fontColor($r('app.color.secondary'))
            .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        this.metadata(hit)
        if (this.online.has(hit.key()) && !this.saved(hit.key())) {
          Text(this.online.get(hit.key()) + ' · 仅在线阅读').fontSize(14).fontColor($r('app.color.pine'))
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start).padding({ top: 18, bottom: 18 })
      .onClick(this.taps.wrap('read:' + hit.key(), () => this.open(hit, false)))
      IconAction({
        icon: this.saved(hit.key()) ? $r('sys.symbol.bookmark_fill') :
          (this.online.has(hit.key()) ? $r('sys.symbol.link') : $r('sys.symbol.bookmark')),
        label: this.saved(hit.key()) ? '移除收藏' : (this.online.has(hit.key()) ? '在线阅读' : '收藏文章'),
        active: true, loading: this.opening === hit.key(), action: () => this.toggleBookmark(hit)
      })
    }.width('100%').border({ width: { bottom: 0.6 }, color: $r('app.color.rule') })
  }

  build() {
    NavDestination() {
      Column() {
        Row({ space: 2 }) {
          BackAction({ paths: this.paths })
          TextInput({ text: this.query, placeholder: '输入英文关键词' }).layoutWeight(1)
            .height(44).backgroundColor($r('app.color.tint')).fontColor($r('app.color.ink'))
            .placeholderColor($r('app.color.secondary')).enterKeyType(EnterKeyType.Search)
            .caretStyle({ color: $r('app.color.secondary') })
            .maxLength(100).cancelButton({ style: CancelButtonStyle.INPUT })
            .onChange((text: string) => {
              if (this.query !== text) {
                this.query = text;
                this.reset();
              }
            })
            .onSubmit(this.navigationTaps.wrap('search', () => this.search()))
          Button('搜索').width(56).height(48).fontColor($r('app.color.pine'))
            .backgroundColor(Color.Transparent)
            .onClick(this.navigationTaps.wrap('search', () => this.search()))
        }.width('100%').height(62).padding({ left: 4, right: 5 })
        Row() {
          this.option(Source.UK, '新闻', true)
          this.option(Source.VOA, Source.VOA, false)
          this.option(Source.Simple, Source.Simple, false)
          this.option(Source.English, Source.English, false)
        }.padding(4).backgroundColor($r('app.color.tint')).borderRadius(25).margin({ top: 10, bottom: 14 })
        .width('90%')
        if (isNews(this.source)) {
          Row({ space: 3 }) {
            this.option(Source.UK, '英国新闻', false)
            this.option(Source.NIST, '科技 · NIST', false)
            this.option(Source.Fed, '财经 · 美联储', false)
          }.width('90%').margin({ bottom: 12 })
        }
        this.keywordRow()
        List({ scroller: this.scroller }) {
          ListItem() {
            Row() {
              Text(this.description())
                .fontSize(13).lineHeight(20).fontColor($r('app.color.secondary')).layoutWeight(1)
              if (this.source === Source.VOA && (this.query.trim() || (!this.submitted && !this.searching))) {
                Button('推荐').fontSize(14).height(34).fontColor($r('app.color.pine'))
                  .backgroundColor(Color.Transparent)
                  .onClick(this.taps.wrap('recommended', () => {
                    this.query = '';
                    this.search();
                  }))
              }
            }.width('100%').padding({ bottom: 8 })
          }
          if (this.warning) {
            ListItem() { Text(this.warning).fontSize(14).fontColor($r('app.color.pine')) }
          }
          if (this.hits.length) {
            ForEach(this.hits, (item: Hit) => {
              ListItem() { this.result(item) }
                .onVisibleAreaChange([0], (visible: boolean) => this.rowVisibility(item, visible))
            }, (item: Hit) => item.key() + ':' + item.section + ':' + item.summary)
          } else if (!this.searching && !this.checking && !this.problem && !this.failedChecks) {
            ListItem() {
              Text(this.emptyText()).fontSize(15).fontColor($r('app.color.secondary')).padding({ top: 20 })
            }
          }
          if (this.failedChecks && !this.checking && !this.searching) {
            ListItem() {
              Button('部分文章检查失败，点此重试').fontSize(14).height(42).fontColor($r('app.color.pine'))
                .backgroundColor($r('app.color.tint')).enabled(!this.opening)
                .onClick(this.taps.wrap('retryChecks', () => this.checkBatch(true)))
            }
          }
          if (this.searching || this.checking) {
            ListItem() {
              Row() {
                LoadingProgress().width(32).height(32).color($r('app.color.pine'))
                if (this.checking) {
                  Text('筛选可收藏文章…').fontSize(14).fontColor($r('app.color.secondary')).margin({ left: 8 })
                }
              }.width('100%').height(72).justifyContent(FlexAlign.Center)
            }
          } else if (this.problem || this.next || this.hasBatch) {
            ListItem() {
              Column({ space: 12 }) {
                if (this.problem) {
                  Text(this.problem).fontColor($r('app.color.secondary')).fontSize(15)
                }
                Button(this.problem ? '重试' : '加载更多').height(44).backgroundColor($r('app.color.tint'))
                  .fontColor($r('app.color.pine')).onClick(this.taps.wrap('more', () => this.search(this.next.length > 0 || this.hasBatch)))
              }.width('100%').padding(18)
            }
          }
        }.layoutWeight(1).width('100%').padding({ left: 21, right: 21 })
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }.hideTitleBar(true)
    .onShown(() => {
      this.shown = true;
      if (this.firstShow) {
        this.firstShow = false;
        this.search();
      } else {
        this.schedule();
      }
    })
    .onHidden(() => {
      this.shown = false;
      clearTimeout(this.measuring);
      this.previews.show([]);
    })
    .onWillDisappear(() => this.cancel())
  }
}
