import { webview } from '@kit.ArkWeb';
import { Hit, Source } from '../article/Article';
import { newsId } from '../data/News';
import { BackAction, Hint, SourceLink } from '../ui/Controls';

// Keep the publisher's page separate from the local reader, library and playback pipeline.
@Component
export struct OnlinePage {
  paths: NavPathStack = new NavPathStack();
  hit: Hit = new Hit(Source.UK, '', '', '');
  private controller: webview.WebviewController = new webview.WebviewController();
  @State failed: boolean = false;

  private allowed(url: string): boolean {
    const id = newsId(this.hit.source, url);
    return !!id && id === this.hit.remoteId;
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          BackAction({ paths: this.paths })
          Text(this.hit.source + ' · 在线阅读').fontColor($r('app.color.ink')).fontSize(18).layoutWeight(1)
          if (this.allowed(this.hit.url)) {
            SourceLink({ url: this.hit.url, label: '浏览器打开' })
          }
        }.width('100%').height(62).padding({ left: 4, right: 18 })
        if (!this.allowed(this.hit.url)) {
          Text('无法确认原文地址').fontColor($r('app.color.secondary'))
        } else if (this.failed) {
          Column() {
            Hint({ title: '原文加载失败', detail: '请检查网络，或在浏览器中打开原文。', label: '重试',
              action: () => { this.failed = false; } })
          }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Web({ src: this.hit.url, controller: this.controller, incognitoMode: true })
            .width('100%').layoutWeight(1)
            .javaScriptAccess(false).fileAccess(false).domStorageAccess(false).cacheMode(CacheMode.Online)
            .onLoadIntercept(event => event.data.isMainFrame() && !this.allowed(event.data.getRequestUrl().split('#')[0]))
            .onErrorReceive(event => {
              if (event.request.isMainFrame()) {
                this.failed = true;
              }
            })
            .onHttpErrorReceive(event => {
              if (event.request.isMainFrame()) {
                this.failed = true;
              }
            })
        }
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }.hideTitleBar(true)
  }
}
