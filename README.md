# MysteryLoverForAccessibility

本仓库是**专门针对 Steam 游戏《恋爱绮谭》系列（Mystery Lover）三作**的屏幕阅读器辅助模组（游戏内 BepInEx 插件，通过 Tolk / NVDA Controller Client / 争渡读屏（ZDSRAPI）/ SAPI 朗读）。一份 `LovestoryA11y.dll` 同时适用于三作。

> ## 🎮 关于本作
>
> | | 第一作 | 第二作 | 第三作（解谜篇） |
> |---|---|---|---|
> | 中文名 | **恋爱绮谭~不存在的夏天~** | **恋爱绮谭 不存在的真相** | **恋爱绮谭 不存在的回忆** |
> | 英文名 | Mystery Lover | Mystery Lover 2 | Mystery Lover 2.5 |
> | 开发 / 发行 | **Never Knows Best** | **Never Knows Best** | **Never Knows Best** |
> | Steam | [AppID 1345740](https://store.steampowered.com/app/1345740/) | [AppID 1777430](https://store.steampowered.com/app/1777430/) | [AppID 2981450](https://store.steampowered.com/app/2981450/) |
> | 发售 | 2020-10-31 | 2022-10-28 | 2025-08-26 |
>
> **这个模组是玩家自制的第三方工具，与 Never Knows Best 没有任何关系，也没有得到他们的授权或背书。** 三作的著作权归 Never Knows Best 所有，本仓库只发布自己的补丁代码与文档，不含任何游戏资源。

> ## 致 Never Knows Best
>
> 我们欠你们一句道歉。
>
> 做这个模组的过程中，我们反编译了游戏的 `Assembly-CSharp.dll`，用 UnityPy 只读检查了三作 `level0` 的场景 / 预制体元数据，并在实机测试中接触了运行日志与界面文字 —— **这些都没有事先问过你们。**
>
> 技术上这是绕不开的一步：这三作是 Unity Mono + Utage（宴），菜单有 uGUI 焦点设施却没有初始选中项，选项按钮的 Navigation 又是 Automatic；不先核实控件、文本字段和可挂钩的方法签名，就既不知道从哪朗读，也不知道怎么让键盘走到按钮上。但**“必要”不等于“可以不打招呼”**。我们做这件事的出发点不是不尊重这部作品，恰恰相反 —— 是因为觉得它值得被更多人玩到，才想让读屏玩家也能走完一遍。
>
> 已经做的补救：
>
> - 反编译产物、提取文本与原始游戏日志**从未进入本仓库**（只在本机临时分析区 / 游戏目录，已被 `.gitignore` 规则排除，也不随任何交付物分发）
> - 仓库与文档**不含任何游戏资源或剧情台词**，只有我们自己的补丁代码、测试脚本与说明
> - 发给玩家的文档里没有剧情内容，也没有泄露结局相关的信息
> - **如果你们认为任何部分不妥，请联系我们 —— 我们会立刻调整，或者整体下架**
>
> 也请读到这里、并且用得上这个模组的玩家：
> **它让你能玩上这款游戏，不是让你不必买这款游戏。请去买一份正版。**
> 这部作品是 Never Knows Best 的。

> ## ⚠️ 郑重警告（请务必阅读）
>
> - **本项目是 Vibe coding 产物（AI 生成）**：源码、测试脚本、测试用例与文档由 AI 编程助手（DeepSeek 模型，运行于 DeepSeek Harness）生成和修改；**项目所有者（GitHub: Nornageste-mh）是提需求、提供测试环境、做决策与验收的人，不是这些代码与文档的手写作者。** 初版工程还使用了自动化 Demo 输出程序（GalA11yForge v0.2.92.0）自动生成，详见下文「自动化生成说明」。
> - **本项目非官方**，与开发兼发行 **Never Knows Best** 没有任何关系，未获其授权或背书。
> - **请务必支持正版：本辅助仅面向已在 Steam 购买《恋爱绮谭》三作的玩家。** 强烈要求每一位使用者通过 Steam 购买正版游戏。我们坚决反对任何形式的盗版、破解、未授权传播；请勿将本工具用于协助获取或游玩盗版副本。**这个补丁是让你能玩上这款游戏，不是让你不必买它** —— Never Knows Best 的劳动成果值得被正当地支持。
> - 本项目**不保证可用、不保证稳定**，代码可能存在各种问题（兼容性、稳定性、安全性等），**无任何维护承诺**。使用风险自负，仅供个人学习/研究参考，请勿用于商业或分发牟利。
> - 当前最新只是**实验快照 `0.1.1.1-EXP-5`**，只覆盖了下文列出的路径，**尚未完成全部界面的无障碍覆盖**，请不要把它当作完整成品。
> - **建议在完全理解代码的前提下再使用**，自行承担一切后果。
> - 本仓库**不包含任何游戏资源**，只发布运行时补丁代码、测试脚本与文档。
> - **如您是 Never Knows Best 的成员，或本作的版权方，认为本仓库有任何不妥，请联系我们，我们会立即配合调整或移除。**

---

## 自动化生成说明（AI 与自动化 Demo 输出程序）

这一节把「谁做了什么」说清楚，不把 AI 的产出记到任何人名下：

1. **自动化 Demo 输出程序**：初版工程不是从零手写的。项目使用 **Gal 无障碍辅助 Demo 快速生成工具（GalA11yForge / GalA11y Demo）v0.2.92.0**，对三作分别执行 `detect → analyze → plan → generate → build`，自动输出三份初始 Demo 工程（`Plugin.cs`、钩子计划、平台层与构建脚本）。该工具本身也是 Vibe coding 产物。工具仓库：<https://github.com/Nornageste-mh/GalA11yForge>。三份初始 Demo 及其生成工作区不随本仓库分发。
2. **AI 编程助手**：把三份 Demo 合并重构为三作共用的单一正式工程、编写 `Utage/` 事件入口与选项 / 菜单焦点逻辑、编写 `tools/` 与 `tests/e2e/` 自动化测试、以及 EXP-1 → EXP-5 的定位与修复（包括本 README 与全部公开文档）**全部由 AI 编程助手（DeepSeek 模型，运行于 DeepSeek Harness）完成**。构建、静态契约检查、实机自动化测试也是 AI 运行并整理的。
3. **项目所有者（GitHub: Nornageste-mh）**：提出每轮需求与验收标准，提供三作正版游戏与测试环境，做方案取舍并确认结果。项目所有者**没有手写**这些代码与文档，不应被描述为手写作者。
4. `Platform/` 里的语音 / 宿主平台层取自 GalA11y Demo Framework（A11y Framework，MIT），按三作命名空间调整后嵌入本工程，来源与许可见 [`src/LovestoryA11y/NOTICE.md`](src/LovestoryA11y/NOTICE.md) 与 [`NOTICE.md`](NOTICE.md)。

自动化测试由 AI 编写并运行（后台 `PostMessage` + 日志断言），**不是人工听音验收**；详见「当前状态」。

---

## 说明

本辅助的作用：让使用读屏软件的玩家，也能基本正常地游玩《恋爱绮谭》三作。它只通过游戏自己的事件与 uGUI 选中态工作，不修改游戏文件，不合成鼠标 / 键盘输入。

- 朗读**剧情正文**：接游戏当前页文本，优先 `TextData.NoneMetaString`，空则回退 `OriginalText`；清掉富文本标记后按「说话人：正文」播报
- 朗读**选项**并让游戏自己的选项按钮接管键盘：整组播报「共有 N 个选项。1：…」；焦点交给第一个可交互选项；方向键在选项间循环、逐项播报；`Enter` 走游戏原生 `Button.onClick → Select(item.Data)`
- **系统对话框**：1 / 2 / 3 按钮三类重载都挂接；读取最终正文 + 全部按钮文字，一次操作只播一遍；2 按钮退出确认已实机验证
- **菜单 / 设置键盘入口**：`Tab` / `Shift+Tab` 走到当前可见且可交互的控件（按钮、开关、滑条等）；焦点变化时播报可见标签和角色（如「开关，已开启」「滑块，100%」）；方向键与 `Enter` 走游戏原生 uGUI 导航
- **开关 / 滑条值变化播报**：值真的变了就补报新状态；`声音` 页的纯图片 / 模板标签按实机可见中文映射（全局音量、语音音量、音效音量、BGM 音量、角色音量、静音、显示 / 声音页签，以及退出游戏 / 游戏标题 / 返回 / 恢复默认设置）
- **2.5 手机笔记**：挂了 `Phone.Note.LoadNote` 挂点（读取日期 + 正文），挂载成功，**但尚未实机进入笔记界面验证**
- **重读**：`=` 重读上一段（可在配置改成其它键或留空）
- **语音后端按可用性自动挑**：Tolk → NVDA → 争渡读屏（ZDSR）→ SAPI；也可在配置 `[语音] 后端` 指定。**本仓库不捆绑任何语音库**；SAPI 为 Windows 自带，中文朗读需要系统装有中文语音
- 没有 F2 导航模式、没有定时扫屏、没有补丁自绘 UI、没有数字键直选、没有 `F9` 后端热切换；除 `Tab` / `Shift+Tab` 与重读键之外，不改动游戏原本的键位与操作路径

---

## 当前状态（如实）

- 版本：本体 **0.1.1.1**；最新实验快照 **0.1.1.1-EXP-5**（2026-12-25）。`-EXP-N` 只用于快照标签，DLL 内部版本与 `BepInPlugin` 版本始终是 `0.1.1.1`；在项目所有者确认完成之前不会去掉 EXP 标签。快照 DLL 不进入版本库。
- 发布：GitHub 预发布 **`v0.1.1.1-EXP-5`** 提供整合包 `MysteryLoverForAccessibility-v0.1.1.1-EXP-5.zip`（992,519 B；SHA-256 `765427140F7EFA922B45FADD77895AA6E42BB363F963A4E1928B9E9E4EE1A6E6`；37 个文件）。**只有这一个 zip 资产，没有安装程序，也没有安装脚本**；内容与安装见下文「安装」。
- 三作实机自动化测试（后台 `PostMessage` 发送窗口消息 + 读取 BepInEx 日志断言，**不是人耳听音**）：

| 套件 | 覆盖 | ML1 | ML2 | ML2.5 |
|---|---|---:|---:|---:|
| Smoke T01–T09 | 加载 / 挂点 / 标题遍历 / 进入正文 / 快进 / 选项 / 方向键 / 确认 / 无错误 | 9/9 | 9/9 | 10/10（多 T04b 协议按钮标签） |
| Config C01–C11 | 打开设置、Toggle / Slider 标签与值变化、恢复原值、无错误 | 11/11 | 11/11 | 11/11 |
| Dialog D01–D07 | 退出确认只播一次完整、Esc 取消、之后仍可 Tab | 7/7 | 7/7 | 7/7 |
| **合计** | | **27** | **27** | **28** |

  **合计 82 条断言 PASS，0 FAIL。** 结构化结果见 [`tests/e2e/results/0.1.1.1-EXP-5/`](tests/e2e/results/0.1.1.1-EXP-5/)，逐项记录见 [`docs/正式开发-阶段3-EXP3至EXP5.md`](docs/正式开发-阶段3-EXP3至EXP5.md)。
- 测试环境：Steam 正版三作 + BepInEx 5.4.23.5；语音后端实机只确认到 **SAPI 回退** 的调用日志（未做录音、未人耳听音；NVDA / Tolk / 争渡直连未在本作实测）。
- **仍是实验版本**：只覆盖了上表路径；下方「已知问题」列出的界面与功能尚未完成或未验证。

---

## 安装（仅限正版玩家）

**最快的装法**：到 [Releases](https://github.com/Nornageste-mh/MysteryLoverForAccessibility/releases) 下载整合包 `MysteryLoverForAccessibility-v0.1.1.1-EXP-5.zip`（预发布），解压后把里面的东西**整体**拷进游戏根目录（有游戏 exe 的那一层，例如 `Steam\steamapps\common\Mystery Lover`）。zip 内容 = 官方 BepInEx 5.4.23.5（win x64）运行时 + `BepInEx\plugins\LovestoryA11y.dll` + `nvdaControllerClient.dll`（NVDA 可选客户端）+ `安装说明.txt` + `licenses\`（第三方组件许可，**别删**）。**三作各自解压一份**（同一个 DLL 通用于三作）。压缩包内没有任何安装程序或安装脚本——解压复制即可。

> 仓库本身只发布源码，不随 Git 提交 DLL、BepInEx 或其它二进制（`.gitignore` 排除，提交闸门也禁止）；整合包只作为 GitHub Releases 资产提供。想自己编译的看「构建」。

也可自己编译后手动安装：

1. 为每作安装 **BepInEx 5.4.23.5（win x64）**：从 [BepInEx Releases v5.4.23.5](https://github.com/BepInEx/BepInEx/releases/tag/v5.4.23.5) 下载 `BepInEx_win_x64_5.4.23.5.zip`，解压到该作的游戏根目录。三作各自一份，不要混用目录。
2. 把编译出的 `LovestoryA11y.dll` 复制到**每一作**的 `BepInEx\plugins\`：
   - `...\Mystery Lover\BepInEx\plugins\LovestoryA11y.dll`
   - `...\Mystery Lover 2\BepInEx\plugins\LovestoryA11y.dll`
   - `...\Mystery Lover 2.5\BepInEx\plugins\LovestoryA11y.dll`
3. 从 **Steam** 启动游戏（直接启动 exe 可能被 Steam 上下文退出）。启动后游戏目录下会出现 `BepInEx\LogOutput.log`，其中有 `[系列] LovestoryA11y 0.1.1.1 已加载；事件挂点=10`（ML2.5 为 11）。

补丁由 BepInEx 在运行时挂载，**不修改任何游戏文件**。如果已经装过别的 BepInEx 模组：不要覆盖对方已有的 `winhttp.dll` / `BepInEx\core\`；只需要放入 `LovestoryA11y.dll`（需要 NVDA 直连时再放 `nvdaControllerClient.dll`）即可。详见整合包内的 `安装说明.txt`。

- 配置文件位于 `BepInEx\config\c3f6a2d1-7b4e-4c8a-9d5f-1e2b3a4c6d81.cfg`（首次启动后生成，见下文「配置项」）。
- **卸载**：删掉 `BepInEx\plugins\LovestoryA11y.dll` 即可让模组失效；连同 `BepInEx\` 一并删除则彻底还原。存档在游戏自己的本地目录，不受影响。

---

## 主要快捷键

| 快捷键 | 功能 |
|---|---|
| `Tab` / `Shift+Tab` | 把焦点移到下一个 / 上一个可见且可交互的控件（选项等待中或文本输入框聚焦时不抢） |
| `↑` `↓` `←` `→` | 游戏原生 uGUI 导航：选项之间循环（并逐项播报）；按钮之间移动；滑块上 `←` / `→` 调值 |
| `Enter`（含小键盘回车） | 激活当前焦点控件；剧情中推进对白 |
| `=` | 重读上一段（`快捷键/重读`，可改键或留空禁用） |
| `Esc` | 关闭 / 取消当前对话框或返回上层（游戏原生） |
| `Ctrl` | 快进（游戏原生） |

### 配置项

配置文件：`BepInEx\config\c3f6a2d1-7b4e-4c8a-9d5f-1e2b3a4c6d81.cfg`（首次启动后生成）。

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `[语音] 后端` | `auto` | `auto` 按 Tolk → NVDA → 争渡 → SAPI 选第一个可用；亦可填 `tolk` / `nvda` / `zdsr` / `sapi` 固定后端（排查用） |
| `[快捷键] 重读` | `=` | 重读上一段文本；留空禁用；支持 `修饰键+主键` 写法 |
| `[诊断] 详细日志` | `false` | 增加挂点 / 字数 / 选项数量等诊断计数；**不是**“关闭后日志就不含正文”的开关 |

- 其余 `[朗读]`、`[确认]` 等项是平台层保留设置，本模组不依赖它们，可保持默认。
- **日志隐私**：`BepInEx\LogOutput.log` 会记录 `[Speech]` / `[朗读]` 的朗读文本（包含剧情正文、选项、界面文字）。要公开提交问题日志时请先脱敏，或只保留计数 / 诊断摘要。

---

## 已知问题 / 注意事项

- **实验版本，未完成全部无障碍覆盖**：当前自动化覆盖见上表；本项目不是完整成品，也没有维护承诺。
- **人耳听音未验收**：所有实机结论来自后台窗口消息 + 日志断言；未录音、未人工听 SAPI / NVDA 输出，只实机确认到 SAPI 回退的调用。后台输入也不是真实前台键盘 / 手柄 / 输入法环境。
- **标题等界面仍会读到日语默认标签**：部分按钮的可见文字是图片，模组回退读取 inactive `Label` 的本地化文本，可能是 `はじめから` / `ロード` / `コンフィグ` 等默认日语，而不是画面可见的英 / 中双语。已按实机可见中文映射的只有 `声音` 设置页部分标签与协议翻页按钮等。
- **设置只验证了很少的控件**：Display 页（`SliderContainer-AutoBrPageRead` / `MessageSpeed` / `MessageWindowTransparency` / `Progress` 等）尚未映射与实测；其余角色静音 / 滑条标签虽写入了映射但未逐项实听；恢复默认 / 返回 / 游戏标题 / 退出游戏在设置内的动作、页签切换未测。
- **未测界面 / 路径**：标题的 Load / Extra / Gallery / Download 实际内容；游戏内 Save / Load / Backlog / Auto / Skip / Phone 等底栏；ML2.5 手机笔记（挂点已挂上但未进入验证）、TMP 选项后续页面；3 按钮系统对话框（只实机触发了 2 按钮退出确认）；1 按钮对话框；文件 / 姓名输入框；Backlog 朗读、画廊 CG 描述等。
- **ML2.5 的《用户协议》只有按钮可读**：开场 13 页协议正文是视觉文本，当前不抓取、不朗读；按钮可键盘操作（单按钮「下一页」、双按钮「上一页 / 下一页」）。尚未确认其它动态文本（新闻、Live、Tip、手机消息等）是否有同类缺口。
- **选项 / 菜单导航的边界**：选项期间方向键已被显式限定在选项按钮内；打开选项前若游戏自己已有焦点则模组不抢；普通菜单的方向键移动取决于游戏自身 uGUI Navigation 配置，未逐界面验证。`Shift+Tab` 反向遍历、重读键 `=` 尚未纳入当前自动化断言。
- **标签来源**：优先可见 `UI.Text` / `TMP_Text`，没有时回退 inactive 的 `Label`；不会把内部控件名读给用户。纯图片且无任何文本标签的 `Button` 在 Tab 遍历时被跳过（如标题的社交 / 新闻图标），用户无法通过 Tab 发现它们。
- **不朗读的内容**：没有 TTS 文本的其它界面、CG / 视频口述影像、背景音乐 / 音效说明等均未做。
- **语音后端**：依赖 Tolk / NVDA / 争渡 / SAPI；本仓库不捆绑，中文需要系统有中文语音。Tolk、NVDA、争渡直连尚未在本作实机验证；本模组没有 `F9` 后端热切换。
- **游戏更新后可能失效**：挂点按方法名 + 签名解析、运行时按游戏对象核对；游戏更新后可能不再匹配。
- **日志隐私**：`LogOutput.log` 会写出朗读文本；公开前先脱敏（见上）。

---

## 构建

### 环境

- Windows x64；.NET SDK 8（已验证 8.0.x）与 `dotnet` 命令
- 本机已安装三作中的任意一作（编译时引用其 Unity 程序集；默认取《不存在的真相》的 `Managed` 目录）
- 一份 BepInEx 5.4.x 的 `core` 目录（安装 BepInEx 后位于 `BepInEx\core`）
- 仓库不放游戏资源；编译只读取本机已安装游戏与 BepInEx 的 DLL 作为引用（`<Private>false</Private>`），不会把它们复制进输出

### 命令

```powershell
dotnet build src\LovestoryA11y\LovestoryA11y.csproj -c Release -o build\rel `
  -p:GameDir="D:\Steam\steamapps\common\Mystery Lover 2" `
  -p:BepInExDir="D:\Steam\steamapps\common\Mystery Lover\BepInEx\core"
# 产物：build\rel\LovestoryA11y.dll
```

- `GameDir` 指向**已安装的《不存在的真相》**，`ManagedDir` 默认为 `$(GameDir)\MysteryLover2_Data\Managed`。若换用其它作或不同盘符，请传入对应 `-p:GameDir=...`（必要时同时传 `-p:ManagedDir=...`）与 `-p:BepInExDir=...`。
- 构建需要本机正版游戏的程序集，但源码本身不含任何游戏内容；预期 0 警告 / 0 错误。

### 目录结构

```
.
├─ README.md / LICENSE / NOTICE.md / CHANGELOG.md
├─ docs/                         里程碑、实机记录、合规审查、文档索引
├─ src/LovestoryA11y/
│  ├─ Plugin.cs                  BepInEx 入口、配置、重读键
│  ├─ Utage/                     Utage 事件挂点、选项焦点、uGUI 焦点与标签
│  ├─ Platform/                  语音 / 朗读平台层（GalA11y Demo Framework，MIT）
│  └─ NOTICE.md                  平台层来源说明与指纹
├─ packaging/                    整合包内的 安装说明.txt 与 THIRD-PARTY-NOTICES.txt（源文件）
├─ tests/e2e/                    实机自动化脚本 + results/ 结构化结果
├─ tools/
│  ├─ ContractCheck/             静态契约检查（Mono.Cecil）
│  ├─ check-staged.ps1           提交闸门（禁版权内容 / 二进制、.ps1 BOM）
│  ├─ exp-snapshot.ps1           实验快照与部署脚本（维护者本机）
│  └─ inspect_ui_focus.py        UnityPy 只读场景元数据取证
└─ （以下不入库，见 .gitignore）
   build/、bin/、obj/、dist/、snapshots/、logs/、ws/、tuning/
   反编译 / 提取的临时分析区与原始游戏日志
```

### 模组做了什么

| 功能 | 挂载点 | 三作情况 |
|---|---|---|
| 朗读剧情正文 | `Utage.AdvMessageWindow.PageTextChange(AdvPage)` | 三作 |
| 朗读选项列表 | `Utage.AdvSelectionManager.TryStartWaitInputIfShowing()` | 三作 |
| 选项焦点与显式导航 | `Utage.AdvUguiSelectionManager.OnBeginWaitInput` / `OnClear` | 三作 |
| 系统对话框 | `Utage.SystemUiDialog{1,2,3}Button.Open(...)` | 三作（实机只触发 2 按钮退出确认） |
| 手机笔记 | `MysteryLover.Phone.Note.LoadNote(NoteInfo)` | 仅 2.5 |
| 焦点变化播报 | `UnityEngine.EventSystems.EventSystem.SetSelectedGameObject(GameObject, BaseEventData)` | 三作 |
| 开关 / 滑条值变化播报 | `UnityEngine.UI.Toggle.Set(bool, bool)`、`UnityEngine.UI.Slider.Set(float, bool)` | 三作 |

期望挂载数：ML1 / ML2 各 10（跳过 2.5 专属的手机笔记 1 个），ML2.5 为 11；三作均 0 异常。

### 几条踩过的坑（改之前请先读）

- **选项的 Automatic 导航会泄漏到主界面按钮**：游戏选项按钮的 `Navigation.Mode=Automatic`，实机观测到右方向键会从最后一个选项跳到 `BackLogButton`。现在在选项等待时对选项按钮设置 `Explicit` 导航环（上 / 左 = 上一项，下 / 右 = 下一项，循环），并在 `OnClear` 时释放；不要改成“新建焦点表 + 合成按键”。
- **系统对话框 2 / 3 按钮继承 1 按钮**：`SystemUiDialog2Button.Open` 会调基类 `1Button.Open`，`3Button.Open` 又会调 `2Button.Open`；三个 Postfix 都会触发，直接播会先听到半份、再补一段。现在用调用栈（`IsInvokedByDerivedDialog`）只让最派生类播完整的一次；不要删基类挂点（1 按钮对话框还需要它）。
- **Selections 为空不等于没有选项 UI**：ML2.5 开场的《用户协议》按钮复用 `AdvUguiSelectionManager.Items`，但 `AdvSelectionManager.Selections` 是空的；原实现无条件 `SuppressNextAnnouncement()` 会让第一页完全静音。现在只有 `Selections` 非空（真实剧情选项）才抑制首焦点播报。
- **纯图片按钮没有标签**：`News1` 等没有可见 / 本地化文本，只读“按钮”没有意义，Tab 遍历时已过滤；但部分标题按钮只能回退 inactive `Label` 的默认日语文本（见已知问题）。不要用 GameObject 内部名冒充标签。
- **标题 / 设置里“模板标签”会读错**：`Slider-Volume` 的隐藏模板 Label 读作「全体」，不能区分 Master / Voice / Se / 角色音量；所以按父容器名 + 实机截图可见文字做了 `ResolveVerifiedContextLabel` 映射。新增映射必须有实机可见文字依据，不要猜。
- **开关 / 滑条必须在值变化时播**：值改变不会触发 `SetSelectedGameObject`；现在挂 `Toggle.Set` / `Slider.Set` 的 Postfix，且只在控件当前是焦点时播，初始化 / 批量加载时不出声。
- **不要把详细日志当成“不含正文”**：`LogOutput.log` 里有 `[Speech]` 朗读文本；公开前必须脱敏。
- **PowerShell 脚本要 UTF-8 BOM**：Windows PowerShell 5.1 会按 GBK 读无 BOM 的中文脚本；提交闸门 `tools/check-staged.ps1` 会拦。实机测试用后台 `PostMessage`，不抢前台；游戏用 `steam.exe -applaunch` 启动，直接 exe 可能被 Steam 上下文退出。

---

## 测试与复现

- `tests/e2e/Invoke-RuntimeSmoke.ps1`、`Invoke-ConfigTests.ps1`、`Invoke-DialogTests.ps1` 是**项目所有者本机环境**的实机回归脚本，硬编码了 `D:\Steam\...`、`D:\dotnet\dotnet.exe` 等路径；公开保留仅供审阅，换机器需自行改路径。运行方式见 [`docs/正式开发-阶段3-EXP3至EXP5.md`](docs/正式开发-阶段3-EXP3至EXP5.md) 第 7 节。
- 脚本会先校验当前部署的 DLL 哈希与快照一致，再通过 Steam 启动游戏、只发后台窗口消息、断言 BepInEx 日志计数与事件；结果 JSON 只保存计数、内部控件名与界面提示（如退出确认、音量标签），不含剧情台词。
- `tools/ContractCheck`（Mono.Cecil）静态核对三作 `Assembly-CSharp.dll` 的挂点与反射成员，以及 `UnityEngine.UI.dll` / `Unity.TextMeshPro.dll` 的 UI API；例如：

```powershell
# 三作原始 Assembly-CSharp.dll（本机已安装的游戏）
dotnet run --project tools\ContractCheck -c Release -- `
  "ml1=<...>\MysteryLover_Data\Managed\Assembly-CSharp.dll" `
  "ml2=<...>\MysteryLover2_Data\Managed\Assembly-CSharp.dll" `
  "ml25=<...>\MysteryLover2.5_Data\Managed\Assembly-CSharp.dll"
```

- 这些测试是**自动化日志断言**，不是人工听音验收；覆盖边界见「当前状态」与「已知问题」。

## 如何复现分析

- 场景取证：`tools/inspect_ui_focus.py`（需 `UnityPy`，MIT）只读三作 `level0` 的 EventSystem / InputModule / Selectable / Button Navigation 等序列化字段，不导出美术、音频或文本。
- 反编译（`ilspycmd`）与文本提取只在本机临时分析区进行，**产物不入库**。本仓库不提供提取剧本或游戏资源的步骤，也不包含任何此类产物。

---

## 合规说明

- 在绝大部分国家和地区，为自己使用而修改你**合法拥有**的软件通常是允许的；但把**修改后的软件提供给第三方**，以及**绕过技术保护措施**，在绝大部分国家和地区都是**不被允许的**。各国规定不尽相同，请以你所在地的法律为准。
- 本模组因此**不包含任何游戏资源**，只发布补丁代码、测试脚本与文档；不提供游戏本体、不含任何游戏资源。
- 模组不绕过任何技术保护措施，不修改、不替换、不再分发游戏文件；BepInEx 由用户从官方渠道自行获取，本仓库不捆绑。
- 公开仓库不含反编译代码、提取文本 / 资源、原始游戏日志、构建产物与个人凭据；测试结果仅含脱敏计数与界面 / 控件提示。
- 首次公开前的审查记录见 [`docs/公开仓库合规审查-2026-12-25.md`](docs/公开仓库合规审查-2026-12-25.md)；提交闸门为 [`tools/check-staged.ps1`](tools/check-staged.ps1)。

---

## 许可

补丁代码、测试脚本与文档采用 [MIT 许可](LICENSE) 发布，附加的署名要求与免责条款见 [NOTICE.md](NOTICE.md)。

- **可自由使用、修改、再分发**（含商用），但须标注出处 —— 本仓库地址与项目所有者 Nornageste-mh；若你做了修改，须注明「已修改」，不得让人误以为修改版出自原作者。
- **本项目为非官方第三方工具**：与游戏开发商、发行商 Never Knows Best 无任何关系，未获其授权或背书。游戏著作权归他们所有，本仓库只发布补丁代码、测试与文档，不含任何游戏资源。
- **按「现状」提供，不承担任何责任**：因使用本软件导致的游戏存档损坏、游戏崩溃、账号受限、或与游戏厂商及任何第三方产生的争议与索赔，作者与贡献者均不负责。是否使用请自行判断并自担风险。

第三方组件：BepInEx 5.4.23.5 与 HarmonyX / Mono.Cecil / MonoMod（MIT）、UnityDoorstop（LGPL-2.1）、NVDA Controller Client（LGPL-2.1，仅随 Releases 整合包原样分发）、UnityPy（MIT，仅分析脚本使用）、Tolk（LGPL-3.0，不随附）、争渡 ZDSRAPI（专有，不随附）、.NET SDK 8（MIT，仅构建期）—— 详见 [NOTICE.md](NOTICE.md)。

> 说明：BepInEx 5 是 **MIT**；BepInEx 6 才是 LGPL-2.1。Git 仓库内容不含任何第三方二进制；Releases 整合包仅原样随附 BepInEx 5.4.23.5 运行时与 NVDA Controller Client 等组件，许可全文随包放在 `licenses\`。
