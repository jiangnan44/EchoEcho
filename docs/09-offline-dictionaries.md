# 09 · 阅读器点击查词与离线英汉词库

[返回总计划](./README.md) · [正文与词位](./03-reader.md) · [在线补查实测](./10-online-lookup.md) · 2026-12-16 · 实现与前期样本测试

## 已接入的方案

轻点阅读器的英文词，先在词旁显示简释。点浮窗进入独立的[英汉词典页](../entry/src/main/ets/pages/WordPage.ets)，查看不同词义、词形、词组和原始词条。点空白、滑动或按返回收起浮窗。词典无结果时会明确提示。查词时文章继续播放，点[扬声器](../entry/src/main/ets/ui/PronounceButton.ets)听单词时暂时让出声音。离线查不到的单词也可直接发音。若朗读已切换段落，返回时保留原阅读位置，可点「回到朗读处」。

- [命中位置](../entry/src/main/ets/ui/LookupText.ets)取自段落实际布局。坐标转为像素后，使用 getGlyphPositionAtCoordinate 返回的 UTF-16 位置和 getRectsForRange 的实际边界。选中词加下划线，朗读句保留原底色。
- [查询](../entry/src/main/ets/article/Lookup.ets)保留大小写和词中撇号，优先匹配常用不规则动词。分别展示词典原词、收录或补充的原形、规则推导的「可能的原形」及原文相邻的两到三词短语。短语匹配支持连字符，不跨句。中文释义保留来源的简繁用字。短释只做排序，不判断上下文中的唯一词义。
- [离线索引](../entry/src/main/ets/data/Dictionary.ets)直接从签名包的 rawfile/english-zh.bin 按范围异步读取，不导入 ArkData，不访问网络。开头是 1,025 个小端无符号 32 位字节偏移，界定 1,024 个独立 UTF-8 JSON 数组。按小写拼写计算散列，桶内再比对原拼写。每次查询结束关闭描述符，较早的结果不能覆盖新选择。
- 当前成品 9,282,879 字节，包含 91,818 个有中文释义的拼写与 32,999 条非自身词形关联。成品仅保留可由当前分词规则查询的词头。未采用 ECDICT，也未包含词典发音音频。
- 数据由 [WikDict](https://www.wikdict.com/page/download)（Karl Bartel，来自 Wiktionary / DBnary）与中文维基词典贡献者（经 [Kaikki / Wiktextract](https://kaikki.org/zhwiktionary/) 提取）提供。EchoEcho 对文本做筛选、归并、排序和索引并补充常见词形。改编词库按 [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) 提供，详见[包内声明](../entry/src/main/resources/rawfile/THIRD_PARTY_NOTICES.txt)。详情页提供词条与许可链接。

### 词典联想

首页抽屉第二项「词典」使用同一词库生成的 [english-prefix.txt](../entry/src/main/resources/rawfile/english-prefix.txt)。当前索引含 122,756 个不超过 64 个字符的拼写，包括词形和短语，共 1,356,619 字节。运行 `python3 tools/prepare_dictionary.py --suggestions-only` 可直接从工程内的 `english-zh.bin` 重建，无需联网。完整更新词库时也会同步生成。

[前缀匹配](../entry/src/main/ets/article/DictionarySearch.ets)忽略大小写，优先显示精确匹配，去重后最多显示 20 条。其余结果先列单词再列短语，同组优先列出多源收录的词头。输入时只匹配拼写，提交后再读释义。没有建议的英文单词也可以[直接查询](./10-online-lookup.md)。

### 复现词库

普通构建直接打包索引。需要更新时，从工程根目录运行 `python3 tools/prepare_dictionary.py`。仅依赖 Python 3 标准库和 curl。[脚本](../tools/prepare_dictionary.py)记录输入地址和完整 SHA-256，也支持通过 `--input-dir 目录` 指定存有三份快照的目录，文件名沿用脚本的 SOURCES 键。Kaikki 地址会滚动更新，校验失败时保留现有索引。更新快照需核对许可、版本、输入校验值和词形回归，再同步包内声明及详情页日期。

## 前期选型与 Mac 样本

以下测量使用调研时的临时 SQLite 原型，仅用于比较数据源。12.33 MiB 的组合样本与文中覆盖率不代表实际随包索引。ECDICT 在这组文章上覆盖最好。重新评估前需要先明确相关字段的上游再分发条件。

## 数据来源

| 候选 | 实际检查 | 主要取舍 |
| --- | --- | --- |
| [WikDict 英汉](https://www.wikdict.com/en-zh/) · [SQLite 下载](https://download.wikdict.com/dictionaries/sqlite/2_2026-11/) | 2026-11 版 en-zh.sqlite3 为 5.14 MiB。translation 表有 45,304 行、31,453 个不同拼写，带英文义项提示。 | [WikDict 下载与授权](https://www.wikdict.com/page/download)注明数据来自 Wiktionary 和 DBnary，采用 CC BY-SA 4.0。原表直接按 written_rep 等值查询时，Mac 的查询计划是全表扫描。建议预建查词索引。简版表会合并义项，容易丢掉词义。 |
| [中文维基词典的 Kaikki 数据](https://kaikki.org/zhwiktionary/) · [原始导出说明](https://kaikki.org/zhwiktionary/rawdata.html) | 抽取日期 2026-12-13，原始快照 2026-12-01。同步检查了[英語](https://kaikki.org/zhwiktionary/%E8%8B%B1%E8%AA%9E/index.html)和[英语](https://kaikki.org/zhwiktionary/%E8%8B%B1%E8%AF%AD/index.html)两个分类，合计 97,428 条英语记录。 | 两类混用简繁。保留有中文释义的义项，将词形指向原词。部分词条只有拼写或语法关系。站点提示分语言后处理下载将逐步停用，正式生成时应改用原始 JSONL 并固定快照。 |
| [ECDICT](https://github.com/skywind3000/ECDICT) · [MIT 许可](https://github.com/skywind3000/ECDICT/blob/master/LICENSE) | 基础版 ecdict.csv 共 770,611 行数据，62.95 MiB。可读取中文释义、音标、词形关系和考试标签。保留拼写、查询键、音标、中文释义、词形和索引的 SQLite 样本为 72.18 MiB，gzip 后 31.78 MiB。 | 仓库标注 MIT。README 说明早期包含多份外部资料、抓取的音标和社区贡献。[上游讨论](https://github.com/skywind3000/ECDICT/issues/134)仅作风险线索。当前未逐项核清上游内容权利，暂不随公开版分发。 |
| [CC-CEDICT](https://www.mdbg.net/chinese/dictionary?page=cc-cedict) | 只核对格式、方向和许可，未计入下表。 | 以中文词头、拼音和英文释义为主。反查英文释义可能匹配到解释中的普通词，适合作为汉英功能的备选。 |

## 在 EchoEcho 的文章上实测

使用现有 [News](../entry/src/main/ets/data/News.ets) 和 [MediaWiki](../entry/src/main/ets/data/MediaWiki.ets) 适配器，从四份在线响应提取正文，随后在 Mac 本地查询词典。VOA 在当前 Mac 上直连时 TLS 连接失败，另以两个公开网页补测，单独列出结果。四篇不代表所有题材。

| 文章 | 词次 | ECDICT 直接 | WikDict 直接 | 中文维基直接 | 两库合并并查收录词形 | 再尝试规则推导 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [简明英文 Ocean](https://simple.wikipedia.org/wiki/Ocean) | 808 | 803 | 669 | 494 | 755 | 788 |
| [英国政府海岸步道新闻](https://www.gov.uk/government/news/norfolk-path-completed-as-final-37-mile-stretch-opens-for-walkers) | 567 | 554 | 432 | 289 | 487 | 522 |
| [NIST 风险管理报道](https://www.nist.gov/news-events/news/2026/12/nist-drafts-updated-super-intelligence-risk-management-framework-seeks) | 451 | 441 | 341 | 209 | 379 | 418 |
| [美联储公告](https://www.federalreserve.gov/newsevents/pressreleases/enforcement20261211a.htm) | 82 | 81 | 63 | 26 | 67 | 70 |
| **合计** | **1,908** | **1,879** | **1,505** | **1,018** | **1,688** | **1,798** |
| **按出现次数** | | **98.5%** | **78.9%** | **53.4%** | **88.5%** | **94.2%** |
| **按 755 种不同拼写** | | **96.6%** | **61.9%** | **37.1%** | **78.3%** | **89.4%** |

**命中只表示找到含汉字的候选，未验证上下文词义正确率。** 去重统计能减轻高频词重复出现的影响。口径与阅读器空白分词不同，因此 Ocean 展示 812 词，查词测试为 808 次。技术与财经缩写、人名和地名仍参与统计。

1. 排除标题块，取连续英文字母，保留词中的直撇号和弯撇号，按连字符拆分。统一撇号并转小写。这里故意保留宽松匹配，供分析错配。
2. ECDICT 读取 translation，WikDict 读取 translation 表的 trans_list。Kaikki 只看 lang_code 为 en 的记录，排除 form_of 关系本身，将含汉字的 glosses 计作释义。两库直接合并为 92,978 个规范化键，直接命中 1,582 次（82.9%）。
3. 中文维基词形来自 form_of 及带单复数、时态、分词、比较级等标签的 forms，只保留能指向有中文释义的原词的关系。实测建库有 153,088 条义项和 31,176 条非自身的词形关系。词条等值查询和词形等值查询都命中索引。
4. 最后一列额外尝试所有格、复数、第三人称、-ed 和 -ing 等常见变形，候选存在就算命中。多出的 110 次不能自动当成正确释义。例如 lipped 被猜成了河名 Lippe。这一列仅用于评估风险。

## 单独补测 VOA 教材

通过网页检索读取以下两篇 VOA 教材的主文，用同一分词和查词规则复测。排除小标题、主持人结语、署名和文末词汇表。这组数据没有经过应用的 VOA 解析器，所以与阅读器词数及前表分开统计。

| 教材 | 词次 | ECDICT 直接 | WikDict 直接 | 中文维基直接 | 两库合并并查收录词形 | 再尝试规则推导 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Can Artificial Intelligence Make Doctors Better?](https://learningenglish.voanews.com/a/can-artificial-intelligence-make-doctors-better/4686385.html) | 376 | 373 | 310 | 216 | 337 | 364 |
| [Discussing Artificial Intelligence](https://learningenglish.voanews.com/a/discussing-artificial-intelligence/7245715.html) | 628 | 624 | 542 | 344 | 580 | 619 |
| **合计** | **1,004** | **99.3%** | **84.9%** | **55.8%** | **91.3%** | **97.9%** |

两篇主文有 348 种拼写，组合库含收录词形时命中 298 种。缺项中 questions 出现了 16 次，cells 出现 4 次。规则推导对复数有帮助，但 lives 一类拼写可能有多种原形，不能直接选择第一个候选。

## 影响学习体验的实测例子

| 点中的词 | 数据里的问题 | 建议行为 |
| --- | --- | --- |
| bank、interest rate | WikDict 简表可能漏掉河岸义。两个来源对利息和利率的处理也不同。 | 使用分义表。单词和原文实际匹配到的词组分别展示，保留来源，避免混成一个释义。 |
| went、was、has | 组合库未命中 went、has。转小写后 was 可能命中姓氏 Was。 | 优先原样匹配，限制专名回退。单独校验 go、be、have 等常用动词的变形，保证展示的是动词义。 |
| studies、studied、running、children | 形态可同时对应不同词性。ECDICT 的 studied 直接释义偏向形容词，另有 study 词形关系。 | 同时保留原词释义和可验证的原形入口。低置信度的规则推导只作为「可能的原形」。 |
| AI、machine learning、large language model | 前两项组合库可以找到，最后一项在本次三份数据中均未直接命中。 | 保留缩写大小写。检查点中词前后的相邻词，不跨句拼接。无可靠释义时允许退回单词，不生成虚假翻译。 |

## 后续验证

扩大 VOA 教材和各类新闻的人工抽样，分别统计点击命中率和首条释义准确率。重点检查多义词、学科词汇、专名、长短语及缩写。公开发布前，依照 [Wikimedia 使用条款第 7 节](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use#7._Licensing_of_Content) 逐项复核词库许可、署名及第三方例外。

### 样本标识

以下为本次输入文件的 SHA-256 前 16 位。上游会更新，复测时应先核对版本。

| 文件 | 标识 |
| --- | --- |
| ECDICT 基础 CSV | d1ecbdf9ee2b920a |
| WikDict en-zh.sqlite3 | 8bb402203d3abe77 |
| Kaikki 英語 JSONL | 9598fe14edb6330d |
| Kaikki 英语 JSONL | e6fed7e4500d7f8d |
