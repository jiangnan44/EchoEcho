# 11 · EchoEcho 华为应用市场上架检查

[返回总计划](./README.md) · 2026-12-18 · HarmonyOS 原生手机应用

**建议先确认首发内容和发布主体，再办备案、准备正式包。** 当前版本能直接浏览境外新闻、收藏正文、播放原声并合成语音。个人开发者能否按语言工具发布这套功能，是最值得先问清的问题。

以下按免费、无登录、面向中国大陆的手机应用评估。华为[分发地区说明](https://developer.huawei.com/consumer/cn/doc/App/agc-help-release-app-area-0000002313510997/)目前写明，手机应用在海外暂不提供客户端下载。核对范围是官网和本地工程，开发者后台的账号主体、已签协议、备案状态、证书和最终分类尚未核验。

## 1. 先确定首发范围

| 当前功能 | 依据与判断 | 首发建议 |
| --- | --- | --- |
| [新闻搜索](../entry/src/main/ets/pages/SearchPage.ets)默认打开英国政府新闻，还有 NIST、美联储和 VOA | 华为[应用资质审核要求](https://developer.huawei.com/consumer/cn/doc/App/80301/)将新闻资讯列为需提供许可证及附页的内容。[网信办规定](https://www.cac.gov.cn/2017-05/02/c_1120902760.htm)第 2、5、6、15 条涵盖经济等公共事务报道、转载许可、境内法人条件和转载来源。若按新闻服务认定，个人无法以自然人身份申请该许可，境外稿源还涉及转载范围。 | 请华为按实际页面和样例确认分类。个人首发优先考虑自有或已获授权的非时政英语材料、查词、词语本和听读。若需精简，应实质调整推荐、搜索结果、正文及音频范围，单改标签不能消除风险。 |
| 教材、文章收藏、配套 MP3 | 华为对出版物和有声读物有专门要求。工信部对从事新闻、出版、教育等互联网信息服务的备案另有主管部门文件要求。普通查词、辅助朗读与经营课程或有声书业务的边界，应结合实际业务确认。[华为资质表](https://developer.huawei.com/consumer/cn/doc/App/80301/) · [工信部备案通知](https://nmca.miit.gov.cn/zwgk/zcwj/wjfb/art/2023/art_1e97112f056141ffba534dfe9e822063.html) | 说明没有培训、付费课或有声书商城，提供用户选文、听读与缓存流程，请平台和备案接入商分别判断。 |
| Cori 离线朗读、Laura 系统发音、原声播放 | 华为要求填写 [AI 功能声明](https://developer.huawei.com/consumer/cn/doc/app/agc-help-release-app-ai-0000002485431261/)。[深度合成规定](https://www.cac.gov.cn/2022-12/11/c_1672221949354811.htm)列有文本转语音，并限定互联网信息服务适用范围。未查到对本项目这种纯端侧播放的明确豁免或认定。 | 把两种 TTS 与原声分开说明，注明无克隆、无用户导出。若适用，核对[标识材料](https://developer.huawei.com/consumer/cn/doc/App/50111-10/)及[相应资质](https://developer.huawei.com/consumer/cn/doc/App/80301/)，准备显式提示、截图和平台要求的备案或安全评估材料。 |

**可直接用于[华为在线提单](https://developer.huawei.com/consumer/cn/support/contactUs/)的描述**

> EchoEcho 是一款免费、无账号的英语自学手机应用。用户可检索 GOV.UK、NIST、美联储、VOA Learning English 和 Wikipedia，阅读、收藏部分正文并缓存配套 MP3。没有用户发稿、付费课程或音频导出。请问以个人开发者身份发布时，适用什么分类和资质？若首版仅提供授权的非时政英语教材、词典及本地听读，要求有何变化？应用仅访问第三方服务，没有自建内容服务器，备案应如何填写？系统 TTS 和随包运行的 Cori 模型分别是否涉及 AI 生成合成声明、标识和证明材料？个人自研应用未办理软著时，版权信息栏接受哪些证明？

## 2. 主体、备案与版权

- [ ] 核实账号实名、发布主体及[分发服务协议](https://developer.huawei.com/consumer/cn/doc/app/hdc-agreement-sign-guide-0000002765328537/)。先在开发者中心查找现有 APP ID，核对 [EchoEcho / com.v.echoecho](../AppScope/app.json5) 与所属团队。包名一经设置不可修改。核实 `vendor: example` 占位值。[创建 HarmonyOS 应用](https://developer.huawei.com/consumer/cn/doc/App/agc-help-create-app-0000002247955506/)
- [ ] 按联网应用准备 APP 备案。当前有在线搜索、释义和文章下载，不能仅凭无自建服务器认定为单机。华为所说的境外应用需要境外主体运营且服务器全在境外。无自建服务器时，先向接入商及属地通信管理局确认办理路径。[华为备案 FAQ](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/appgallery-kit-faq-0003/)
- [ ] 核对主体、应用名和包名。选择鸿蒙平台，按接入商要求提交对应证书公钥和指纹。已有其他平台备案时核对是否要变更增加鸿蒙。取得编号后在应用显著位置展示并链接备案查询系统，在开发者中心完成校验。[华为云特征信息](https://support.huaweicloud.com/usermanual-icp/zh-cn_topic_0000002085120221.html) · [工信部通知第八项](https://nmca.miit.gov.cn/zwgk/zcwj/wjfb/art/2023/art_1e97112f056141ffba534dfe9e822063.html)
- [ ] 区分软著证书与版权材料。华为[资质表](https://developer.huawei.com/consumer/cn/doc/App/80301/)列软著证书为非必选，个人开发者另需承诺函。[版权信息填写说明](https://developer.huawei.com/consumer/cn/doc/App/agc-help-release-app-copyright-0000002278981450/)把大陆手机应用的版权或代理证明列为必填。先确认自研应用可接受的证明，按实际内容追加授权文件。

## 3. 提审前补齐应用和材料

- [ ] **隐私与联系。** [来源与私隐](../entry/src/main/ets/pages/SourcesPage.ets)已有数据流说明。[关于](../entry/src/main/ets/pages/AboutPage.ets)已有版本和许可入口。工程中未找到完整隐私政策、首次显著提示、有效支持邮箱或备案展示。补充运营主体、联系方式、处理目的、保存期限、第三方、删除与撤回方式。建议首次打开显著提示，允许拒绝后继续用本地功能，按需征得同意。对照[上架检查表](https://developer.huawei.com/consumer/cn/doc/App/50170/)和[审核指南第 7、11 节](https://developer.huawei.com/consumer/cn/doc/app/50104/)。
- [ ] **隐私声明与标签。** 提交可访问的隐私政策，符合条件的大陆手机应用可以使用[华为隐私托管](https://developer.huawei.com/consumer/cn/doc/app/agc-help-release-app-privacy-state-0000002278878296/)。按实际处理填写手机隐私标签，按检测结果补权限理由或演示材料。[发布指引](https://developer.huawei.com/consumer/cn/doc/app/agc-help-release-app-guide-0000002287176372/)
- [ ] **核对实际数据流。** [文章搜索](../entry/src/main/ets/pages/SearchPage.ets)进入时可自动加载。词典输入建议与历史保存在本机，选词或提交后会[查询在线释义](../entry/src/main/ets/data/OnlineLookup.ets)。开启参考翻译后，[MyMemory](https://mymemory.translated.net/terms-and-conditions)可能长期保存提交的词。核实系统备份范围，[当前配置](../entry/src/main/resources/base/profile/backup_config.json)允许备份恢复。检查境外请求涉及哪些个人信息，如构成向境外提供个人信息，再核对适用的告知、单独同意等义务。[个人信息保护法第 38、39 条](https://www.samr.gov.cn/zw/zfxxgk/fdzdgknr/bgt/art/2023/art_f374e8245320413181742e6d1baf4366.html)
- [ ] **内容与署名。** 对照[文章来源](./02-sources.md)逐项确认正文、离线保存和音频权限。[VOA 说明](https://learningenglish.voanews.com/p/6861.html)区分原创和通讯社素材，保留署名并排除未授权内容。保留维基词条来源与相应许可，按 [FreeDictionaryAPI.com 的要求](https://freedictionaryapi.com/)在商店详情页一并署名。建议将[请求标识](../entry/src/main/ets/data/Network.ets)中的开发版标记换为真实版本和可联系的项目地址，参考 [Wikimedia 标识规范](https://foundation.wikimedia.org/wiki/Policy:Wikimedia_Foundation_User-Agent_Policy)。
- [ ] **离线语音与开源。** 自有源代码采用 [GPL-3.0-only](../LICENSE)，已有[第三方声明](../entry/src/main/resources/rawfile/THIRD_PARTY_NOTICES.txt)。运行[准备脚本](../tools/prepare_cori.py)后生成的 `entry/src/main/resources/rawfile/cori/MODEL_CARD` 仅明确训练数据许可，需核实这份 INT8 权重的再分发许可。评估 [eSpeak NG 所用 GPLv3](https://raw.githubusercontent.com/csukuangfj/espeak-ng/7251208ee427ef87e94f39d0e99b15d287224ed6/COPYING) 对二进制分发和对应源码的要求。排除签名私钥及本机凭据。[语音构建记录](./08-cori-validation.md#构建与发布)
- [ ] **商店资料。** 确认名称、分类、中文介绍、17 字以内的一句话简介、年龄分级、地区、负责人和审核操作说明。无登录流程时无需测试账号。可用简介「读英文、听朗读、随手查词」。[本地化资料](https://developer.huawei.com/consumer/cn/doc/app/agc-help-release-app-intro-0000002313477961/) · [发布指引](https://developer.huawei.com/consumer/cn/doc/app/agc-help-release-app-guide-0000002287176372/)
- [ ] **图片。** [图标原稿](./brand/echo.png)为 1254 × 1254。建议另导出一张 1024 × 1024 正方形 PNG，控制在 3 MB 内。手机竖图准备 3–10 张 1080 × 1920 的 PNG 或 JPG，每张不超过 5 MB。可选用阅读器、播放器、点击查词、词典与词语本五个场景，使用授权内容及演示数据。[华为手机素材规范](https://developer.huawei.com/consumer/cn/doc/App/agc-help-app-visual-asset-spec-0000002277607976/)

## 4. 正式包与提审顺序

1. 当前工程使用 DevEco Studio 26.0.1.450，开发包 `entry-default-signed.hap` 内的 `debug` 为 `true`。在 DevEco Studio 选择 **Build → Build Hap(s)/APP(s) → Build APP(s)**，核对工程根目录 `build/outputs/default/` 下的 Release `.app`，检查包名、版本号、图标和所有模块的调试标记。[发布准备工作](https://developer.huawei.com/consumer/cn/doc/app/agc-help-release-app-prepare-0000002306311921/)
2. 确认发布签名和 Profile。中国大陆可用 DevEco Studio 26 的 **Build → Upload Product → AppGallery Connect**，上传流程支持云管理证书重签。核实团队和目标应用，再选择适合正式上架的上传用途。不要上传密钥、调试包或业务日志。[发布签名和上传](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/ide-publish-app/) · [软件包管理](https://developer.huawei.com/consumer/cn/doc/app/agc-help-release-app-upload-pkg-0000002277983368/)
3. 正式提交前跑[上架自检](https://developer.huawei.com/consumer/cn/doc/App/50170/)。建议用独立测试环境验证首装、拒绝联网、境内普通网络可用性、断网阅读、查词、历史清空、收藏恢复、原声和朗读切换、锁屏与暂停后释放[后台播放任务](../entry/src/main/ets/playback/BackgroundAudio.ets)。避免为验证正式签名直接卸载个人手机上的开发版。
4. 后台补齐各字段、上传证明、核对审核路径和上架时间，再提交。保留审核意见和最终分发范围。[华为提交入口说明](https://developer.huawei.com/consumer/cn/app/submit)
