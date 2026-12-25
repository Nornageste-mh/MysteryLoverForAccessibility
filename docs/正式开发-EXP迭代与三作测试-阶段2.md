# 正式开发阶段 2：EXP 版本体系、自动化测试与三作实机回归（2026-12-25）

## 1. 新版本/部署规则（按用户最新要求）

- 从已实测的 `0.1.1.0` 起，新本体版本为四段纯数字 **`0.1.1.1`**；BepInPlugin/Assembly 版本保持纯数字（BepInEx 要求合法 System.Version），不把 `-EXP-N` 写进 DLL 版本。
- 后续每个实验快照在快照层标记 **`0.1.1.1-EXP-N`**；当前已产出 `0.1.1.1-EXP-1`、`0.1.1.1-EXP-2`。N 自动递增，本体仍是 `0.1.1.1`，直到用户确认完成后才在快照层去掉 EXP 标签。
- 快照工具：`tools/exp-snapshot.ps1 -DeployTitles ml1,ml2,ml25 -Note "..."`：校验 csproj/Plugin.Version 一致 → 构建 → 取下一个 EXP 序号 → 写 `snapshots/<version>-EXP-N/{LovestoryA11y.dll,SHA256SUMS.txt,snapshot.json}` → 更新 `snapshots/LATEST.txt` → 部署到指定游戏 `BepInEx\plugins\LovestoryA11y.dll`。不备份/恢复旧部署。
- 旧模组已**直接删除且不备份**：ML1 原 `MysteryLover.A11y.dll` 与旧 GUID 配置、旧 cache/log 已移除；ML2/ML2.5 原先无 BepInEx，已用官方离线 `BepInEx_win_x64_5.4.23.5.zip` 安装装载器。**当前三作均保留新模组部署状态**（同一 EXP-2 DLL 哈希），详细日志=true 的配置保留，测试进程均已结束。未恢复 LocalLow；测试已产生新的游戏日志/自动存档，如用户后续要旧存档可另行处理。
- 上一轮的旧 0.2.55 插件不再恢复到 ML1；本阶段没有做任何恢复原部署的操作。

## 2. 快照与产物

| 快照 | 本体版本 | 大小 | SHA-256 | 状态 |
|---|---|---:|---|---|
| `0.1.1.1-EXP-1` | 0.1.1.1 | 66,560 B | `1220318F09EEC481B61EBAE1EC103A7B17F2FCED3BA9FB74C9799B0A9DE5A978` | 基线快照；ML1 测试 T03 失败（News1 无标签） |
| `0.1.1.1-EXP-2` | 0.1.1.1 | 66,560 B | `D7C760E3E7F9E40EEC1A30FB9FFDD1F61B5BBF8CF08D6B42094E8A2B8EE340B1` | **当前最新部署**（ml1/ml2/ml25 三作同哈希）；ML1/ML2 全 PASS；ML2.5 部分通过、T04 待查 |

- 快照文件：`snapshots/<label>/LovestoryA11y.dll` 等；当前 `dist/formal` 仍是 0.1.1.0 旧版本（仅历史保留），以快照/LATEST 为准更准确。
- EXP-2 变更：`UiFocusAccessibility.CollectVisibleSelectables()` 过滤“没有任何可见/本地化文本的纯图片 Button”。原因：EXP-1 标题 Tour 实测 `News1` 没有 Text/Label，只读“按钮”无辨认价值；过滤后标题 Tour 9/9 有标签（ML1），ML2 9/9、ML2.5 11/11。
- EXP-2 构建日志 `logs/exp-2-build.txt`：dotnet build 0 警告 0 错误。

## 3. 自动化测试 Runner

- `tests/e2e/Invoke-RuntimeSmoke.ps1 -Title ml1|ml2|ml25 -MaxChoiceWaitSeconds N`
- 启动前自动核对：`snapshots/LATEST.txt` 指向的 DLL 哈希 == 对应游戏已部署 DLL 哈希；失败即拒绝测试。
- 输入方式：仅 `PostMessage` 向本次 Steam 启动的游戏窗口发 Tab/Enter/Ctrl/右方向键，不抢前台；通过 `D:\\Steam\\steam.exe -applaunch <AppID>` 启动。
- 等待策略：等待 `[系列] LovestoryA11y 0.1.1.1 已加载`，并轮询到期望挂点数/契约行全部出现后再断言；标题 Tour 每次只发一次 Tab，等 `[界面] 焦点变化` 计数真实增加再发下一次（BepInEx 日志异步刷盘，曾导致测试器误报，已修复）。
- 结果 JSON：`tests/e2e/results/<expLabel>/<title>.json`（只含断言、计数、内部控件名，不含台词/选项文本）；日志 `logs/e2e-<title>-<EXP>.txt`。

### 用例 T01–T09

| ID | 用例 | 断言要点 |
|---|---|---|
| T01 | 加载与挂点 | 已挂载数=期望（ML1/ML2=8，ML2.5=9）；跳过数=期望（1/1/0）；契约填满；错误0 |
| T02 | 标题 Tab 焦点遍历 | 首末焦点均 StartGame 且 ≥2 事件；记录控件序列 |
| T03 | 标题控件标签覆盖率 | 每个控件的播报字数 >2（去掉空“按钮”占位） |
| T04 | Enter 从标题进入正文 | 正文事件计数增加；支持 ML2.5 开场前选项（最多25次自动选首项） |
| T05 | Ctrl 快进到达选项 | 有界自适应 Ctrl/Enter，到达 `[Utage] 选项出现` |
| T06 | 选项播报与聚焦 | `选项出现`≥1、`选项显式导航已限定`≥1、`选项焦点已交给`≥1 |
| T07 | 选项方向键不泄漏、逐项播报 | 焦点变化 +1；控件不含 BackLogButton/StartGame；播报字数>2 |
| T08 | Enter 确认选项并继续正文 | 正文事件再次增加；关闭日志仅诊断（ML2 无该日志但正文已继续，行为通过） |
| T09 | 运行期无错误 | 匹配 `[Error:`/`[A11y错误]`/Exception/Ambiguous match/挂载失败等为0 |

## 4. 实机执行结果

### 4.1 EXP-1（基线） — `logs/e2e-ml1-EXP1-run3.txt`

- ML1：T01 PASS（8 mounted/1 skipped/contract/errors0）；T02 PASS（事件10、Controls: StartGame, LoadGame, Config, Extra, Bilibili, Exit, News1, DLC Story, Weibo, StartGame）；**T03 FAIL：9/10 有标签，唯一 `News1[2]`**；T04–T09 PASS（正文0→1；Ctrl快进到选项755正文/645 Speech；选项事件1/显式导航1/聚焦1；右方向键焦点 `SelectionPhone(Clone)` 719字；正文755→756正文继续；0错误）。这是 EXP-2 过滤未标注按钮的依据。

### 4.2 EXP-2 — `logs/e2e-ml1-EXP2.txt`、`e2e-ml2-EXP2.txt`、`e2e-ml25-EXP2.txt`

- **ML1《不存在的夏天》: T01–T09 全 PASS** — 标题遍历9事件9个标签全有；正文/快进/选项/右方向键/确认/无错误通过；正文事件到756，选项控件 `SelectionPhone(Clone)` 播报12字。
- **ML2《不存在的真相》: T01–T09 全 PASS** — mounted8/skipped1；标题9事件标签9/9（StartGame…NewsToggle）；Ctrl快进56.1s到选项，正文386→387继续；选项控件 `MLSelectionItem(Clone)` 播报17字；0错误。T08 行为通过（正文继续），`选项关闭` 诊断日志在 ML2 为 False（当前选中已为空不打印），已作为测试器诊断信息保留不算失败。
- **ML2.5《不存在的回忆》: T01–T03、T09 PASS；T04 FAIL（未解决）**
  - T01 PASS：mounted9/expected9，skipped0，契约填满，errors0（2.5 专属 `Phone.Note.LoadNote` 挂载成功）。
  - T02 PASS：标题遍历11事件（StartGame, LoadGame, Config, Extra, Exit, DLC, Guanwang, Weibo, Xiaoheihe, Bilibili, StartGame）；T03 PASS：11/11 有标签。
  - **T04 FAIL**：Enter 后 `正文事件 0→0`，连续 `preludeChoices=25`（把上限从6扩到25仍然如此）。日志显示反复出现 `选项显式导航已限定在 N 个游戏按钮内`、`选项焦点已交给游戏自己的 Selectable：共 N 项`（N 在 1/2 间变化）且多次 `选项关闭`，但无正文事件、无异常、无 `[手记]`。尚未抓取这一界面的截图，无法判定是正常的多步开场问卷（需要不同选择）还是模组/TMP选项路径的问题；属于下一 EXP 定向调查项，不把 ML2.5 记为通过。
  - 未覆盖 ML2.5 的 `Phone.Note` 朗读与手机选项真正进入剧情后的路径；也未测试系统对话框/设置/存读档等。

## 5. 自动化测试单元/下一步

- 已建立可重复的 Runner（参数化三作、预检哈希、JSON 断言）和快照/部署脚本；上轮手写一次性脚本已被替代。
- 待补测试单元：系统对话框（标题 Exit 确认/取消）、Config 的 Toggle/Slider 值变化播报、BackLog/存档/画廊/手机笔记、ML2.5 开场界面专项、三作持久运行/异常恢复；纯函数单测（标签提取规则、快照命名递增）尚可进一步拆分。
- 版本继续按 EXP 规则：下一轮应先调查 ML2.5 开场交互，再产出 `0.1.1.1-EXP-3`；不要把本次未通过的 ML2.5 T04 隐藏。
