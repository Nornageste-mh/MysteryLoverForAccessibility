# 更新日志 / Changelog

> 本项目由 AI 编程助手（DeepSeek 模型，运行于 DeepSeek Harness）开发与文档化：源码、测试脚本、测试用例与文档均由 AI 生成和修改；项目所有者（GitHub: Nornageste-mh）负责提需求、提供测试环境、决策与验收，不是手写作者。初版工程来自自动化 Demo 输出程序 **GalA11yForge v0.2.92.0** 生成的 Demo。详见 [README.md](README.md) 的「自动化生成说明」。

版本规则：DLL 内与 `BepInPlugin` 的版本始终是四段数字；每个实验快照只在快照标签 / 文件名上追加 `-EXP-N`（N 递增，不写进 DLL）。在项目所有者确认完成之前，快照保留 EXP 标签。

## 0.1.1.1-EXP-5 发布包（2026-12-25）

- GitHub 预发布 **`v0.1.1.1-EXP-5`**，唯一资产 `MysteryLoverForAccessibility-v0.1.1.1-EXP-5.zip`（992,519 B；SHA-256 `765427140F7EFA922B45FADD77895AA6E42BB363F963A4E1928B9E9E4EE1A6E6`；37 个文件）。
- 内容：官方 BepInEx 5.4.23.5（win x64，未修改）+ `BepInEx\plugins\LovestoryA11y.dll`（EXP-5 快照，SHA-256 `9C9FC53700D1E3F197CECF7A6F4F255DA45DE4236F8CE91195821EEEC3690032`）+ `nvdaControllerClient.dll`（NVDA Controller Client，LGPL-2.1，未修改；包根与 `BepInEx\plugins\` 各一份）+ `安装说明.txt` + `licenses\`（11 个许可 / 声明文件）。
- **不包含安装程序或安装脚本**，只有压缩包；不含游戏本体、游戏资源或剧情文本。
- 发布包内 `安装说明.txt` 与 `licenses\THIRD-PARTY-NOTICES.txt` 的源文件位于 `packaging/`。

## 0.1.1.1-EXP-5（2026-12-25）

**主题：系统对话框继承链去重**

- 修复 2 / 3 按钮系统对话框重复播报：`SystemUiDialog2Button.Open` 调用基类 `1Button.Open`、`3Button.Open` 调用 `2Button.Open`，此前一次操作会先播半份再补一段。现在用调用栈只让最派生类的 Postfix 播完整正文 + 全部按钮一次（`UtagePatches.IsInvokedByDerivedDialog`）。
- 新增 `tests/e2e/Invoke-DialogTests.ps1`（D01–D07）：打开退出确认、仅一条完整播报、Esc 取消且进程存活、取消后仍可 Tab。
- 最终回归：Smoke 9/9、9/9、10/10；Config 11/11 ×3；Dialog 7/7 ×3 → **82 条断言 PASS / 0 FAIL**。

## 0.1.1.1-EXP-4（2026-12-25）

**主题：设置界面值变化播报 + 标签映射**

- 新增挂点 `UnityEngine.UI.Toggle.Set(bool, bool)`、`UnityEngine.UI.Slider.Set(float, bool)`（期望挂载 ML1 / ML2 10、ML2.5 11）；仅在控件当前获得焦点时播报新值。
- 滑条播报带上 `normalizedValue` 百分比（如「全局音量，滑块，100%」）；开关播报「…，开关，已开启 / 已关闭」。
- 新增 `ResolveVerifiedContextLabel`：按父容器映射「声音」页的全局音量 / 语音音量 / 音效音量 / BGM 音量 / 角色音量与静音、显示 / 声音页签、退出游戏 / 游戏标题 / 返回 / 恢复默认设置（依据实机截图可见中文）。
- 新增 `tests/e2e/Invoke-ConfigTests.ps1`（C01–C11）；三作 Config 11/11 PASS，三作 Smoke 全 PASS。

## 0.1.1.1-EXP-3（2026-12-25）

**主题：ML2.5 开场《用户协议》按钮面板可读**

- 定位 ML2.5 开始游戏前的 13 页《用户协议》：按钮是 `YHXY_UP(Clone)` / `YHXY_DOWN(Clone)` 纯图片克隆，`Selections` 为空；原逻辑无条件抑制首次焦点播报导致无声。
- `ChoiceFocus.FocusFirst`：仅当 `Selections` 非空（正常剧情选项）才 `SuppressNextAnnouncement`；空 `Selections` 的按钮面板由 `SetSelectedGameObject` 正常播报。
- `VerifiedControlLabels` 增加 `YHXY_UP→上一页`、`YHXY_DOWN→下一页`；Smoke Runner 支持协议页循环（T04b）。
- 三作 Smoke PASS（ML2.5 10/10，其余 9/9）。

## 0.1.1.1-EXP-2（2026-12-25）

**主题：过滤无标签的纯图片按钮**

- `CollectVisibleSelectables` 跳过没有任何可见 / 本地化文本的 `Button`（ML1 的 `News1` 只读「按钮」）。
- 结果：ML1、ML2 Smoke 全 PASS；ML2.5 T04 尚未通过（EXP-3 定位为协议面板流程，并非模组断言失败）。

## 0.1.1.1-EXP-1（2026-12-25）

**主题：三作统一基线**

- ML1 首轮后台真实进程 Smoke：T01–T09 中 T03 FAIL（标题 Tour 的 `News1` 无标签）；T02、T04–T09 PASS。
- 确认 T04 从标题进入正文、Ctrl 快进至选项、选项显式导航与右方向键播报、`Enter` 确认继续正文、0 异常。

## 0.1.1.1（2026-12-25）

- 进入 EXP 迭代的基线版本；三作共用单一 DLL，本体版本 `0.1.1.1`，此后实验快照以 `-EXP-N` 标注。
- 首轮 ML1 实机后修复：选项 Automatic 导航从选项泄漏到 `BackLogButton` → 选项显式导航环；标题图片按钮标签回退 inactive `Label`。以上均记为待 EXP 验证的起点。

## 0.1.1.0（2026-12-25）

**主题：菜单键盘入口与焦点播报**

- 新增 `Tab` / `Shift+Tab`：遍历当前可见且可交互的 `Selectable`，按屏幕位置排序；不保存补丁焦点表，通过 `EventSystem.SetSelectedGameObject` 写入游戏原生选中态。
- 新增挂点 `EventSystem.SetSelectedGameObject`：焦点变化时读取可见 `UI.Text` / `TMP_Text` 标签 + 角色 / 状态播报（Button / Toggle / Slider / InputField / Dropdown）。
- 选项：`ChoiceFocus` 显式导航环、`OnClear` 释放、首焦点抑制与选项整组播报去重。
- 三作静态契约检查（挂点 + UI API）通过；**未实机运行**（进入 EXP 阶段后完成）。

## 0.1.0.0（2026-12-25）

**主题：正式工程建立**（初版 Demo 由 GalA11yForge v0.2.92.0 自动生成后合并）

- 把三份自动生成的 Demo 合并为一个三作通用工程 `src/LovestoryA11y`（单一 DLL，GUID `c3f6a2d1-7b4e-4c8a-9d5f-1e2b3a4c6d81`）。
- 事件挂点：正文 `PageTextChange`、选项 `TryStartWaitInputIfShowing` / `OnBeginWaitInput` / `OnClear`、系统对话框 1/2/3 按钮、2.5 手机笔记 `LoadNote`；正文优先 `TextData.NoneMetaString`，回退 `OriginalText`。
- 不启用 `UniversalNav`（F2 导航 / 悬停）与 `SpeechGate.ConfigureWatcher`（定时扫屏）；只保留 `=` 重读。
- 静态编译 + 三作契约检查通过；**未实机运行**。
