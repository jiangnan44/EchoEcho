# 08 · Cori 英式离线朗读与漏词验证

[返回总计划](./README.md) · [前期选型与五篇样文](./07-offline-british-tts.md) · 2026-12-14

**设置 → 英文语音 → Cori** 可启用应用内英式女声。应用保留当前语音偏好，仍可选择系统美式女声 Laura。VOA 有可用原声时优先播放原声。Cori 在本机合成，无需下载系统语音包，也不会把文章发给语音服务。

## 同一句话的对照

输入为 “Wilbur and Orville designed the first aeroplane.”。对比开头的两个人名即可识别漏词。

- [词典方案 · Mac 合成 · 1.90 秒](./samples/dictionary-wright.wav)。日志明确记录跳过 Wilbur 和 Orville。此方案已排除。
- [Cori · 手机合成 · 2.69 秒](./samples/cori-wright.wav)。离线转写包含两个人名。
- [Cori · 手机合成日期与小数 · 5.02 秒](./samples/cori-numbers.wav)。输入为 “On March 12, 2026, sales rose by 3.5 percent.”

手机测试保存合成结果，再转换为单声道 16 位 WAV。没有录制麦克风或让手机外放。

## 如何判定漏词

[五篇 VOA 样文](./07-offline-british-tts.md#3-用五篇文章检查词典)的 3,426 个词次中，有 242 次查不到英式词典。保留大小写得到 99 种拼法，忽略大小写后为 96 种。下表每项都把 99 种拼法逐个交给引擎，避免其余单词遮住漏读。可复查[逐词数据](./samples/cori-word-check.csv)。

| 环境 | 模型和读音处理 | 单独合成有声的词 |
| --- | --- | ---: |
| Mac | sherpa-onnx 2.0.1，Kokoro INT8，英式词典 | 0 / 99 |
| Mac | sherpa-onnx 1.13.8，Kokoro INT8，eSpeak NG | 99 / 99 |
| Mac | sherpa-onnx 1.13.8，Cori medium INT8，eSpeak NG | 99 / 99 |
| HarmonyOS 7.0.0 API 26 真机 | 同上，使用鸿蒙 HAR | 99 / 99 |

再把词插回句子。词典方案将 “We studied today.” 和 “We studied ChatGPT today.” 合成为 1.259 秒和 1.296 秒。第二句有音频，但日志记录了 `OOV word skipped`。手机上的 Cori 分别为 1.300 秒和 2.140 秒。

[设备回归测试](../entry/src/ohosTest/ets/test/CoriSpeech.test.ets)使用实际模型和与播放器共用的[合成函数](../entry/src/main/ets/playback/CoriEngine.ets)，覆盖 ChatGPT、questions、Wilbur、Orville、companies 和自造词 Qelvorix。要求单读通过非静音检查并长于 0.15 秒，放回句中后比对照句长至少 0.12 秒。测试不接扬声器。

**验证边界**。时长和能量能发现这次复现的漏词模式，无法判断每个音是否读准。AI、OpenAI、ChatGPT 同句时自动转写不稳定，需要人工听辨。未逐字核听五篇全文。不得把查表未命中比例当作全文漏读率，也不能用非空音频证明整句读全。

## 真机性能

使用临时签名包、3 个推理线程和离线合成，初始化单独计时。实时系数为合成秒数除以音频秒数，小于 1 表示能赶上播放。两组全部样本数不同，另列相同四句便于比较。

| 引擎 | 初始化 | 全部样本 | 合成 / 音频 | 实时系数 | 相同四句的合成 / 音频 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Kokoro | 2.17 秒 | 25 | 200.80 / 81.65 秒 | 2.459 | 36.85 / 14.73 秒 |
| Cori | 2.66 秒 | 128 | 88.19 / 186.40 秒 | 0.473 | 6.79 / 13.94 秒 |

Cori 全部 128 项有声，最慢一项实时系数 0.777。四个较长阅读片段共用时 11.89 秒，音频 23.72 秒。手机测试完成后已清理临时模型、恢复测试前的签名包和屏幕超时设置，并确认仍有四篇收藏。手机只验证离线合成，未安装最终播放器。

## 播放器和验收

- [CoriReader](../entry/src/main/ets/playback/CoriReader.ets) 用独立 [Worker](../entry/src/main/ets/workers/CoriWorker.ets) 逐段合成。长句尽量在 110 字符以内按空白切段，一次只发一个合成任务，最多缓存三段。AudioRenderer 按 22,050 Hz 单声道播放。高亮按音频实际消费的句子更新。
- [Playback](../entry/src/main/ets/playback/Playback.ets) 复用原有后台任务、系统媒体控制、重复及睡眠定时。暂停或跳句会释放引擎，继续时从该句开头重新加载，需等待初始化和首段合成。重复时复用引擎。VOA 原声的倍速逻辑保持独立。
- 空结果、静音、非法采样或合成超时会停止并提示重试。可选「本次改用系统语音」，保留 Cori 偏好。音频检查无法识别一段正常音频里个别词的发音错误。
- 本地 53 项单测通过，包含[分段、音频校验和进度测试](../entry/src/test/CoriAudio.test.ets)。HarmonyOS 模拟器 2 项设备测试通过。静音测试包验证暂停、跳句、恢复、切到桌面后完成第 2 遍、任务释放及合成中关闭。换回正常调试包后验证设置可见 Cori 和 Laura，选择 Cori 并重启仍保留。真机长时间连续听读、音频打断和口音听感仍需另验。

## 构建与发布

首次构建先按[复现命令](./05-device-check.md#实现与复现)准备依赖。[准备脚本](../tools/prepare_cori.py)通过 SHA-256 校验 [HAR 1.13.8](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v1.13.8)、[模型](https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_GB-cori-medium-int8.tar.bz2)及许可证文本。下载缓存默认为工程内的 `.hvigor/voice-downloads`，可通过 `ECHO_VOICE_CACHE` 指定。生成的 HAR、模型和通知附件在忽略清单中。升级时重验读音处理，[2.0 变更](https://github.com/k2-fsa/sherpa-onnx/pull/4055)移除了内置 eSpeak NG。

本开发版随包提供约 19.2 MiB 的英文模型和读音数据，含原生库的签名调试 HAP 为 59.16 MiB。首次使用会将资源展开至约 19.2 MiB 的应用缓存，系统清理后可离线重建。

公开分发前需复核[依赖清单](../entry/src/main/resources/rawfile/THIRD_PARTY_NOTICES.txt)、[eSpeak NG 的 GPLv3 条款](https://github.com/csukuangfj/espeak-ng/blob/7251208ee427ef87e94f39d0e99b15d287224ed6/COPYING)、对应源码提供方式及模型再分发授权。本次模型卡将 LibriVox 训练数据标为公有领域，未明确单列权重许可。当前只做本地开发验证。
