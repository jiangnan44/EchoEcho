# 10 · 在线释义与自动补查

[返回总计划](./README.md) · [现有离线词库](./09-offline-dictionaries.md) · 2026-12-17 · 在线释义实现与验证

## 当前实现

- **词典搜索**。在首页抽屉打开[词典](../entry/src/main/ets/pages/DictionaryPage.ets)，显示和清空最近搜索、输入时匹配建议均在本机完成。点选历史记录、建议或提交搜索时，应用向 FreeDictionaryAPI.com 查询所选词条，详情页先显示在线释义。多词查询只发送本机词典收录的短语或其明确关联的原形，不向 MyMemory 发送短语。联网失败时仍可读本机释义，返回会取消未完成的请求。
- **阅读器选择开启**。默认点词只查本机词库。在「设置 → 在线查词」打开开关，或在首次未命中时点浮窗，再选「开启并查询」。选择保存在本机。拒绝或关闭后，点词不会自动联网。
- **手动查询**。在[本地词典页](../entry/src/main/ets/pages/WordPage.ets)滑到离线词条与署名之后，点「在线释义」，按选中的原词查询 FreeDictionaryAPI.com。即使离线词库已有原形，仍可沿明确的词形关系继续查询在线释义。自动补查关闭时不请求 MyMemory，也不改变开关。按钮随正文滚动。查询成功后，原位显示「在线释义」区，按钮消失。若用户已滚回上方，保持当前阅读位置。失败时可原地重试。按一次返回即可回到文章，并取消未完成的查询。自动补查已经得到的在线词条不再显示查询入口。
- **自动补查**。离线有结果就直接展示。未收录且开关开启时，[OnlineLookup](../entry/src/main/ets/data/OnlineLookup.ets) 查询 [FreeDictionaryAPI.com](https://freedictionaryapi.com/)，按词义显示普通话译词、英文解释、可用音标和例句。仅当词典明确标记同一原形或拼写变体时才继续查，先回查本机，再查线上。单次最多请求三个不同的词典词条，遇到循环停止。
- **参考翻译**。仅在开关开启且仍缺中文时单独请求 [MyMemory](https://mymemory.translated.net/doc/spec.php)，在浮窗与详情中标「参考翻译」，与词典释义分开。仅发送单词或词形，不附带原句、整篇文章和收藏信息。其[服务条款](https://mymemory.translated.net/terms-and-conditions)声明会长期保留提交的片段。
- **切词与异常**。换词、收起浮窗或离开阅读器时取消网络请求，并检查请求序号。单一服务不可用时保留另一家的有效结果。失败和未收录分别提示，失败可以轻点重试。每次进入阅读器最多在内存复用 48 个完整结果。只有主动收藏的词语及其释义会写入本机词语本。打开词语本中的详情直接读取已保存的内容。
- **署名**。线上内容在浮窗标注提供方，详情保留原始词条与许可链接。公开发布时，将[项目说明](./README.md)里的 FreeDictionaryAPI.com 和维基词典署名同步到分发页。线上词典和翻译的首义仍可能偏离文章语境。

## 前期 Mac 样本

以下为接入前的接口测试，未计入模拟器回归。30 个离线漏词中直接查询有 7 个带普通话译词。人工沿词形和拼写关系继续查，增加到 14 个。MyMemory 首选翻译有明显错误，因此保留英文释义供读者对照。

## 离线缺口在哪里

在 Mac 上用项目依赖转译并执行现有的 [News](../entry/src/main/ets/data/News.ets)、[MediaWiki](../entry/src/main/ets/data/MediaWiki.ets) 文章解析和 [wordAt / lookup](../entry/src/main/ets/article/Lookup.ets)，直接读当前包内索引。略过标题，只统计由小写英文字母组成的词。按篇内拼写去重，同一词在不同文章分别统计。至少一次没有任何词条、原形或短语结果即记为漏词。长度用作便于复测的分组，不能代替学习难度。

| 公开文章 | 1–7 个字母，漏词 / 总数 | 8 个及以上，漏词 / 总数 |
| --- | ---: | ---: |
| [GOV.UK 海岸步道](https://www.gov.uk/government/news/norfolk-path-completed-as-final-37-mile-stretch-opens-for-walkers) | 7 / 162 | 9 / 60 |
| [NIST 风险管理](https://www.nist.gov/news-events/news/2026/12/nist-drafts-updated-super-intelligence-risk-management-framework-seeks) | 4 / 119 | 8 / 72 |
| [美联储公告](https://www.federalreserve.gov/newsevents/pressreleases/enforcement20261211a.htm) | 0 / 15 | 0 / 8 |
| [Ocean](https://simple.wikipedia.org/w/index.php?oldid=10713824) | 3 / 232 | 4 / 55 |
| [Machine learning](https://en.wikipedia.org/w/index.php?oldid=1391271016) | 50 / 916 | 163 / 927 |
| [Inflation](https://en.wikipedia.org/w/index.php?oldid=1390925662) | 51 / 1,005 | 121 / 830 |
| [Photosynthesis](https://en.wikipedia.org/w/index.php?oldid=1390736525) | 65 / 804 | 161 / 674 |
| **汇总** | **180 / 3,253（5.5%）** | **466 / 2,626（17.7%）** |

### 在线样本

从每篇有长词缺口的文章按出现顺序取前四个，加六个技术、财经和生物学用词，共 30 个不同拼写。下表保留原词，便于后续复测。没有读取用户收藏或查词记录。

| 组别 | 原词 |
| --- | --- |
| GOV.UK | officially, saltmarshes, distinctive, saltmarsh |
| NIST | extensive, incorporates, organizational, subcategories |
| Ocean | smallest, characterized, directly, indirectly |
| Machine learning | statistical, theoretical, minimisation, earliest |
| Inflation | originally, referred, annualized, fluctuations |
| Photosynthesis | photopigment, autotrophic, oxygenic, byproduct |
| 补充术语 | generative, adversarial, backpropagation, hyperinflation, stagflation, intracellular |

## 免密钥接口实测

| 服务 | 直接查 30 个原词 | 用于 EchoEcho 的取舍 |
| --- | --- | --- |
| [FreeDictionaryAPI.com](https://freedictionaryapi.com/) | 30 个有英文返回，其中 19 个至少有一条非转引义项，11 个只有变形或其他拼写提示。7 个有普通话译词，17 个有 IPA，11 个有例句。 | 首选英文释义。每 IP 每小时 1,000 次，UTC 整点重置。按服务要求，展示提供方、原始维基词条、CC BY-SA 4.0 链接，并在应用分发页署名。 |
| [MyMemory](https://mymemory.translated.net/doc/spec.php) | 首次有 29 个返回中文。backpropagation 一次 TLS 连接失败，重试得到「反向传播」。30 个有中文不等于 30 个正确。 | [匿名额度](https://mymemory.translated.net/doc/usagelimits.php)为每天 5,000 字符。混合翻译记忆与机器翻译，单列为参考。其[条款](https://mymemory.translated.net/terms-and-conditions)声明长期保存提交的片段，禁止抓取翻译库。建议按需触发，仅发送选中词。 |
| [DictionaryAPI.dev](https://dictionaryapi.dev/) | 英文释义 27 个，autotrophic、oxygenic、backpropagation 均返回 404。 | 与第一家属不同服务。此次英文接口没有直接补充中文的能力。 |

- [查询 backpropagation](https://freedictionaryapi.com/api/v1/entries/en/backpropagation?translations=true) 能区分神经网络和神经生理学两种意义，没有提供中文。对学习者来说，保留英文释义很重要。
- FreeDictionaryAPI 需传 `translations=true`。按义项检查 `translations` 及嵌套 `subsenses`，这次命中的普通话语言码均为 `cmn`，仅筛 `zh` 会漏掉全部。区分普通话与粤语。保留词性和义项对应关系，不合并所有译词。
- 对 11 个只有转引的结果，人工核对目标拼写再实际查询。可新增中文候选的 7 个词为 saltmarshes、saltmarsh、smallest、characterized、minimisation、earliest、fluctuations。**这次共找到 14 / 30 个词的中文候选**，包含转引和原词，当时采用人工核对，未逐词确认语境。比如 characterize 的「塑造」未必适合海洋文章。saltmarshes 要经过 saltmarsh 才到 salt marsh。已验证 small、early、salt marsh、by-product 在本机词库中可查。
- MyMemory 返回的 extensive 首选是「细节」，匹配分数为 1。fluctuations 首选是「影响。」，分数为 0.99。其他候选里反而有恰当的译法。不能把字符串匹配分数直接当作释义可信度。
- 另测 [MediaWiki 跨语言链接](https://www.mediawiki.org/wiki/API:Langlinks)。backpropagation 能找到对应的中文百科标题，但 officially 重定向到 Official，给出「官員」。只适合作为百科扩展阅读。

## 需要开发者账号的选择

[Azure Translator Dictionary Lookup](https://learn.microsoft.com/en-us/azure/ai-services/translator/text-translation/reference/v3/dictionary-lookup) [支持简体中文](https://learn.microsoft.com/en-us/azure/ai-services/translator/language-support)，提供多个译词、词性、回译和配套例句接口。[F0 免费层](https://azure.microsoft.com/en-us/pricing/details/translator/)含双语词典，每月共享 200 万字符额度。查无词条也可能返回 HTTP 200 和空数组。需要开发者凭据，建议由服务端保管，避免放入开源代码或安装包。此轮未调用，需用上表同一组词验证覆盖率和语义。另查[有道词典官方接口](https://ai.youdao.com/DOCSIRMA/html/dictionary/api/ydcd/index.html)，文档标明需要联系开通，暂不列入可直接使用的免费接口。

## 接入后复测

在 Mac 上使用项目的 Lookup 和 OnlineLookup 逻辑，读取安装包同版离线索引，通过 curl 请求实际接口。上表 30 个原词均未被原离线逻辑命中。开启补查后，10 个返回在线词典中文释义，4 个按词形或拼写关系回查本机词库成功（saltmarshes、saltmarsh、smallest、earliest），其余 16 个显示单独标注的参考翻译。该样本仅统计是否出现中文，没有逐词评估准确率，也不能据此推断其他文章的覆盖率。

HarmonyOS 上的实际网络、交互、朗读与偏好测试见[模拟器回归](./05-device-check.md)。

## 后续验证

用相同样本比较首义与原文是否相符，重点关注专业词、词形、返回慢时切词及弱网下阅读和播放。真机网络与各运营商可用性仍需验证。
