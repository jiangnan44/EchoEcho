# 03 · 收藏与本地阅读器

[返回总计划](./README.md) · [开发版实测及差异](./05-device-check.md) · [来源约定](./02-sources.md) · [播放器](./04-playback.md)

**一篇文章只生成一份可读正文。** 收藏时固定内容和来源版本。首页取摘要，阅读器读段落，播放器和点击查词都引用段落内的位置。断网打开收藏时不发网络请求。

## 工程落点

保留现有 `entry` 模块、`EntryAbility` 和 `pages/Index` 入口。实施时让 Index 承载 [Navigation 与 NavPathStack](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/arkts-navigation-jump/)，根视图为收藏列表，搜索、阅读、设置使用 NavDestination。先接通等价返回路径，再移除 Second 的示例跳转、页面及注册，避免两套路由同时管理同一页面。

以下为拟建的 `entry/src/main/ets/` 内部组织，按迭代逐步增加。

```text
pages/Index.ets                  根导航、依赖装配
features/library/               收藏列表、空态与直接移除
features/search/                关键词、来源、游标和请求状态
features/reader/                阅读页、ParagraphView、底部 PlayerBar
features/settings/              阅读偏好、音色状态、内容来源
article/                        文章模型、正文标准化、分句与定位
data/sources/                   ArticleSource、MediaWikiSource
data/local/                     建表与迁移、收藏、进度、首选项
data/ArticleRepository.ets      预览、入库、去重、读写与删除
playback/                       播放控制器、语音引擎适配器
```

页面只调用当前业务方法、订阅状态。由入口创建共享的仓库，阅读页面持有本次阅读会话。来源适配器处理外部响应，仓库统一管理缓存和事务。页面不直接解析 JSON、拼 SQL 或调用语音引擎。只有一个实现时无须拆分 HAR 或引入依赖注入框架。

## 数据怎么走

```mermaid
flowchart LR
  S[在线搜索] --> P[来源适配器]
  P --> N[校验来源与正文分段]
  N --> V[内存预览]
  V -->|确认收藏| R[(本地收藏库)]
  R --> H[首页列表]
  H -->|按文章 ID 打开| D[阅读器]
  R -->|本地段落和进度| D
  V -->|允许预览| D
  D -->|段落和句子范围| T[朗读控制器]
  T -->|当前句位置| D
  D -->|已收藏才写入进度| R
```

| 接口草案 | 输入与输出 | 约束 |
| --- | --- | --- |
| `ArticleSource.search` | 关键词、可空游标 → `SearchHit[]`、下一页游标 | 命中带来源、远端 ID、标题、可选摘要与词数。游标由对应适配器解释 |
| `ArticleSource.fetch` | 命中 → 规范 ID、修订号、正文块、来源及许可 | 区分可阅读、可持久保存、可本机朗读、可用原声。未知权限默认关闭对应功能 |
| `ArticleRepository.open` | 本地 ID 或命中 → 阅读会话 | 已收藏一律先查本地。未收藏才按需取文，重定向后再次按规范 ID 去重 |
| `save` / `remove` | 已校验的预览快照或本地 ID → 保存结果 | 成功提交后通知首页和搜索结果。重复保存已收藏文章保留原进度 |
| `loadProgress` / `saveProgress` | 本地 ID、内容版本、读或听位置 | 仅更新对应字段。版本不一致、会话过期或已删除时丢弃写入 |

路由只传轻量 ID 和预览会话键，避免把长文序列化进页面栈。预览在返回搜索后释放。预览内收藏成功时沿用当前段落与播放位置，切换为本地 ID，避免突然跳顶或重播。直接点搜索结果的收藏图标也复用同一取文和校验流程。

## 一份正文怎样兼顾阅读、听读和查词

1. **归一化**。来源层提取标题、章节标题、段落和有意义的列表项，统一换行、清理控制字符和导航噪声。保留大小写、弯引号、重音、所有格、段落顺序和标点。保留可见的删改说明。HTML 路径只取允许的文本节点，禁用脚本、嵌入、外部资源和任意跳转。
2. **固定版本**。`articleKey = sourceId + remoteId` 在库内用两个字段的联合唯一约束。规范化正文计算内容哈希，另存源修订号与解析版本。同一收藏不静默刷新。来源版本变化不影响已保存文章。
3. **分块渲染**。建立有序 `Block(id, ordinal, kind, text)`，ID 在本次快照内稳定。极长段在句界拆成多个显示块，记录原段编号。用 ArkUI [List 与 LazyForEach](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-guides/arkts-layout-development-create-list/) 按块渲染，列表以块 ID 为键。静态段用 Text，朗读所在段再拆成前文、当前句、后文三个 Span。标题、来源和许可各有独立样式。
4. **生成句位**。每个可朗读块生成 `Sentence(blockId, start, end)`，位置按存储文本的 UTF-16 码元、左闭右开计数。渲染高亮和语音都取同一段切片。缩写、引号与超长句处理见[播放方案](./04-playback.md)。语音专用替换不回写正文。
5. **点击查词**。[LookupText](../entry/src/main/ets/ui/LookupText.ets) 用每段的 TextController 将点击坐标转为 UTF-16 位置，再用文字矩形排除空白。只在朗读句和选中词的边界切分 Span，保留原文、复制和朗读位置。浮窗与[词条页](../entry/src/main/ets/pages/WordPage.ets)共用一次查询结果。[词库](./09-offline-dictionaries.md)独立于收藏库。可另行开启[在线补查](./10-online-lookup.md)。自动补查只在本地没有结果时发生，词条页也能手动查在线释义。浮窗和词条页的[星标](../entry/src/main/ets/ui/WordStar.ets)都可将原词加入[词语本](../entry/src/main/ets/pages/WordBookPage.ets)。

举例，块 `p7` 的原文为 `I can't swim. I can float.`。第一句范围为 `[0,13)`，第二句为 `[14,26)`，其中 `can't` 为 `[2,7)`。切换字号只改变折行。若解析器以后重新分句，仍可用字符位置找回原词和原句。

## 本地存储与恢复

使用 [ArkData 关系型数据库](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/data-persistence-by-rdb-store/) 存结构化内容。数据库存正文、来源、进度和收藏的词语。已收藏的 VOA 原声首次播放时写入应用缓存目录，系统清理缓存不影响正文。[Preferences](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/data-persistence-by-preferences/) 在本机存储字号、行距、英文音色和[播放偏好](./04-playback.md#重复播放与睡眠定时)。实际安装状态每次向系统查询。

词典搜索历史单独存放在本机 Preferences 的 `dictionaryHistory` 键，按最近查询顺序保存最多 20 个拼写，不保存释义。清空时只删除这个键。阅读器点词和打开词语本不写入搜索历史。

| 拟建表 | 必需字段 | 访问方式 |
| --- | --- | --- |
| `articles` | 本地 ID、sourceId、remoteId、标题、作者或贡献者、原文 URL、修订 URL/号、许可名与 URL、附加声明、修改说明、允许朗读标记、哈希、解析版本、词数、发布日期、收藏时间 | 唯一键 `(sourceId, remoteId)`，按收藏时间与 ID 倒序分页。首页只取摘要字段 |
| `blocks` | articleId、blockId、ordinal、kind、text、原段编号 | 主键 `(articleId, blockId)`，排序索引 `(articleId, ordinal)`。按文章批量加载，避免逐段查询 |
| `progress` | articleId、内容哈希、readBlockId、readOffset、listenBlockId、listenOffset、听完标记、各自更新时间 | 每篇一行，读听分别写。没有记录从头开始 |
| `recordings` | articleId、url、positionMs | 数据库版本 2 新增。原声 URL 为空表示该文没有匹配音轨。旧 VOA 收藏没有此行，首次收听时补查。移除收藏同时删除记录和缓存 |
| `vocabulary` | id、word、gloss、savedAt、details | 数据库版本 5 新增。用规范化拼写作为唯一键，列表仅加载词语和简释等摘要。点词后再按键读取完整释义。与文章没有级联删除关系。 |

- **[词语本](../entry/src/main/ets/article/WordBook.ets)**。保留选中词的拼写，去重时忽略大小写并统一弯直撇号。词形与原形可以分别收藏。详情保存当时匹配的词条、短语和在线释义，包括例句与出处。尚无释义也可先收藏。后续手动查询成功会给已收藏的词补上在线释义，不改变排序。收藏或移除本身不会发起在线请求。
- **发布日期**。数据库版本 3 在 `articles` 增加 `published`，按 `YYYY-MM-DD` 保存来源日期。旧数据默认为空，保留正文与进度。
- **难度**。数据库版本 4 增加可空的 `articles.ari`。新收藏保存未舍入的 ARI，旧收藏按本地正文补算，不重新下载。缺失或过短的正文不显示分数。
- **收藏**。先在事务外完成网络、校验、分段和计算。一个事务插入文章、段落和初始进度。异常整笔回滚，提交成功后才显示「已收藏」。重复点击合并请求，唯一键兜底。保存时检查空间错误，不用自动删旧文来腾空间。
- **阅读定位**。滚动停稳后记录首个可见正文块及可取得的字符位置，拿不到位置就回到该块开头。布局完成后按块 ID 找下标，再定位。字号、屏宽变化时重新排版。播放跟随引起的自动滚动不覆盖用户手动阅读记录。
- **听读定位**。原声单独记录毫秒数。系统朗读保存当前未播完句子的起点，播完才推进。暂停、退出、退后台立即写入，普通连播节流。恢复时从该字符所在句开始。快照不匹配则尝试有效段首，再退到文首。已听完再次收听从头开始。
- **删除**。列表直接移除，阅读器确认后停止播放。数据库在同一事务中删除进度、段落、原声记录和文章。删除失败保留列表并提示。重装或系统备份恢复的行为另测，不能把本地删除描述成删除所有历史备份。
- **容量与隐私**。优先用应用私有目录。首轮建议以解压后 2 MiB 响应、20 万字符正文为可调保护值，先用长文实测。超限给原文入口，不偷偷截断。解析重活在主线程外进行，记录耗时和错误类型，不写用户关键词、正文或本机签名信息到日志。

## 定向验证

- 用现有 Hypium 验证转义字符、连续空行、带尾点的参考章节、相邻正文节保留、取消请求、重定向去重、缩写和代理对。使用自写样文构造响应，不把线上文章作为仓库测试数据。
- 集成测试在写入第 N 段时注入失败，检查首页与数据库均无残留。再测重复保存、离线重启、删除与进度回写竞争、数据库升级后旧文可读。
- 真机以短文、1 万词长文、极长单段分别测打开耗时、滚动、字级变化、末段可见性和听读高亮。与同一设备基线比较，出现明显卡顿再按段分页或调整预加载。
