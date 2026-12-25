# NOTICE — LovestoryA11y 无障碍补丁

本工程为《恋爱绮谭》系列（Mystery Lover / Mystery Lover 2 / Mystery Lover 2.5）通用无障碍模组 `LovestoryA11y`。
源码、测试与文档由 AI 编程助手（DeepSeek 模型，运行于 DeepSeek Harness）生成和修改；初版工程由 **Gal 无障碍辅助 Demo 快速生成工具（GalA11y Demo）v0.2.92.0** 自动输出，之后合并重构为单一正式工程并实机迭代。项目所有者负责提需求、提供测试环境、决策与验收，不是手写作者。详见根目录 [README](../../README.md) 与 [NOTICE](../../NOTICE.md)。

## 内容边界

本工程只包含代码、配置与接口说明，**不包含**游戏原始资源、剧情台词、图片、音频、字体，也不包含任何从游戏中提取或反编译的数据。运行时读取的是用户本机合法安装的游戏。

## 内嵌的第三方 / 平台代码

| 组件 | 来源 | 许可 | 位置 |
|---|---|---|---|
| 语音桥平台层（Speech/Nvda/Sapi/Zdsr/GlobalKeys/Hotkey/KeyEdge/Repeat；按作定制的 UiNav 不随生成物分发）与 A11yHost 契约层、SpeechGate 等 | GalA11y Demo Framework（A11y Framework） | MIT（Copyright (c) 2026 Nornageste-mh） | `Platform/*.cs` |

内嵌内容的来源指纹（按来源 id 排序后取 SHA-256）：`685099a9874a4b57ada3d5083ad717c8cc5527c2fbb40f9e33d218e70640e981`。

`Platform/UniversalNav.cs` 是平台层遗留文件，已由 csproj 的 `<Compile Remove>` 排除、不参与构建；本模组没有 F2 导航模式、没有定时扫屏。

## 运行时依赖（不随本工程分发）

| 组件 | 许可 | 说明 |
|---|---|---|
| BepInEx 5.4.x（本体） | MIT | 用户自行下载安装；本工程只引用其 DLL 编译，不随附也不修改 BepInEx 本体 |
| UnityDoorstop（BepInEx 5 包内 winhttp.dll） | LGPL-2.1 | 随用户安装的 BepInEx 5 离线包提供；本工程不修改、不重签名 |
| HarmonyX | MIT | 随 BepInEx 5 提供 |
| NVDA Controller Client | LGPL-2.1 | 仅随 GitHub Releases 整合包原样分发；不进入 Git 仓库 |
| Tolk | LGPL-3.0 | 不随附；需要时由用户自行安装 |
| ZDSRAPI（争渡） | 专有 | 不随附；由用户自备并遵守其许可 |
| .NET SDK 8 | MIT | 仅构建期需要 |

## 游戏权利

游戏本体、角色、剧本、美术、音频等权利归原厂商 Never Knows Best 所有。本工程不授予、也不主张任何游戏内容的权利；请合法拥有游戏后再使用本补丁。本项目为非官方第三方工具，与 Never Knows Best 无任何关系，未获其授权或背书。

## 免责与反馈

本工程是辅助工具，按现状提供，不保证对所有文本、所有版本生效。因游戏更新、第三方组件变更或使用方式导致的任何问题，由使用者自行承担。

发现问题时请附**脱敏后的**日志摘要、快照标签（如 `0.1.1.1-EXP-5`）与复现步骤；`BepInEx\LogOutput.log` 可能包含剧情正文与界面文字，公开前请先脱敏。构建与运行说明见根目录 [README](../../README.md)。
