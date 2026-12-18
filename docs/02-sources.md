# 02 · 去哪里搜英文文章

[返回总计划](./README.md) · [阅读器入库约定](./03-reader.md) · 2026-12-16

**先试 Simple English Wikipedia，再用 English Wikipedia 补覆盖面。** 两站共用一个 MediaWiki 适配器，开发量低。两站网络和题材也相近，不能互相承担网络故障时的备用源。VOA Learning English 已作为独立来源接入，支持六个栏目的近期文章与按关键词搜索站内文字报道。新闻可在 GOV.UK、NIST 和美联储中选择。见[手机与模拟器实测](./05-device-check.md)。若重视可理解的科普，可先试 eLife Digest。

## 新闻来源与搜索范围

[新闻适配器](../entry/src/main/ets/data/News.ets) 只查询用户选中的站点。三家均有公开接口或订阅，测试时未使用密钥。英国政府发布公共政策等新闻，另两家提供科技和财经机构的一手消息。它们不覆盖全部时事报道。

| 来源 | 可搜内容 | 收藏与朗读 |
| --- | --- | --- |
| [GOV.UK 搜索](https://docs.publishing.service.gov.uk/repos/search-api/using-the-search-api.html) | 只搜英国政府网站的新闻稿类型 `news_story`。留空按时间排序，有关键词时按相关性分页，每次 10 条。检查[内容接口](https://docs.publishing.service.gov.uk/repos/content-store/content-store-api.html)的原文路径、英文、类型和撤回标记。 | 按[站点条款](https://www.gov.uk/help/terms-conditions)及 [OGL v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/)保留机构、链接和许可声明。另行注明的第三方内容需排除。 |
| [NIST 科技新闻](https://www.nist.gov/coo/nist-rss-feeds) | 读取[近期科技新闻](https://www.nist.gov/news-events/news/rss.xml)，在本机搜标题和摘要。涉及 AI、隐私、材料和测量等领域。 | [使用说明](https://www.nist.gov/copyrights-disclaimers)允许复制未另标版权的内容，注明 NIST。只取文字，过滤图片和图注。 |
| [美联储理事会](https://www.federalreserve.gov/feeds/feeds.htm) | 读取[近期公告](https://www.federalreserve.gov/feeds/press_all.xml)，在本机搜标题和摘要。新闻稿包括货币政策、监管和银行业务。 | 按[使用说明](https://www.federalreserve.gov/disclaimer.htm)注明理事会来源，排除有其他权利标识的内容和第三方素材。跳过附件与媒体联络段落。 |

两路 RSS 在搜索页内缓存 15 分钟。输入多个词时，每个词都要匹配，`AI` 也匹配 `artificial intelligence`。近期列表没有命中时不代表历史库没有报道。文章详情按需读取，校验站点、路径和 ID。无法提取完整正文或检测到版权声明时，提供原站在线阅读。支持导入的新闻沿用收藏、本机朗读和进度记录，不抓取配图、视频或音轨。文字规则不能判定单篇稿件的全部权利，发布前需抽查来源变动和第三方署名。

**另外两个候选**。[SciDev.Net](https://www.scidev.net/content/media.html) 的科普报道有署名许可与例外，本次请求订阅地址获得 HTML，需先确认稳定的订阅入口。[NASA 订阅目录](https://www.nasa.gov/rss-feeds/) 有航天新闻，但订阅样本包含图像类条目，接入前需按[使用指南](https://www.nasa.gov/nasa-brand-center/images-and-media/)核对来源并区分正文和媒体。

## VOA 只展示可收藏的文章

[VOA Learning English 使用说明](https://learningenglish.voanews.com/p/6861.html)允许注明来源后转载自制教材及 MP3。AP、Reuters、AFP 等第三方报道和素材不随之开放。[站点条款](https://learningenglish.voanews.com/p/5374.html)另列 AP 材料个人非商业存储的有限例外，不据此推定所有用户、所有媒体或公开再分发都有授权。正式发布前还需核对站点的链接请求说明和商标要求。

[应用筛选](../entry/src/main/ets/data/VoA.ets)属于保守的技术判断。系统识别写给 VOA 或 Learning English 的撰稿署名，也识别同一署名段内 VOA News 记者采写、Learning English 改编的组合。出现通讯社标记、缺少明确署名或正文不完整时，从搜索和推荐结果中过滤。提及通讯社不一定代表整篇受限，署名用语变化也可能误判。

- [Can Artificial Intelligence Make Doctors Better?](https://learningenglish.voanews.com/a/can-artificial-intelligence-make-doctors-better/4686385.html) 同时注明 VOA News 采写和 Learning English 改编。旧版只查找 `wrote`，新版可收藏。
- [Important Terms and Ideas for Describing Artificial Intelligence](https://learningenglish.voanews.com/a/important-terms-and-ideas-involved-in-describing-artificial-intelligence-/7965170.html) 正文提到 AFP，因此不进入列表。新闻来源原有的[在线阅读](../entry/src/main/ets/pages/OnlinePage.ets)仍保留。

## 跨来源标签

[展示规则](../entry/src/main/ets/article/ArticleTags.ets)保留文章末尾的完整署名。VOA 从署名句提取作者，有明确改编者时并列。GOV.UK 读取供稿机构，NIST 使用 RSS 的 `dc:creator`，美联储显示发布机构。百科统一显示维基百科贡献者，[搜索接口](https://www.mediawiki.org/wiki/API:Search)的最近编辑日期标为「更新」，加载正文后优先用[该修订的时间](https://www.mediawiki.org/wiki/API:Revisions)。取不到日期或作者时省略该项。

新闻和百科首先呈现来源提供的字段。可见范围稳定 250 毫秒后，按需取正文核算词数和难度。百科检索接口返回的词数标「约」，计算完成后展示与本机阅读器一致的词数。正文过短或暂时无法读取时不标难度。GOV.UK 详情有首次发布日期时优先采用该日期。

## 可选来源

| 来源与适合的读者 | 检索与正文 | 离线收藏与听读的条件 | 建议 |
| --- | --- | --- | --- |
| [Simple English Wikipedia](https://simple.wikipedia.org/wiki/Main_Page) · 通用话题、相对简单的句子 | 公开关键词检索，按页面 ID 取正文，无需在 App 内放密钥 | 文本按下方 Wikimedia 规则处理。保留贡献者、链接、版本、许可与改动说明，排除例外内容 | 第一候选。条目难度和长度不均，避免承诺 CEFR 等级 |
| [English Wikipedia](https://en.wikipedia.org/wiki/Main_Page) · 话题广、长文多 | 与上同，换域名。页 ID 空间独立 | 同上，重点检查公式、表格、引文和超长正文 | 第二候选。用户主动切源，避免把相同查询同时发往多个站点 |
| [eLife Digest](https://elifesciences.org/articles/25410) · 面向非专业读者的科研解读 | [公开 API](https://elifesciences.github.io/developer-resources/) 搜索后读取 `digest.content`。文章不一定有 Digest | 按各文 `copyright`、署名与实际版本检查，区分 [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) 和 [4.0](https://creativecommons.org/licenses/by/4.0/)。只收合规解读正文，标明「科普解读」 | 适合第二类题材。有论文无解读时不冒充短文 |
| [Creative Commons 博客](https://creativecommons.org/blog/) · 教育、创意与数字文化 | [WordPress Posts](https://developer.wordpress.org/rest-api/reference/posts/) 可搜标题和内容，详情含 HTML | [站点条款](https://creativecommons.org/terms/) 对自有内容默认 CC BY 4.0，另标和第三方内容除外。补齐作者、来源、许可后再保存 | 可做独立站点备选。署名接口有缺口，题材偏窄 |
| [VOA Learning English](https://learningenglish.voanews.com/rssfeeds) · 学习英语、慢速听力 | RSS 和 [播客](https://learningenglish.voanews.com/podcasts) 用于发现文章和音频。没有据此确认可全文搜索的公开 API | [内容使用说明](https://learningenglish.voanews.com/p/6861.html) 和 [使用条款](https://learningenglish.voanews.com/p/5374.html) 要求区分独立制作与第三方素材。保留署名，剔除 AP、Reuters、AFP 等，分别确认文本和音轨 | 教学价值高。使用网站搜索页获取文章链接，读取正文时检查署名，再决定是否导入 |
| [Europe PMC](https://dev.europepmc.org/RestfulWebService) · 高阶学术英语 | 关键词加语言、开放获取、许可过滤，凭 PMCID 取 JATS XML | [开放获取子集](https://dev.europepmc.org/downloads/openaccess) 仍有不同许可。逐文核对正文许可，排除图片、第三方材料和授权不清的段落 | 技术可行，长论文与结构化解析成本高，留作专题 |
| [The Guardian Open Platform](https://open-platform.theguardian.com/documentation/) · 新闻时事 | [需申请密钥](https://open-platform.theguardian.com/access/)，可按关键词搜新闻 | [标准条款第 5 节的保留要求](https://www.theguardian.com/open-platform/terms-and-conditions) 要求至少每 24 小时重新获取或删除内容，另有限定展示方式 | 当前条款与长期断网收藏冲突，首版排除，除非另获授权 |

表内判断用于技术选型。公开可访问、允许保存文字、允许生成或传播音频、允许使用原声，四项分别核验。首版按需加载 VOA 教材原声，系统朗读在本机合成。不分享音频文件，不把第三方内容按项目代码许可证打包发布。

**VOA 浏览和搜索。** [搜索适配器](../entry/src/main/ets/data/VoA.ets) 和 [HTML 解析](../entry/src/main/ets/data/Markup.ets) 分开处理两条路径。

- 留空或点「推荐」，读取[官方订阅目录](https://learningenglish.voanews.com/rssfeeds)中的科学与技术、Ask a Teacher、教育、Everyday Grammar、健康和 Words and Their Stories。按栏目交错显示，按文章 ID 去重。全部成功时在内存缓存 15 分钟，部分失败提示并显示其余栏目。
- 提交关键词或点主题时，使用 [VOA 站内搜索页](https://learningenglish.voanews.com/s?k=business&tab=news&pi=1&r=any&pp=10&ordering=mostrelevant) 检索文字报道，按相关性排序。科学、AI 和商业分别对应 `science`、`artificial intelligence` 和 `business`。每个主题附一条标为「主题选读」的原文链接，读取时照常核对正文和署名。结果里的「站内搜索」均来自网页。
- 搜索页只读取 `#search-results` 内的文章，排除音视频卡片和站外链接。真机实测 `pi=0` 和 `pi=1` 返回同一首页。页面上的链接按零起算，实际请求从 1 开始，下一页自行构造 URL。若后续整页都是旧 ID，停止翻页并提示。
- 首次搜索失败时，有匹配的缓存或选读则标明降级，没有时提示重试。翻页失败保留已有结果。此路径依赖网站 HTML，未发现有稳定性承诺的官方搜索 API。署名检查通过后才显示对应结果。网络错误可重新尝试，不据此判定版权。

**VOA 搜索标签。** 真机抽查搜索卡片和六个 RSS 订阅源，日期可直接读取，未见逐篇词数和难度字段。

- 日期取搜索卡片的英文日期或 RSS 的 `pubDate`（该站使用 UTC），主题选读等缺少日期的条目再取正文页的 `time[pubdate]`。保留来源日历日期，显示到日。取不到时留空，不使用更新或收藏时间。
- [候选列表](../entry/src/main/ets/data/SearchOptions.ets)每批检查六篇，按来源顺序显示审核通过的结果。未通过的文章不显示，网络失败可单独重试。加载更多优先检查尚未处理的候选，再请求下一页。用已检查过的所有 ID 去重，过滤掉整批内容时仍保留后续翻页入口。
- [预览队列](../entry/src/main/ets/data/LessonPreviews.ets)最多同时读取两篇，复用进行中的请求和最近六篇可读正文。切换查询时取消，离开列表时停止后台统计。
- 词数复用阅读器对正文段落的空白分词统计。排除标题、播放器、分享操作及相关推荐，保留教材的词汇讲解。旧收藏按本地版本显示。
- [难度估算](../entry/src/main/ets/article/Readability.ets) 参考 [Automated Readability Index](https://academic.oup.com/view-large/553094662)，按平均英文词长与句长计算。应用暂定分值低于 6 为较易、6 至不足 9 为适中、9 及以上为较难。少于 50 词或 3 句不分档。标签仅供选文参考，不能据此推断 VOA 官方等级或 CEFR。后续可加入词频、短语、句法和用户掌握的词汇。

**VOA 原声配对。** [Sew and Knit](https://learningenglish.voanews.com/a/sew-and-knit-/7995839.html) 和 [Grammar Games at Home: Jeopardy](https://learningenglish.voanews.com/a/grammar-games-at-home-part-1-jeopardy/5345471.html) 都提供 MP3。只读已通过正文署名筛选的文章内首个音频播放器，忽略正文外的播放器及 RSS 同名音频。链接和署名检查无法逐一核实所有音频片段的权属，发布前仍需复核。详见[播放方案](./04-playback.md)。

## 在当前 Mac 上实际拿到了什么

通过 HTTPS 发小量匿名请求，只检查字段和响应，未把文章或音频存入项目。一次抽样无法证明长期稳定性，也无法代表手机网络。链接指向实时接口，结果和修订号会变化。

| 请求 | 观察 | 设计影响 |
| --- | --- | --- |
| 简明英文 [搜 ocean](https://simple.wikipedia.org/w/api.php?action=query&list=search&srsearch=ocean&srnamespace=0&srlimit=3&format=json&formatversion=2) → [读 Ocean](https://simple.wikipedia.org/w/api.php?action=parse&pageid=103595&prop=text%7Crevid%7Cdisplaytitle&redirects=1&format=json&formatversion=2) | 首条 `pageid=103595`，正文 `revid=10713824`。另测 music、sleep、climate change 均返回首条及正文 HTML，对应页面 472、22224、66788 | 从结果到正文能走通。尚需逐篇检查提取质量 |
| 同页 [取纯文本](https://simple.wikipedia.org/w/api.php?action=query&prop=pageprops%7Cinfo%7Cextracts&ppprop=disambiguation&inprop=url&explaintext=1&exsectionformat=wiki&pageids=103595&format=json&formatversion=2) | 同修订的 `extract` 约 4,844 字符，含章节标记和末尾 References 标题。解析接口返回约 6.7 万字符 HTML | 纯文本便于起步，但有空章节、丢失非文本信息的风险。对照 HTML 验证 |
| 同一纯文本接口取 [Music](https://simple.wikipedia.org/w/api.php?action=query&prop=extracts&explaintext=1&exsectionformat=wiki&pageids=472&format=json&formatversion=2)、[Sleep](https://simple.wikipedia.org/w/api.php?action=query&prop=extracts&explaintext=1&exsectionformat=wiki&pageids=22224&format=json&formatversion=2)、[Climate change](https://simple.wikipedia.org/w/api.php?action=query&prop=extracts&explaintext=1&exsectionformat=wiki&pageids=66788&format=json&formatversion=2) | 分别取到 20,172、12,003、5,368 字符。前两篇结尾含外部站点说明，第三篇含带句点的 `References.` 标题 | 即使拿到纯文本也要按章节清理。前两篇已超过单次朗读长度上限 |
| [英文版搜 ocean](https://en.wikipedia.org/w/api.php?action=query&list=search&srsearch=ocean&srnamespace=0&srlimit=3&format=json&formatversion=2) → [读 Ocean](https://en.wikipedia.org/w/api.php?action=parse&pageid=18842359&prop=text%7Crevid%7Cdisplaytitle&redirects=1&format=json&formatversion=2) | 首条 `18842359`，返回正文 HTML 约 61.6 万字符 | 搜索页只拉元数据。正文按需请求，限制体积并分段展示 |
| [eLife 搜 coffee](https://api.elifesciences.org/search?for=coffee&per-page=2) 和 [文章 01071](https://api.elifesciences.org/articles/01071) | 返回正文对象，含 Digest 和 CC BY 3.0。[文章 78942](https://api.elifesciences.org/articles/78942) 标 CC BY 4.0，未取到解读段落 | 不统一写死许可版本。论文搜索的命中量不能当作可读解读数量 |
| [CC 搜 music](https://creativecommons.org/wp-json/wp/v2/posts?search=music&per_page=2&_fields=id,title,link,modified_gmt,content,author) 与 [详情含作者](https://creativecommons.org/wp-json/wp/v2/posts/78328?_embed=author) | 列表两篇均有 `content.rendered`，响应头有总页数。详情 78328 的作者嵌入返回 404 | 必须再核对文章页署名，拿不到则不入库 |
| [Europe PMC 过滤 coffee](https://www.ebi.ac.uk/europepmc/webservices/rest/search?query=TITLE%3Acoffee%20AND%20OPEN_ACCESS%3AY%20AND%20LICENSE%3A%22cc%20by%22%20AND%20LANG%3Aeng&format=json&pageSize=2) → [取 XML](https://www.ebi.ac.uk/europepmc/webservices/rest/PMC13695015/fullTextXML) | 首次取文 16 秒超时，后续取到 `article/body` 和 CC BY 4.0 链接 | 需重试入口，解析应区分正文、参考文献与许可范围 |
| VOA 的 RSS 入口及 Guardian | VOA 目录在本机两次 TLS 连接失败，网页资料能查到。Guardian 仅核对文档与条款，未申请密钥 | 此处是 Mac 的初测，后续手机已验证 VOA 搜索和取文。不得把「连接失败」显示成「没有文章」 |

## 首个适配器怎样写

### 1. 搜索和分页

- 采用 [MediaWiki Action API 搜索](https://www.mediawiki.org/wiki/API:Search)。固定 HTTPS 主机和 `/w/api.php`，限定主名字空间。参数 `action=query&list=search&srnamespace=0&srlimit=10&format=json&formatversion=2`，将去空白的用户输入作为 `srsearch` 编码一次。
- 读取 `query.search[]` 的 `pageid/title/snippet/wordcount`。摘要可能有搜索高亮标签，按纯文本展示，不执行标记。数量用「约 … 词」。不把摘要写作正文。
- 原样保留响应中的整个 `continue` 对象，下一页带回原参数。没有游标就结束。按来源和 ID 去重，切词、切源或清空输入时作废旧请求，翻页失败保留前页。先查本地已收藏 ID，避免重复下载。

### 2. 正文与来源

- **优先验证纯文本路径**。点击结果后请求上面的 `prop=pageprops|info|extracts`，另加 `redirects=1`，使用返回的规范页 ID、标题、URL 和 `lastrevid`。不设 `exintro`、`exchars` 或 `exsentences`，保留章节。遇缺页、消歧义、空正文或内容明显依赖图表，给出原文入口，拒绝伪装成完整可读稿。
- **清理规则**。先识别章节层级，再把标题去两端空白、折叠大小写、去末尾标点。仅匹配完整章节名，如 `References`、`Related pages`、`Other websites`、`External links`。移出该节及其子节，遇到下一个同级或上级正文时恢复。正文中提到 references、名为 Other information 的正文节都要保留。保留可追溯的原文入口，说明省略项目。若可能移除必要归属说明，改走人工核验或仅链接。
- **对照与备选路径**。[TextExtracts 的限制](https://www.mediawiki.org/wiki/Extension:TextExtracts) 包括空提取和公式遗漏。M0 抽样对照 [解析接口](https://www.mediawiki.org/wiki/API:Parsing_wikitext) 的 `action=parse&oldid=<修订号>&prop=text|revid&formatversion=2&format=json`，核对开头、中段和末段。若普遍丢段，改用解析接口和经 ArkTS 验证的 HTML 解析库，只保留标题和正文段落。库许可、体积与兼容性需在引入前核对。禁止用正则解析整页 HTML。
- **署名示例**。显示「Ocean · Simple English Wikipedia 贡献者」，保留[原页与历史入口](https://simple.wikipedia.org/wiki/Ocean)、[当次修订](https://simple.wikipedia.org/w/index.php?oldid=10713824)、[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) 和「已提取正文、移除图表与参考列表、重新排版」。遵守 [Wikimedia 使用条款第 7 节](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use/en) 的署名、改动与相同方式共享要求。保留附加声明。遇特殊授权、第三方引文无法区分或署名不全，先禁保存和朗读。
- **质量抽检**。短文、长文、消歧义页、列表型、数学页各取两例，记录标题、版本、首末段、实质漏段、杂项混入和可否保存。合格稿需保留所有可读正文段落，不能把导语截断当全文。发现主文依赖被删内容则判为不支持。不得仅凭 HTTP 200 放行。

### 3. 网络失败与来源扩展

按 [Network Kit HTTP](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/http-request/) 为每次请求分配对象，结束或取消释放。检查状态码、内容类型和响应内 `error`。遵守 [客户端标识规则](https://foundation.wikimedia.org/wiki/Policy:Wikimedia_Foundation_User-Agent_Policy/en) 和 [限流说明](https://www.mediawiki.org/wiki/Wikimedia_APIs/Rate_limits)，发布前填入可联系的项目页或邮箱。429、503 服从 `Retry-After`，无提示时至少等 5 秒再退避，避免自动循环重试。证书错误不绕过。

百科请求携带用户主动提交的关键词、分页和选中条目的标识。VOA 留空时读取六个订阅列表，搜索时向 VOA 发送英文关键词与页码，为筛选可收藏文章并计算标签，分批读取文章页面。已收藏的优先读取本机正文。只有主动收听才加载音频。后续需要密钥的来源先评估服务端成本，禁止把私钥放进开源客户端。

**若目标网络经常无法直连**，可以维护经核权的短文目录。线上发布带版本的标题、关键词、来源、许可和正文地址，客户端更新目录后本地匹配，点选再下载正文。此方案只能搜索入选内容，需另定托管、更新和下架方式。未决定实施或部署。
