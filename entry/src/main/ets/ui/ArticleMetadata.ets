import { isEncyclopedia } from '../article/ArticleTags';

@Component
export struct ArticleMetadata {
  @Prop source: string;
  @Prop author: string;
  @Prop published: string;
  @Prop words: number;
  @Prop difficulty: string;
  @Prop section: string = '';
  @Prop approximate: boolean = false;
  @Prop pending: boolean = false;
  @Prop progress: string = '';

  build() {
    Column({ space: 5 }) {
      Row({ space: 8 }) {
        Text(this.source + (this.section ? ' · ' + this.section : ''))
          .fontSize(12).fontColor($r('app.color.pine')).fontWeight(FontWeight.Medium)
        if (this.author) {
          Text(this.author).fontSize(12).fontColor($r('app.color.secondary')).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        }
      }.width('100%')
      Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
        if (this.published) {
          Text((isEncyclopedia(this.source) ? '更新 ' : '') + this.published)
            .fontSize(12).fontColor($r('app.color.secondary')).margin({ right: 10 })
        }
        if (this.words) {
          Text((this.approximate ? '约 ' : '') + this.words + ' 词')
            .fontSize(12).fontColor($r('app.color.secondary')).margin({ right: 10 })
        }
        if (this.difficulty) {
          Text(this.difficulty).fontSize(12).fontColor($r('app.color.pine'))
            .backgroundColor($r('app.color.tint')).borderRadius(6)
            .padding({ left: 6, right: 6, top: 3, bottom: 3 })
            .accessibilityText('预估难度 ' + this.difficulty)
        } else if (this.pending) {
          Text('统计中…').fontSize(12).fontColor($r('app.color.secondary'))
        }
        if (this.progress) {
          Text(this.progress).fontSize(12).fontColor($r('app.color.pine')).margin({ left: 8 })
        }
      }.width('100%').constraintSize({ minHeight: 22 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
