import { ArticleMetadata } from '../ui/ArticleMetadata';
import { TapGuard } from '../ui/TapGuard';
import { systemDateTime } from '@kit.BasicServicesKit';
import { ListeningDefaults, SleepTimer } from '../playback/ListeningOptions';
import { SleepChip } from '../ui/ListeningOptions';
import { common } from '@kit.AbilityKit';
import { Book, Hit, Story, errorMessage } from '../article/Article';
import { Library, ReadingStyle } from '../data/Library';
import { IconAction, Hint, notice } from '../ui/Controls';
import { HomeDrawer } from '../ui/HomeDrawer';
import { AboutPage } from './AboutPage';
import { SourcesPage } from './SourcesPage';
import { SearchPage } from './SearchPage';
import { SettingsPage } from './SettingsPage';
import { OnlinePage } from './OnlinePage';
import { WordPage, WordRoute } from './WordPage';
import { WordBook } from '../article/WordBook';
import { WordBookPage } from './WordBookPage';
import { DictionaryPage } from './DictionaryPage';
import { ReaderPage } from './ReaderPage';

@Entry
@Component
struct Index {
  private taps: TapGuard = new TapGuard();
  @Provide foreground: boolean = true;
  // A second tap can land on the next page's button at the same position during navigation.
  @Provide navigationTaps: TapGuard = new TapGuard();
  @Provide @Watch('saveListening') listening: ListeningDefaults = new ListeningDefaults();
  @Provide sleep: SleepTimer = new SleepTimer(
    () => systemDateTime.getUptime(systemDateTime.TimeType.STARTUP), () => this.exitWhenDue());
  private store: Library = new Library();
  @Provide vocabulary: WordBook = new WordBook(this.store);
  private paths: NavPathStack = new NavPathStack();
  private current: Story = new Story();
  private opening: boolean = false;
  private revision: number = 0;
  @State books: Book[] = [];
  @State style: ReadingStyle = new ReadingStyle();
  @State ready: boolean = false;
  @State problem: string = '';
  @State private drawerOpen: boolean = false;

  private setDrawer(open: boolean): void {
    this.getUIContext().animateTo({ duration: 230, curve: Curve.EaseOut }, () => {
      this.drawerOpen = open;
    });
  }

  onBackPress(): boolean {
    if (!this.drawerOpen) {
      return false;
    }
    this.setDrawer(false);
    return true;
  }

  aboutToAppear(): void {
    this.start();
  }

  onPageHide(): void {
    this.foreground = false;
  }

  onPageShow(): void {
    this.foreground = true;
    this.sleep.refresh();
  }

  aboutToDisappear(): void {
    this.sleep.cancel();
  }

  private async exitWhenDue(): Promise<void> {
    const ability = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await this.sleep.beforeExit?.();
    } finally {
      try {
        await ability.terminateSelf();
      } catch {
        notice(this.getUIContext(), '定时已结束，请手动退出应用');
      }
    }
  }

  private async start(): Promise<void> {
    this.problem = '';
    try {
      this.style = await this.store.open(this.getUIContext().getHostContext() as common.UIAbilityContext);
      this.listening = this.store.loadListening();
      this.books = await this.store.list();
      this.ready = true;
      this.vocabulary.load();
    } catch (error) {
      this.problem = errorMessage(error as Error, '暂时无法打开收藏库');
    }
  }

  private async saveListening(): Promise<void> {
    if (!this.ready) {
      return;
    }
    try {
      await this.store.saveListening(this.listening);
    } catch {
      notice(this.getUIContext(), '播放偏好暂时无法保存，本次仍然生效');
    }
  }

  private async refresh(): Promise<void> {
    const request = ++this.revision;
    try {
      const books = await this.store.list();
      if (request === this.revision) {
        this.books = books;
      }
    } catch {
      notice(this.getUIContext(), '收藏列表更新失败，请重试');
    }
  }

  private read(story: Story): void {
    this.current = story;
    this.paths.pushPath({ name: 'reader' });
  }

  private async openBook(key: string): Promise<void> {
    if (this.opening) {
      return;
    }
    this.opening = true;
    try {
      const story = await this.store.find(key);
      if (story && !this.paths.size() && !this.drawerOpen) {
        this.read(story);
      }
    } catch (error) {
      notice(this.getUIContext(), errorMessage(error as Error, '无法读取文章'));
    } finally {
      this.opening = false;
    }
  }

  private async remove(key: string): Promise<void> {
    try {
      await this.store.remove(key);
      await this.refresh();
      notice(this.getUIContext(), '已移除收藏');
    } catch {
      notice(this.getUIContext(), '暂时无法移除收藏');
    }
  }

  @Builder
  destination(name: string, param: object) {
    if (name === 'search') {
      SearchPage({ paths: this.paths, store: this.store, books: $books,
        read: (item: Story) => this.read(item), refresh: () => this.refresh() })
    } else if (name === 'online') {
      OnlinePage({ paths: this.paths, hit: param as Hit })
    } else if (name === 'word') {
      WordPage({ paths: this.paths, result: (param as WordRoute).result, speaker: (param as WordRoute).speaker,
        addition: (param as WordRoute).addition, onlineFirst: (param as WordRoute).onlineFirst === true,
        allowReference: this.store.onlineLookup })
    } else if (name === 'vocabulary') {
      WordBookPage({ paths: this.paths, store: this.store })
    } else if (name === 'dictionary') {
      DictionaryPage({ paths: this.paths, store: this.store })
    } else if (name === 'reader') {
      ReaderPage({ paths: this.paths, store: this.store, story: this.current, style: this.style,
        refresh: () => this.refresh() })
    } else if (name === 'settings') {
      SettingsPage({ paths: this.paths, store: this.store, style: $style })
    } else if (name === 'about') {
      AboutPage({ paths: this.paths })
    } else if (name === 'sources') {
      SourcesPage({ paths: this.paths })
    }
  }

  @Builder
  shelfItem(book: Book) {
    Column({ space: 12 }) {
      Text(book.title).fontFamily('serif').fontSize(22).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.ink')).width('100%').maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
      ArticleMetadata({ source: book.source, author: book.author, published: book.published,
        words: book.words, difficulty: book.difficulty,
        progress: book.readAt > 0 ? '已读 ' + Math.round(100 * book.readAt / book.size) + '%' : '未读' })
    }
    .padding({ top: 21, bottom: 21 }).width('100%')
    .border({ width: { bottom: 0.6 }, color: $r('app.color.rule') })
    .onClick(this.taps.wrap('read:' + book.key, () => this.openBook(book.key)))
    .gesture(LongPressGesture({ repeat: false }).onAction(this.taps.wrap('remove:' + book.key, () => {
      this.remove(book.key);
    })))
  }

  @Builder
  shelf() {
    Column() {
      Row() {
        IconAction({ navigationKey: 'leading',
          icon: $r('sys.symbol.line_3_horizontal'), label: '打开菜单',
          action: () => this.setDrawer(true) })
        Text('我的文章').fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        IconAction({ navigationKey: 'search',
          icon: $r('sys.symbol.magnifyingglass'), label: '搜索文章', disabled: !this.ready,
          action: () => { this.paths.pushPath({ name: 'search' }); } })
      }.width('100%').height(60).padding({ left: 8, right: 8 }).justifyContent(FlexAlign.SpaceBetween)
      if (this.sleep.seconds > 0) {
        SleepChip().margin({ bottom: 8 })
      }
      if (this.ready && this.books.length) {
        List() {
          ListItem() {
            Row() {
              Text(this.books.length + ' 篇收藏').fontSize(13).fontColor($r('app.color.secondary'))
              Blank()
              Text('最近收藏在前').fontSize(13).fontColor($r('app.color.secondary'))
            }.height(48).width('100%').border({ width: { bottom: 0.6 }, color: $r('app.color.rule') })
          }
          ForEach(this.books, (book: Book) => {
            ListItem() { this.shelfItem(book) }
          }, (book: Book) => book.key + '/' + book.readAt)
        }.width('100%').layoutWeight(1).padding({ left: 21, right: 21 })
      } else {
        Blank().layoutWeight(2)
        if (this.problem) {
          Hint({ title: '收藏库暂不可用', detail: this.problem, label: '重试', action: () => this.start() })
        } else if (this.ready) {
          Hint({ title: '还没有收藏的文章', detail: '搜索感兴趣的英文文章，收藏后就能离线阅读和收听。', label: '搜索英文文章',
            action: () => { this.paths.pushPath({ name: 'search' }); } })
        } else {
          LoadingProgress().color($r('app.color.pine')).width(32).height(32)
        }
        Blank().layoutWeight(3)
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .accessibilityLevel(this.drawerOpen ? 'no-hide-descendants' : 'auto')
  }

  build() {
    Navigation(this.paths) {
      Stack({ alignContent: Alignment.TopStart }) {
        this.shelf()
        if (this.drawerOpen) {
          Row().width('100%').height('100%').backgroundColor('#660B211E')
            .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
            .accessibilityText('收起菜单').transition(TransitionEffect.OPACITY)
            .onClick(this.taps.wrap('drawer-mask', () => this.setDrawer(false)))
          HomeDrawer({
            ready: this.ready,
            dismiss: () => this.setDrawer(false),
            select: (name: string) => {
              if (this.drawerOpen && !this.paths.size()) {
                this.drawerOpen = false;
                this.paths.pushPath({ name: name });
              }
            }
          }).transition(TransitionEffect.move(TransitionEdge.START))
        }
      }.width('100%').height('100%')
    }
    .mode(NavigationMode.Stack).hideTitleBar(true).navDestination(this.destination)
    .backgroundColor($r('app.color.paper'))
  }
}
