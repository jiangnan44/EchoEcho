import { BackAction } from '../ui/Controls';

@Component
export struct SourcesPage {
  paths: NavPathStack = new NavPathStack();

  @Builder
  section(icon: Resource, title: string, first: string, second: string) {
    Column({ space: 10 }) {
      Row({ space: 10 }) {
        SymbolGlyph(icon).fontSize(21).fontColor([$r('app.color.pine')])
        Text(title).fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      }
      Text(first).fontSize(15).lineHeight(25).fontColor($r('app.color.secondary'))
      Text(second).fontSize(15).lineHeight(25).fontColor($r('app.color.secondary'))
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 22, bottom: 22 })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          BackAction({ paths: this.paths })
          Text('来源与私隐').fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank().width(48)
        }.width('100%').height(60).padding({ left: 8, right: 8 }).justifyContent(FlexAlign.SpaceBetween)
        Scroll() {
          Column() {
            Column({ space: 6 }) {
              Text('保存在本机').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.pine'))
              Text('收藏的文章和词语、已保存的释义、阅读与收听进度以及个人偏好都保存在本机。离线也能阅读和复习。移除文章会保留词语本里的词。')
                .fontSize(15).lineHeight(25).fontColor($r('app.color.ink'))
            }.width('100%').alignItems(HorizontalAlign.Start).padding(16)
            .backgroundColor($r('app.color.tint')).borderRadius(16).margin({ top: 12 })
            this.section($r('sys.symbol.magnifyingglass'), '搜索关键词',
              '搜索英文百科、简明英文、VOA 或 GOV.UK 时，关键词只发给当前选择的来源。切换到这些来源时，已输入的关键词会随新查询一起发送。',
              '搜索美国国家标准与技术研究院（NIST）或美联储的新闻时，应用下载近期文章列表，在本机筛选。点「换一批」只更换推荐词。')
            Divider().color($r('app.color.rule'))
            this.section($r('sys.symbol.book'), '文章与原文',
              'VOA 文章分批读取，只显示可收藏的结果。新闻和百科按列表可见范围读取正文。词数和难度在本机计算，百科日期为最近修订日期。',
              '文章末尾可查看作者、原文和许可。打开原文或在线阅读时，原网站会收到访问请求。')
            Divider().color($r('app.color.rule'))
            this.section($r('sys.symbol.character_book'), '词典与在线释义',
              '离线释义和输入建议来自 WikDict 和维基词典。输入时不联网。本机保留最近 20 条词典搜索记录，可在词典中清空。点选历史记录或建议、提交搜索或点「在线释义」后，应用向 FreeDictionaryAPI.com 查询单词、收录的短语或原形，不发送文章。',
              '开启「设置 → 在线查词」后，阅读时遇到离线未收录的词会自动补查。只有在开关开启且在线词典缺少中文释义时，才会向 MyMemory 请求参考翻译。MyMemory 会长期保存收到的词。')
            Divider().color($r('app.color.rule'))
            this.section($r('sys.symbol.speaker_wave_2_fill'), '收听与发音',
              'VOA 优先播放配套原声，点击收听时按需下载。已收藏文章的原声会缓存在本机，系统可能清理缓存。',
              '单词发音和没有原声的文章朗读都在本机完成，音色可在设置中选择。英式音色 Cori 随应用提供，系统音色可能需要另行下载。')
          }.width('100%').padding({ left: 21, right: 21, bottom: 12 })
        }.layoutWeight(1).align(Alignment.Top)
      }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }.hideTitleBar(true)
  }
}
