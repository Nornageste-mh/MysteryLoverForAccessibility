# 正式开发阶段 3：递归迭代 EXP-3 → EXP-5（2026-12-25）

> 本文件取代阶段 2 的“当前最新”说明；阶段 2 保留为历史。当前最新部署为 `0.1.1.1-EXP-5`，三作实机自动化全绿（Smoke 9/9、Config 11/11、Dialog 7/7；ML2.5 额外 T04b）。

## 1. 版本与部署（仍遵守 EXP 规则）

本体版本始终是纯数字 `0.1.1.1`（`src/LovestoryA11y/LovestoryA11y.csproj` 与 `Plugin.Version` 一致），新增实验快照只在快照层叠加 EXP 序号：

| 快照 | 大小 | SHA-256 | 关键改动 |
|---|---:|---|---|
| `0.1.1.1-EXP-1` | 66,560 B | `1220318F09EEC481B61EBAE1EC103A7B17F2FCED3BA9FB74C9799B0A9DE5A978` | 基线；ML1 T03 暴露 News1 无标签 |
| `0.1.1.1-EXP-2` | 66,560 B | `D7C760E3E7F9E40EEC1A30FB9FFDD1F61B5BBF8CF08D6B42094E8A2B8EE340B1` | 过滤无标签纯图片 Button；ML1、ML2 全绿；ML2.5 T04 未过 |
| `0.1.1.1-EXP-3` | 67,072 B | `3BD114AB19DE6426F6C07D0AA75E32C04FD5D633694A4AC4D282360572276536` | 空 Selections 按钮面板不再压掉首焦点播报；YHXY_UP/DOWN 标签映射；Runner 处理 ML2.5 13 页用户协议 |
| `0.1.1.1-EXP-4` | 69,632 B | `07D7054E00662CC041A6638E114482B42891EBFC227257D94EB01AF962764C63` | Toggle/Slider 值变化播报；Settings 可见中文标签映射；挂点数 +2（10/10/11） |
| **`0.1.1.1-EXP-5`** | **70,144 B** | **`9C9FC53700D1E3F197CECF7A6F4F255DA45DE4236F8CE91195821EEEC3690032`** | 2/3 按钮对话框继承链去重：只由最派生 Postfix 播完整最终正文+全部按钮 |

- `snapshots/LATEST.txt` = `0.1.1.1-EXP-5`；快照目录 `snapshots/<label>/{LovestoryA11y.dll,SHA256SUMS.txt,snapshot.json}`。
- `tools/exp-snapshot.ps1 -DeployTitles ml1,ml2,ml25` 已把 EXP-5 部署到三作；三作 `BepInEx\plugins\LovestoryA11y.dll` 与快照哈希一致。旧 0.2.55 插件已永久删除未备份；新模组与配置状态保留。
- 本轮未恢复/不改写游戏目录以外用户文件；自动化测试结束后游戏进程均已停止。测试期间设置值通过反方向输入恢复原值（Master 音量 100%→90%→100%，全局静音关→开→关）。

## 2. EXP-3：ML2.5 的《用户协议》与空 Selections 按钮面板

### 发现（实机）

- ML2.5 Enter 后不出正文，日志反复出现 `选项焦点已交给…共 N 项`（N=1/2）但无 `[选项出现]`。PrintWindow 截图证实是游戏内**《用户协议》** 13 页：第 1 页单按钮「下一页→」，第 2–12 页两个按钮「←上一页 / 下一页→」，末页单按钮确认后才进入正文。
- 协议按钮是纯图片克隆对象 `YHXY_UP(Clone)` / `YHXY_DOWN(Clone)`，没有 Text/TMP/Localize 可读标签。协议页复用 `AdvUguiSelectionManager` 的 Items，但 `AdvSelectionManager.Selections` 为空，所以不会触发 `TryStartWaitInputIfShowing` 的选项列表播报；原实现仍无条件 `SuppressNextAnnouncement()`，导致首焦点完全无声，按右方向键只说“按钮”。

### 修复

- `ChoiceFocus.FocusFirst(object uiManager, object selectionManager)`：读取 `selectionManager.Selections`，仅当非空（正常剧情选项，随后 `OnChoicesReadyPostfix` 会读整组选项）才抑制首次焦点播报；空 Selections 的按钮面板不抑制，由 `EventSystem.SetSelectedGameObject` Postfix 播当前按钮。
- `UiFocusAccessibility.VerifiedControlLabels` 增加 `YHXY_UP→上一页`、`YHXY_DOWN→下一页`（来自实机截图可见文字）。
- Runner T04 升级：Enter 后逐次识别 `选项焦点已交给` 增量；1 项页直接 Enter；2 项页右移并核对控件名以 `YHXY_DOWN` 开头后再 Enter；最多 80 步；新增 T04b 校验协议按钮标签播报（`下一页，按钮`/`上一页，按钮`）。

### 实机结果（EXP-3）

- ML2.5：T01–T09 + T04b 全 PASS；`preludeChoices=13`、`preludeRightSeen=True`、`verifiedPageLabels=22`；进入正文后 Ctrl 快进到真实选项（`MLSelectionItemPast(Clone)`），Enter 后正文继续，0 异常。
- ML1、ML2 复跑 EXP-3 主冒烟也全 PASS，证明新挂点/逻辑未回归前两作。

## 3. EXP-4：设置界面值变化播报与可见标签修正

### 发现（ML1 Config 实机）

- Config 打开后 Tab 可聚焦 Toggle/Slider（Confirm 前需要先按一次普通 Tab；首焦点 `Toggle-PageDisplay`）。
- 旧版播报只有「开关，已关闭」「全体，滑块」：`Toggle-Mute` 无可用标签；`Slider-Volume` 的模板/隐藏 Label 读出的“全体”不能区分 Master/Voice/Se/角色音量。
- 在 `SliderContainer-ZhongQibei/Slider-Volume` 上按→后 Speech 计数 16→16 不增：焦点未变化时不会自动播报新值（真实缺口）。

### 修复

- `UtagePatches` 新增挂点 `UnityEngine.UI.Toggle:Set(System.Boolean,System.Boolean)`、`UnityEngine.UI.Slider:Set(System.Single,System.Boolean)`（均为 Unity UI 内部 Set，覆盖键盘/指针/Submit 改变值）。
- `UiFocusAccessibility.OnToggleValueChanged/OnSliderValueChanged`：仅当 `EventSystem.current.currentSelectedGameObject` 就是该控件（或其后代）时 `SpeechGate.Say(Describe(go))`；非当前焦点（初始化/批量载入/其他控件）不出声。
- `Describe(Slider)` 增加当前 `normalizedValue` 百分比（如「全局音量，滑块，100%」）；Toggle 仍读「标签，开关，已开启/已关闭」。
- `ResolveVerifiedContextLabel`（父容器映射，全部来自实机可见中文字）：
  - `SliderContainer-Master/Voice/Se/Bgm` → 全局音量/语音音量/音效音量/BGM音量
  - `SliderContainer-SuBanxia/GuZhenzhen/ZhongQibei/MengYetong/Others` → 苏半夏/顾真真/钟齐北/梦野瞳/配角
  - `Toggle-Mute` + 上述容器 → `<音量>静音`；`Slider-Volume/MasterVolume` + 容器 → 对应音量标签
  - `Toggle-PageDisplay/Toggle-PageSound` → 显示/声音；`ButtonExit/ButtonTitle/ButtonBack/Button- DefaultAll` → 退出游戏/游戏标题/返回/恢复默认设置
- 期望挂点数更新：ML1/ML2 10（8 原游戏方法 + EventSystem + Toggle.Set + Slider.Set），ML25 11（多 Phone.Note.LoadNote）；契约检查新增 Toggle.Set、Slider.Set、Slider.normalizedValue，三作 `UI CONTRACT CHECK PASSED`。

### 测试（Invoke-ConfigTests.ps1，C01–C11）

流程：Steam 启动 → 等挂点/契约 → 标题 Tab 到 Config → Enter → Tab 聚焦配置控件 → 找 `Toggle-Mute` 验证标签 → Enter 切换并读新状态 → 再 Enter 恢复 → Tab 找 Slider 验证标签/当前百分比 → Left 调值读新百分比（Master 100%→90%）→ Right 恢复（100%）→ 0 错误。

**EXP-4 实机结果：三作 C01–C11 全 PASS**，代表日志：
- `全局音量静音，开关，已关闭` → Enter → `全局音量静音，开关，已开启` → Enter → `全局音量静音，开关，已关闭`
- `全局音量，滑块，100%` → Left → `全局音量，滑块，90%` → Right → `全局音量，滑块，100%`
- 0 异常；三作主冒烟 T01–T09 也全部 PASS（挂点10/10/11）。

## 4. EXP-5：系统对话框继承链重复播报修复

### 发现（ML1 Exit 实机）

- 标题 Tab 到 Exit → Enter 打开「确定退出游戏？ / 确定 Yes / 取消 No」两按钮对话框（PrintWindow 截图确认）。
- 旧版日志一次操作出现 `系统对话框：按钮数=1` 与 `按钮数=2` 两条，Speech 两次（先「确定退出游戏？按钮：确定」，增量「，取消」）：原因是 `SystemUiDialog2Button.Open` 内部调用 `base.Open`（基类 1Button.Open），基类 Postfix 先播半份，派生 Postfix 再播一次被 SpeechGate 增量去重为尾巴。
- Esc 可取消对话框且游戏进程存活（实测）。

### 修复

- `UtagePatches.IsInvokedByDerivedDialog(typeName)` 用 `StackTrace` 检查当前调用栈是否包含 `Utage.SystemUiDialog2Button/3Button` 的 `Open`。
- `OnDialog1Postfix` 若由 2/3Button.Open 派生调用则不出声；`OnDialog2Postfix` 若由 3Button.Open 派生调用则不出声；仅最派生 Postfix 用最终正文+全部按钮播一次。`OnDialog3Postfix` 原样。

### 测试（Invoke-DialogTests.ps1，D01–D07）

D01 加载/新挂点数；D02 标题 Tab 到 Exit；D03 Enter 打开（dialogDelta≥1,buttonCount≥1）；D04 **只播一次完整最终正文+全部按钮**（dialogDelta==1、speechDelta==1、Speech 含“按钮：”）；D05 Esc 取消且存活；D06 Esc 后标题仍可 Tab 导航且焦点不再是 Exit；D07 0 错误。

**EXP-5 三作 D01–D07 全 PASS**，三作 D04 Speech 均为：`确定退出游戏？。按钮：确定，取消`（一次操作一条）。Esc 后：ML1 Tab→DLC Story、ML2 Tab→Bilibili、ML2.5 Tab→DLC。

## 5. EXP-5 最终回归总表

| 套件 | ML1 | ML2 | ML2.5 |
|---|---:|---:|---:|
| Smoke T01–T09（ML2.5 +T04b） | 9/9 PASS | 9/9 PASS | 10/10 PASS |
| Config C01–C11 | 11/11 PASS | 11/11 PASS | 11/11 PASS |
| Dialog D01–D07 | 7/7 PASS | 7/7 PASS | 7/7 PASS |
| 合计断言 | **27 PASS** | **27 PASS** | **28 PASS** |

- 81 条三作同编号断言 + ML2.5 额外 T04b = **82 条 PASS，0 FAIL**（EXP-5）。
- 运行日志：`logs/e2e-<ml1|ml2|ml25>-EXP5.txt`、`logs/e2e-config-<title>-EXP5.txt`、`logs/e2e-dialog-<title>-EXP5.txt`；结构化结果：`tests/e2e/results/0.1.1.1-EXP-5/{<title>.json,<title>-config.json,<title>-dialog.json}`。
- 测试启动偶发：ML2.5 Config 第一次在旧 Runner 40 秒启动窗口内未见进程而报“游戏未启动”（不是产品断言失败），重跑全 PASS；三套 Runner 启动等待已放宽到 90 秒以消除测试器抖动。
- 每次测试结束 Runner 都会停止游戏进程；**不恢复/不删除新模组部署**；旧插件已删除未备份。

## 6. 仍未验证 / 下一步（不要当作已完成）

- **测试范围仍为自动化日志断言，不是人耳听力验收**：无录音/无人工听 SAPI/NVDA；`[Speech]/[朗读]` 仅证明语音层被调用。
- **菜单覆盖仍有限**：本轮 Config 只操作了 Sound 页的 `Toggle-PageDisplay`、Master `Toggle-Mute`、`Slider-MasterVolume`。Display 页（`SliderContainer-AutoBrPageRead/MessageSpeed/MessageWindowTransparency/Progress` 等）标签尚未映射/未测；其余角色静音/滑杆标签映射虽写入但未逐项实听；恢复默认/Back/Title/Exit 在 Config 内的按钮动作未测。
- **用户协议正文本身不朗读**：仅按钮可读/可键盘操作；13 页协议的长文本是视觉文本，当前模组不抓取该内容，属于无障碍缺口。尚未确认是否其它游戏内动态文本（新闻、画廊、手机消息、Live、Tip）也属于同类缺口。
- **未测界面/路径**：标题 Load/Extra/Gallery/Download 实际内容；游戏内 Save/Load/Backlog/Auto/Skip/Phone 等底栏；ML2.5 手机笔记（挂点已挂载但未进入手机界面验证朗读）、TMP 选项后续页面；3 按钮系统对话框未触发（仅 2 按钮 Exit 对话框）；文件输入/姓名输入；手柄/真实前台键盘/输入法冲突；长时间运行/内存。
- **标签语言质量**：标题按钮仍读 inactive Label 的日语默认本地化文本（はじめから/ロード/コンフィグ等），不是画面可见英/中双语；已映射的 Config 音量为中文可见标签。仍需为标题等补经核实的本地化表或读取当前语言资源。
- 下一 EXP 候选：映射 Display 页与更多纯图片按钮、实现标题中文/英文标签、读取协议正文（若可复用游戏自身文本组件）、更深菜单/手机覆盖；在用户确认全部完成前不得去掉 EXP 标签。

## 7. 如何复跑

```powershell
$proj = 'D:\DSHWorkSpace\无障碍模组开发\lovestory-a11y'
pwsh -NoProfile -File "$proj\tests\e2e\Invoke-RuntimeSmoke.ps1" -Title ml1 -MaxChoiceWaitSeconds 220
pwsh -NoProfile -File "$proj\tests\e2e\Invoke-ConfigTests.ps1" -Title ml1
pwsh -NoProfile -File "$proj\tests\e2e\Invoke-DialogTests.ps1" -Title ml1
# Title 还可取 ml2 / ml25；Runner 启动前自动校验部署 DLL == snapshots/LATEST.txt 的 EXP 快照哈希
# 新实验快照：& "$proj\tools\exp-snapshot.ps1" -ProjectRoot $proj -DeployTitles ml1,ml2,ml25 -Note "说明"
```
