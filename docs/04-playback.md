# 04 · 英文朗读和底部播放器

[返回总计划](./README.md) · [开发版实测及差异](./05-device-check.md) · [交互](./01-ui.md) · [正文与位置](./03-reader.md)

**优先播放与正文对应的 VOA 原声。** 没有可用原声时使用「设置 → 英文语音」中选择的音色。应用内英式女声 [Cori](./08-cori-validation.md) 随包提供。系统朗读需要安装相应英文音色。

## 查词发音

[浮窗和词条页的扬声器](../entry/src/main/ets/ui/PronounceButton.ets)使用「设置 → 英文语音」选择的音色。浮窗读原词，词条页可分别读原形和短语。[单词发音](../entry/src/main/ets/playback/WordVoice.ets)在设备上完成，不依赖在线词典。系统音色缺失或启动失败时用随包的 Cori，不自动下载，也不改动音色偏好。Cori 在本次阅读期间仅复用最近一次单段发音的音频，退出阅读器后释放。

[发音控制](../entry/src/main/ets/playback/Pronunciation.ets)由同一阅读器及其词条页共用。点扬声器临时暂停文章，结束后原声从暂停位置继续，朗读从本句开头恢复。原本暂停或未开启的播放器保持原状。切换词条时终止上一次发音。词语发音不新建后台任务，不计入文章重复次数。关闭播放器、退出文章或音频被系统打断时，旧回调不会重新启动播放。

## 点耳机后的选择

1. [正文解析](../entry/src/main/ets/data/Markup.ets) 从 `article-content` 内第一个 `media-pholder--audio` 提取官方 MP3，优先普通码率。只接受指定 VOA 音频主机的 HTTPS `/vle/` 路径。新文章有无音轨随收藏保存。旧版 VOA 收藏首次收听时补查，保留原有正文和阅读进度。
2. [Recording](../entry/src/main/ets/data/Recording.ets) 优先打开已有缓存，未命中时才下载。单次限 12 MiB，拒绝重定向，检查响应、文件头和写入长度。已收藏的文章在写完后把临时文件改名放入应用缓存目录。未收藏的预览只持有临时文件描述符。若试听后才收藏，请在联网时再次打开播放器完成缓存。系统可能回收缓存，移除收藏时也会清理。
3. [OriginalPlayer](../entry/src/main/ets/playback/OriginalPlayer.ets) 用 Media Kit 的 AVPlayer 打开文件，准备好后按毫秒恢复位置并自动播。原声支持暂停、继续、拖动、前后 15 秒。播放时约每 5 秒保存，暂停和离开时保存，播放完成后归零。录音可能包含片头或对话，缺少句级时间戳时不推算高亮。
4. [Playback](../entry/src/main/ets/playback/Playback.ets) 在原声启动超过 10 秒、资源或解码失败时释放播放器，自动转入所选的离线朗读流程。无音轨的文章直接朗读。两种进度独立，切换时从上次朗读的句子或第一句开始。关闭后再点耳机会重新尝试原声。关闭或退出当前文章会使旧的异步请求失效。

[播放器显示状态](../entry/src/main/ets/playback/PlaybackPhase.ets) 与音频准备过程分开处理。同一音源暂停后继续或自动进入下一遍时，保留当前面板，等音频回调确认后再更新图标。首次加载或从原声切换到离线朗读时显示准备提示。缺音色、错误、结束和关闭立即更新界面。

## 重复播放与睡眠定时

[播放选项](../entry/src/main/ets/playback/ListeningOptions.ets) 区分本机默认值和当前播放状态。可从「设置 → 播放偏好」或[播放器弹窗](../entry/src/main/ets/ui/ListeningOptions.ets)修改。[Library](../entry/src/main/ets/data/Library.ets) 使用已有的 ArkData Preferences 文件 `reading` 保存播放次数 `repeatCount`、睡眠分钟数 `sleepMinutes` 和原声倍速 `originalSpeed`，所有文章共用。旧版本没有这些键时使用初始值，读取到无效值时只回退对应一项。当前遍数和定时截止时间只保存在内存。

- **原声倍速**。播放器仅在播放或暂停 VOA MP3 时显示倍速，初始 1.0x。可选 0.5x、0.75x、1.0x、1.25x、1.5x、2.0x 和 3.0x。用 [OriginalPlayer](../entry/src/main/ets/playback/OriginalPlayer.ets) 映射 AVPlayer 的 `PlaybackSpeed` 枚举，调用 `setSpeed`，收到 `speedDone` 后更新标签与 AVSession 的 `speed`。进度和快进仍以原音轨时间计算。暂停恢复、自动重复沿用同一播放器。新开原声在 prepared 阶段应用偏好值。播放器调速只在收到匹配的 speedDone 后保存。切换到离线朗读不会覆盖原声倍速。定时退出按真实时间计算。
- **重复播放**。「重复 x N」表示总遍数，初始为 1。重新设置时从当前这一遍算起。暂停、切句、拖动进度和原声切换至离线朗读都不消耗次数。只有 AVPlayer 的 `completed` 或最后一句的播放完成回调才计入一遍。未达总遍数时用同一播放器从头重播，或从第 1 句继续合成并使用新的请求 ID。达到上限后显示「已听完」。「仅播本遍」取消本次剩余遍数。重播、关掉再打开或换文章从第 1 遍开始，沿用保存的次数。要改为每篇只播一遍，输入 1 并确认。
- **定时退出**。「睡眠 : M」显示向上取整的剩余分钟，0 表示关闭。首次预填 15 分钟，仅接受 5 的正整数倍。保存时长不会启动或重置运行中的定时，点「开始计时」或「重新计时」才生效。取消或到期保留上次选定的时长，下次启动应用时定时关闭。应用使用系统启动以来的毫秒数计算截止时间，包含设备休眠时间。重新确认会替换旧截止时间。「关闭定时」立即取消。暂停、文章播完、关掉播放器或切文不取消定时。
- **到时处理**。[入口页](../entry/src/main/ets/pages/Index.ets) 协调当前阅读页停止播放、保存已收藏文章的进度，然后通过 [UIAbilityContext.terminateSelf](https://developer.huawei.com/consumer/cn/doc/harmonyOS-faqs/faqs-ability-141/) 正常退出。按系统默认行为保留最近任务快照。播放中计时继续。若暂停后应用被系统冻结，无法执行定时回调，恢复到前台会复查截止时间。定时仅在本次应用会话生效。

## 方案比较

| 方案 | 适合场景 | 对首版的影响 |
| --- | --- | --- |
| [应用内 Cori](./08-cori-validation.md) | 在独立 Worker 上离线合成，使用 AudioRenderer 按句播放 | 英式女声，独立于系统音色目录。失败可重试或本次切换到系统语音 |
| [Core Speech Kit 文本转语音](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/texttospeech-guide/) | 直接合成和播报可读文本，自定义 UI 与当前句高亮 | 选择系统音色时采用。无需为每篇下载 MP3，需处理语音包、句间衔接和版本兼容 |
| [Speech Kit 朗读控件](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/speech-textreader-guide/) | 用系统面板快速听长文 | 可对比体验。[TextReader](https://developer.huawei.com/consumer/cn/doc/harmonyOS-references/speech-textreader-api/) 自带面板，SDK 的 init 声明要求后台运行权限。须另验离线英文、样式和精确句位能否满足需求 |
| [AVPlayer](https://developer.huawei.com/consumer/cn/doc/harmonyos-Guides/using-avplayer-for-playback/) 播放原声 | 已授权且能与文章对应的真人录音，按时间定位 | VOA 首选。播放前加载，按需缓存。有时间轴才提供逐句联动 |
| 云端 TTS 或自行管理 PCM | 需要额外音色、音频编辑或精确时间轴 | 增加正文传输、服务费用或缓冲和中断管理。首版不上传正文，不生成整篇音频缓存 |

## 系统朗读的 SDK 与手机兼容性

依据 [textToSpeech API](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/hms-ai-texttospeech/)、[错误码](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/errorcode-corespeech/) 和本机 HarmonyOS 26.0.1 SDK 中的 `hms/ets/api/@hms.ai.textToSpeech.d.ts`。声明能证明接口存在，设备行为待测。

| 已核对约束 | 实现决定 |
| --- | --- |
| 系统能力为 `SystemCapability.AI.TextToSpeech`，使用 `@kit.CoreSpeechKit` | 先判能力，再查询音色。能力缺失时仍可正常阅读 |
| `textToSpeech.listVoices` 和 `downloadVoice` 从 API 19 提供。离线模式为 `online: 1` | 离线查询设备的音色列表，保留可用英文变体，使用系统实际返回的语言、角色和风格。文档列出的美式英语 Laura 为 `person=8` |
| `status` 可空，`INSTALLED` 已安装，`GA` 可下载，`EOM` 不可用 | 无状态时尝试创建引擎确认，不猜安装成功。音色不可用时不自动改用中文音色 |
| 单次 `speak` 最多 10,000 字符。需先 `setListener`。请求 ID 受字符限制 | 一次一个语句片段。用字母数字 ID，如 `S3R17`，不把文章标题放进 ID |
| `onComplete` 的 `type=0` 表示合成结束，`type=1` 表示播放结束 | 只有当前请求的播放结束能推进队列，忽略重复、合成结束和旧回调 |
| `TextToSpeechEngine.pause()` 与 `resume()` 从 **26.0.1** 提供 | 工程最低 API 24，用户报告的 26.0.0 也需走兼容路径。第一版先做通用的句首恢复，原生暂停可独立增强 |

**版本分支**。若增加原生暂停，先用 `deviceInfo.sdkApiVersion >= 26` 保护，再用 [deviceInfo.apiAvailable](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/js-apis-device-info/) 判断 `'26.0.1'`，再校验引擎能力。该判断方法本身从 26.0.0 才有。编译目标高于手机版本不意味着能直接调用。若原生暂停失败或会话被释放，回退到句首恢复。

## 选择朗读音色

[音色选择面板](../entry/src/main/ets/ui/VoiceCell.ets) 和播放器复用[音色列表](../entry/src/main/ets/playback/VoiceCatalog.ets)。语言标记忽略大小写，兼容连字符和下划线。以语言、角色编号和风格组合去重，同一项优先采用已安装的记录。只显示设备实际返回且未下架的音色。英式英语排在前面，其他语言单独展示，仅供查看。

选择保存在本机阅读偏好 `englishVoice` 中。启动系统朗读时优先匹配该选择，其次选择已安装的英文音色，最后才查找可下载的英文音色。下载完成后再次查询，并核对同一角色和风格的安装状态。下载失败或取消不会改写此前的选择。没有任何可用英文音色时保留阅读功能并提示用户。

## 系统朗读如何开始

1. 用户点耳机，阅读页同步展开底栏，显示「准备朗读」。已有同篇会话只把底栏带回视野，连续点击不能新建两个引擎。首次从第一句开始，有听读记录就定位到未完成句，已听完从头开始。
2. 核对当前快照允许朗读且有可读正文。检查设备能力与英文音色。已安装则 `createEngine` → `setListener` → 首次 `speak`，等 `onStart` 再显示正在播放和高亮。用户无须再按一次播放。
3. 如需下载，底栏显示「需要英文语音包」和「下载并收听」。用户确认后，用查询所得的语言、音色、风格及新请求 ID 调用 `downloadVoice`，订阅进度、完成、取消、错误。下载完成或提示已下载时重新查询，仅当原页面仍在前台、同一篇且仍有播放意图时自动播。用户取消、关闭、切文或离开后只更新资源状态。设置页主动下载永不自动播文。
4. 无网未装、无可用音色、正文不支持、音频被占用须分别提示，保留阅读。提供「重试」或「查看音色」。失败时不把状态显示为正在播放。退出时解注册下载监听，关闭会话不等同于卸载系统音色。

## 系统朗读的控制器和状态

```text
PlayerBar / ReaderView     展示 PlayerState，提交播放意图
          ↓
PlaybackController         持有文章版本、会话代次、当前句和唯一活动请求
    ├─ SentenceQueue       按正文偏移定位，生成下一条待播片段
    ├─ VoiceCatalog        查询、下载、刷新英文音色
    ├─ SpeechEngine        封装 Core Speech Kit，测试时可替换为假引擎
    └─ ProgressStore       写入已收藏文章的听读位置
```

| 当前情形或事件 | 状态和动作 |
| --- | --- |
| 关闭 → 点耳机 | `Preparing` → 缺包到 `NeedsVoice`，可播则等 `onStart` 进入 `Playing` |
| 播放中暂停 | `Paused`。通用路径先使请求失效，保存当前句首并 `stop`。点继续重新播本句，底栏说明「从本句开头继续」 |
| 上一句 / 下一句 | 先停止旧请求再定位，播放态切句后继续，暂停态只定位。到边界禁用对应方向 |
| 单片段播完 | 确认活动请求和播放完成类型，消费一次。长句有后续片段则接着读，整句结束才更新句子序号和高亮 |
| 末句播完 | 若还需重复，返回第一句。最后一遍进入 `Ended`，清除高亮，保留「重播」按钮 |
| 失败或启动超时 | `Error`，停止队列并保留可重试句位。只在用户重试时重建，不无限循环 |
| 切到后台 | 保存位置并保持当前播放状态。后台任务不可用时暂停，系统中断后由用户恢复 |
| 关闭、返回、切文或销毁 | 使会话失效，停止、写入、释放引擎并撤销监听。销毁和重复关闭均须安全 |

所有按钮、生命周期、引擎回调串行处理。控制器按会话代次和请求 ID 双重校验，停止前先使旧请求失效。切句要等旧播报停止或确认引擎空闲，超时则释放后重建。迟到的 `onStop` 只结束旧操作，不能停止新句。异步建引擎晚于退出时，立即释放该实例。

## 英文分句和进度

- 从规范化的正文块生成句子，按段保序。默认略过标题、署名、参考列表。优先以句末标点、闭引号及后续空白识别边界。建立 `Dr. Lee`、`U.S.`、`e.g.`、`3.14`、缩写位于句尾、网址、引号和无句号末段的测试集。
- 超长句在分号、逗号、空白处递进切片，建议初始上限 500 个 UTF-16 码元，避免截断代理对和组合字符。片段映射回原句。正常句一条请求，实测句间停顿若明显，再比较按短段合并时丢失的高亮精度。
- 底栏显示「第 3 / 28 句」和按句进度。只在朗读当前位置附近自动跟随。用户主动滚动后暂停跟随，显示「回到朗读处」。朗读和手动阅读使用两套存档。
- 系统朗读按句显示进度，仅原声播放器支持倍速。

## 后台播放

- [模块声明](../entry/src/main/module.json5) 使用 `ohos.permission.KEEP_BACKGROUND_RUNNING` 和 `audioPlayback`。[BackgroundAudio](../entry/src/main/ets/playback/BackgroundAudio.ets) 通过 [AVSession](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/avsession-access-scene/) 发布文章标题、来源、播放状态，注册播放、暂停和停止。只有原声注册时间定位并提供真实时长。系统朗读按 [Core Speech Kit](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/hms-ai-texttospeech/) 配置 `isBackStage`。
- 首次播放、暂停恢复与自动重播都经 [Playback.beginAudio](../entry/src/main/ets/playback/Playback.ets)。先准备好 AVPlayer 或系统朗读引擎，再申请或复用[音频播放长时任务](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/continuous-task/)。等待系统返回后，核对仍是同一次播放且仍在准备中，再调用 `play()` 或 `speak()`。下载原声或语音包期间不提前占用任务。等待时关闭或切文会使旧回调失效。切到桌面保持原来的音轨或句子队列。回到阅读页时，仅在开启跟随时定位到当前句。
- 暂停时停止长时任务，保留媒体会话以响应系统继续命令。达到播放遍数、关闭底栏、退出文章、定时结束或播放失败时清理任务、监听和媒体会话。若后台任务申请失败，提示用户并在退到后台时暂停。

## 最小测试矩阵

| 层次 | 必测案例 | 判断依据 |
| --- | --- | --- |
| 单元 | 合成完成后再播放完成、重复完成、停止晚到、下载中退出、连跳两句 | 每一逻辑句只推进一次，活动引擎最多一个，退出后无新播报 |
| 目标手机 | 首次下载与取消、已装飞行模式冷启动、三句跨段、听完重播、暂停后切文 | 记录系统版本、英文音色、首句延迟、相邻句间停顿和实际听感，确认出声与高亮一致 |
| 中断与兼容 | 息屏、来电、拔耳机、后台返回、进程重启、API 24 与 26.0.0 的兼容路径 | 无隐式续播和串音。无对应设备时标注未测，假引擎测试单列。26.0.1 原生增强另测 |
