# EchoEcho · HarmonyOS 离线英式朗读调研

[返回计划](./README.md) · 2026-12-14 · 前期调研记录

**后续结论**　真机已验证两种方案。Kokoro 无法赶上实时播放，当前使用带英式发音规则的 Cori。见[逐词实测、样音和落地方案](./08-cori-validation.md)。以下为实测前的选型记录。

**建议先试听 [Emma](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-21-en-gb.wav) 和 [George](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-26-en-gb.wav)，再用 sherpa-onnx 加 Kokoro 做离线验证。** 一个模型包含 8 种英国音色。主要风险是查不到读音时可能漏词。先验证整句读全，再评估长文听感。

[本机上次检查](./05-device-check.md)只返回一个英文系统音色 Laura（美式）。下面的音色由 EchoEcho 在应用内加载，首次取得模型后即可离线合成，不会加入系统音色列表。VOA 有可用原声时仍优先播原声。

## 1. 可选音色

以下链接为上游 WAV 样音，适合比较音色。音色编号来自本次核对的 [Kokoro v1.0](https://k2-fsa.github.io/sherpa/onnx/tts/pretrained_models/kokoro.html) 模型。其他版本应重新核对，不能按编号猜测口音。

| 女声 | 模型标识与编号 | 男声 | 模型标识与编号 |
| --- | --- | --- | --- |
| [Alice](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-20-en-gb.wav) | `bf_alice` · 20 | [Daniel](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-24-en-gb.wav) | `bm_daniel` · 24 |
| [Emma](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-21-en-gb.wav) | `bf_emma` · 21 | [Fable](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-25-en-gb.wav) | `bm_fable` · 25 |
| [Isabella](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-22-en-gb.wav) | `bf_isabella` · 22 | [George](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-26-en-gb.wav) | `bm_george` · 26 |
| [Lily](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-23-en-gb.wav) | `bf_lily` · 23 | [Lewis](https://k2-fsa.github.io/sherpa/_static/kokoro-multi-lang-v1_0/kokoro-1.0-sid-27-en-gb.wav) | `bm_lewis` · 27 |

[原作者的音色表](https://huggingface.co/hexgrad/Kokoro-82M/blob/main/VOICES.md)把这八种音色列为 British English。上游[样音生成命令](https://github.com/k2-fsa/sherpa/blob/master/docs/source/onnx/tts/pretrained_models/kokoro.rst)中英国音色也引用了美式词典，因此样音只供挑选声音。实际验证要显式选用英式读音。

## 2. 哪些方案能接到鸿蒙

| 方案 | 已核对的依据 | 代价和取舍 |
| --- | --- | --- |
| sherpa-onnx + Kokoro 82M v1.0 INT8 | 有[原生 HarmonyOS 工程](https://k2-fsa.github.io/sherpa/onnx/harmony-os/tts.html)和 [ArkTS 的 Kokoro 接口](https://github.com/k2-fsa/sherpa-onnx/blob/v2.0.1/harmony-os/SherpaOnnxHar/sherpa_onnx/src/main/ets/components/NonStreamingTts.ets)。模型内含英式词典。 | [模型压缩包](https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-int8-multi-lang-v1_0.tar.bz2) 126.2 MiB，完整解压文件共 181.1 MiB。8 种音色共用一次下载。 |
| sherpa-onnx + Piper VITS 英国音色 | 上游鸿蒙示例演示英语 Piper。另有 [Cori 样音](https://rhasspy.github.io/piper-samples/samples/en/en_GB/cori/medium/speaker_0.mp3)、Alba、Northern English Male 等[英国模型](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models)。 | 实查 [Cori medium INT8](https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_GB-cori-medium-int8.tar.bz2) 单音色 19.8 MiB，解压 35.6 MiB。适合优先控制体积。2.x 还要准备与 Piper 匹配的英式词典或音素输入。 |
| 独立运行 [eSpeak NG](https://github.com/espeak-ng/espeak-ng) 或 [Piper](https://github.com/OHF-Voice/piper1-gpl) | eSpeak NG 有[英式、RP、苏格兰等发音规则](https://github.com/espeak-ng/espeak-ng/blob/master/docs/languages.md)，也能为神经网络生成音素。Piper 有英国模型。 | 本轮没有找到二者可直接复用的独立 HarmonyOS ArkTS 包。需要另行验证原生移植、绑定及许可，暂不优先。 |

前两项共用同一个推理引擎。上游在鸿蒙文档中演示了美式英语。上表的英国模型尚需在目标手机组合验证。体积只计各自的上游模型文件，另需运行库和下载解压的临时空间。

### 核对过的版本

- 从 [sherpa-onnx v2.0.1](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v2.0.1) 获取 `sherpa_onnx-v2.0.1.har`，用本机 DevEco SDK 静态检查。包内声明 HarmonyOS，含 arm64-v8a 和 x86_64。ARM64 版本链接鸿蒙 N-API 并导出 `SherpaOnnxCreateOfflineTtsOHOS`，四个原生库共约 17.8 MiB。最终安装包增量和运行内存需另测。
- 从 [2.0 起移除了内置 eSpeak NG](https://github.com/k2-fsa/sherpa-onnx/pull/4055)。可用词典或先把文本转成音素再交给引擎，传 `dataDir` 已无效。[1.13.8](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v1.13.8) 的 [Piper 路径](https://github.com/k2-fsa/sherpa-onnx/blob/v1.13.8/sherpa-onnx/csrc/offline-tts-vits-impl.h)仍能使用内置发音规则，可作对照。两个版本都核对了 HAR，不混用示例。
- [sherpa-onnx 源码](https://github.com/k2-fsa/sherpa-onnx/blob/v2.0.1/LICENSE)和 [Kokoro 权重](https://huggingface.co/hexgrad/Kokoro-82M)均标明 Apache-2.0。发布前逐项核查实际分发的模型、音色、词典及原生依赖。Kokoro 整包仍含 `espeak-ng-data`。引入 [eSpeak NG](https://github.com/espeak-ng/espeak-ng/blob/master/COPYING) 或 [Piper 引擎](https://github.com/OHF-Voice/piper1-gpl/blob/main/docs/LICENSING.md)需考虑 GPL 条款。Cori 的旧压缩包写明 LibriVox 录音为公有领域，[新版同名模型](https://huggingface.co/rhasspy/piper-voices/blob/main/en/en_GB/cori/medium/MODEL_CARD)使用另一版训练和数据说明。数据集声明不能单独证明权重可再分发。

## 3. 用五篇文章检查词典

实查 `kokoro-int8-multi-lang-v1_0` 包内的英美词典。`bath` 在英式表里是 /bɑːθ/，美式表里是 /bæθ/。`car` 在英式表里没有词尾 /r/。因此需要同时设置英国音色和 `lexicon-gb-en.txt`。仅改变说话人编号无法保证单词按英式读音合成。

复用[难度调研的五篇 VOA 样文](./06-reading-difficulty.md)。取网页 `article-content` 内的正文段落、标题和列表，略过嵌入媒体，在首次遇到 Quiz 或 Words in This Story 时截断，保留署名。统一弯撇号，按 `[A-Za-z]+(?:'[A-Za-z]+)*` 提取单词、转为小写，再和英式词典的首列比对。按出现次数统计，不计数字，连字符拆分。

| 样文 | 词次 | 查无完全匹配的词次 | 例子 |
| --- | ---: | ---: | --- |
| [讨论 AI](https://learningenglish.voanews.com/a/discussing-artificial-intelligence/7245715.html) | 646 | 36 | questions、answers |
| [AI 与工作表现](https://learningenglish.voanews.com/a/study-finds-ai-tools-help-but-also-hurt-worker-performance/7296498.html) | 614 | 65 | ChatGPT、tasks |
| [莱特兄弟](https://learningenglish.voanews.com/a/wilbur-and-orville-wright-the-first-airplane/7998765.html) | 455 | 32 | Wilbur、Orville |
| [科技创业](https://learningenglish.voanews.com/a/tech-start-up-outside-silicon-valley/3627307.html) | 1,324 | 96 | businesses、companies |
| [缝纫与编织](https://learningenglish.voanews.com/a/sew-and-knit-/7995839.html) | 387 | 13 | differences、seamstresses |
| **合计** | **3,426** | **242（7.06%）** | 包含常见变形和专名 |

**7.06% 只表示单词直接查表未命中。** 实际分词、短语和文本处理会改变结果，尚未测量漏读率。值得注意的是 [v2.0.1 的 Kokoro 词典路径](https://github.com/k2-fsa/sherpa-onnx/blob/v2.0.1/sherpa-onnx/csrc/offline-tts-kokoro-impl.h#L675-L752)遇到未命中的词可能跳过并继续生成音频。只监听合成失败无法兜底。即使查到了，`AI` 这一缩写也需要专门核对是否逐字母朗读。

建议先验证带英式发音规则的离线文本处理，覆盖复数、缩写、数字、日期、金额及专名，再用同一批样文逐句对照。可评估通过 `phonemeCodepoints` 提交与模型匹配的音素。若某句仍不能保证读全，预先提示并允许整句切换到已安装的系统音色。不要在同一句中静默漏词、换口音或上传原文。

## 4. 最小真机验证方案

1. 在独立验证工程中锁定上面的 HAR 及模型。Kokoro 先用 `model.int8.onnx`、`voices.bin`、`tokens.txt` 和 `lexicon-gb-en.txt`，四个文件合计 141.9 MiB。先核实 DevEco API 26 工程能否编译、加载，断网冷启动测试 Emma 和 George。用 `bath / dance / tomato / car` 比较英美发音，再试含 AI、ChatGPT、日期及金额的完整句子。
2. 参考上游 [Worker](https://github.com/k2-fsa/sherpa-onnx/blob/v2.0.1/harmony-os/SherpaOnnxTts/entry/src/main/ets/workers/NonStreamingTtsWorker.ets) 和 [AudioRenderer](https://github.com/k2-fsa/sherpa-onnx/blob/v2.0.1/harmony-os/SherpaOnnxTts/entry/src/main/ets/pages/Index.ets) 分句合成并按返回采样率播放，预取下一句。记录首句出声时间、峰值内存、实际安装增量和合成耗时与音频时长之比。长文持续播放时该比值应低于 1，并检查句间停顿。
3. 验证通过后再接入 [VoiceCell](../entry/src/main/ets/ui/VoiceCell.ets)，把「应用内离线音色」和[系统音色](../entry/src/main/ets/playback/Voices.ets)分组。保存引擎、模型版本和音色名，保留已有系统偏好。让用户先试听，再主动下载、校验或删除整包。
4. 复用 [Playback](../entry/src/main/ets/playback/Playback.ets) 的句队列和[后台播放](../entry/src/main/ets/playback/BackgroundAudio.ets)。当前句实际播完再推进高亮和重复次数，切句或退出时丢弃已失效的合成结果。断网复测暂停、锁屏、切句、重复和睡眠定时，回归 VOA 原声优先。

本轮校验了 [HAR 发布资产](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v2.0.1)及[模型发布资产](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models)的 SHA-256。为区分可能同名更新的文件，记录所测版本。

| 文件 | SHA-256 |
| --- | --- |
| `sherpa_onnx-v2.0.1.har` | `141ee0e1a175688bc27280a9cb9e4ca19c74bbdff92eb821240749b6348deb5a` |
| `sherpa_onnx-v1.13.8.har` | `3ac965bf79bef8dfa8858fdbe3794e78ec6c66e8668e489fde58e17fee29fc46` |
| `kokoro-int8-multi-lang-v1_0.tar.bz2` | `72c347230107ef8a31098ec4d468a605244beef5f1ed00db97efa13518800653` |
| `vits-piper-en_GB-cori-medium-int8.tar.bz2` | `169ca8aff3adb271f009a4924c99928a811dbf2b52eaca2dbb460e8c34478c93` |
