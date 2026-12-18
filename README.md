<img src="docs/brand/echo.png" width="96" height="96" alt="EchoEcho">

# EchoEcho

Read English articles on HarmonyOS, listen to the original audio or an offline voice, and tap any word for a Chinese definition.

EchoEcho 是一款用 ArkTS 和 ArkUI 开发的英语学习应用。搜一篇感兴趣的文章，收藏后就能离线阅读。遇到生词，轻点查看释义和发音，点星标就能留到词语本里复习。

## 从第一篇文章开始

1. 在首页点右上角搜索，从新闻、VOA Learning English、简明英文或英文百科选择文章。结果会显示来源、日期、词数和估算难度等信息。
2. 点星标保存正文。下次从首页打开时，可以接着上次的位置读。
3. 点阅读器右上角的耳机。有 VOA 原声时优先播放原声，也可以用设备上的英文语音朗读。播放器支持后台播放、重复、倍速和睡眠定时。
4. 轻点单词查看浮窗，点扬声器听发音，点释义进入词条页。首页左侧菜单里的「词语本」用于复习，「词典」可以直接搜索、查看联想词和清除历史。

**离线使用**　收藏会保存正文。要离线听 VOA 原声，先收藏，再联网播放一次，系统之后仍可能清理音频缓存。「设置 → 英文语音」可选择随应用构建的英式 Cori 或手机上可用的系统音色。

**联网查询**　阅读器优先查本地英汉词库，可手动请求在线释义，也可在设置中开启未收录时自动补查。从「词典」进入详情会自动查询在线释义。文章搜索和在线查词会向相应服务发送查询内容。详见应用内的「来源与私隐」和[在线查词说明](docs/10-online-lookup.md)。

## 构建

开发环境使用 DevEco Studio 26.0.1、HarmonyOS SDK 26.0.1、Python 3 和 curl。最低支持 HarmonyOS 6.1.1（API 24）手机。以下命令需要在终端中能使用 DevEco Studio 自带的 `ohpm` 和 `hvigorw`。

```sh
git clone https://github.com/jiangnan44/EchoEcho.git
cd EchoEcho
python3 tools/prepare_cori.py
ohpm install
```

首次构建时，[准备脚本](tools/prepare_cori.py)下载并校验 sherpa-onnx、Cori 模型和许可文件。请在安装依赖前运行该脚本。离线词库已包含在仓库中，无需重新生成。

用 DevEco Studio 打开项目根目录，使用自己的开发者账号配置本地调试签名，选择手机或模拟器运行 `entry`。请勿提交私钥、签名口令或本机配置。

### 本地测试和未签名构建

```sh
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug test --no-daemon
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap --no-daemon
```

没有配置签名时，构建产物位于 `entry/build/default/outputs/default/entry-default-unsigned.hap`。真机安装需要签名。

## 项目文档

[设计与开发记录](docs/README.md) · [文章来源](docs/02-sources.md) · [阅读器](docs/03-reader.md) · [音频播放](docs/04-playback.md) · [离线词典](docs/09-offline-dictionaries.md) · [真机与模拟器验证](docs/05-device-check.md)

## 许可与致谢

EchoEcho 自有源代码采用 [GNU GPL v3.0](LICENSE)（`GPL-3.0-only`）。第三方代码、词库、模型和在线内容各自遵循其原有许可或服务条款。详见[第三方声明](entry/src/main/resources/rawfile/THIRD_PARTY_NOTICES.txt)。

- 离线英汉词库由 [WikDict](https://www.wikdict.com/) 和[维基词典](https://zh.wiktionary.org/)数据整理而成，按 [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) 分发。
- 在线英文释义由 [FreeDictionaryAPI.com](https://freedictionaryapi.com/) 提供，原始词条来自[英文维基词典](https://en.wiktionary.org/)贡献者，采用 CC BY-SA 4.0。部分参考译文来自 [MyMemory](https://mymemory.translated.net/)。
- 仓库不包含 Cori 模型权重或预编译的语音引擎。分发自行打包的应用前，请核对[语音组件与模型的分发条件](docs/08-cori-validation.md#构建与发布)。
