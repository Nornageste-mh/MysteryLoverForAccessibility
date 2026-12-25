using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Reflection;
using System.Text;
using BepInEx.Logging;
using HarmonyLib;

namespace Lovestory.A11y.Utage
{
    /// <summary>
    /// 三作共用事件入口。仅使用临时分析区已反编译核实的类型/方法/参数签名：
    /// AdvMessageWindow.PageTextChange(AdvPage) 三版逐行相同；
    /// SystemUiDialog{1,2,3}Button.Open 三版同签名；
    /// AdvSelectionManager.TryStartWaitInputIfShowing / AdvUguiSelectionManager.OnBeginWaitInput|OnClear 为游戏原生事件路径；
    /// MysteryLover.Phone.Note.LoadNote(NoteInfo) 仅 2.5 存在，其他作品会记“跳过”。
    /// </summary>
    internal static class UtagePatches
    {
        private static readonly List<string> Mounted = new List<string>();

        internal static int Install(Harmony harmony, ManualLogSource log)
        {
            Mounted.Clear();

            Patch(harmony, log, "Utage.AdvMessageWindow:PageTextChange",
                new[] { "Utage.AdvPage" }, nameof(OnDialoguePostfix));

            Patch(harmony, log, "Utage.AdvSelectionManager:TryStartWaitInputIfShowing",
                Array.Empty<string>(), nameof(OnChoicesReadyPostfix));
            Patch(harmony, log, "Utage.AdvUguiSelectionManager:OnBeginWaitInput",
                new[] { "Utage.AdvSelectionManager" }, nameof(OnSelectionUiBeginPostfix));
            Patch(harmony, log, "Utage.AdvUguiSelectionManager:OnClear",
                new[] { "Utage.AdvSelectionManager" }, nameof(OnSelectionUiClearPostfix));

            Patch(harmony, log, "Utage.SystemUiDialog1Button:Open",
                new[] { "System.String", "System.String", "UnityEngine.Events.UnityAction" }, nameof(OnDialog1Postfix));
            Patch(harmony, log, "Utage.SystemUiDialog2Button:Open",
                new[] { "System.String", "System.String", "System.String", "UnityEngine.Events.UnityAction", "UnityEngine.Events.UnityAction" }, nameof(OnDialog2Postfix));
            Patch(harmony, log, "Utage.SystemUiDialog3Button:Open",
                new[] { "System.String", "System.String", "System.String", "System.String", "UnityEngine.Events.UnityAction", "UnityEngine.Events.UnityAction", "UnityEngine.Events.UnityAction" }, nameof(OnDialog3Postfix));

            // 2.5 专属：手机笔记每次加载（打开、上一页、下一页）最终都会走 LoadNote(NoteInfo)。
            Patch(harmony, log, "MysteryLover.Phone.Note:LoadNote",
                new[] { "MysteryLover.Phone.Model.NoteInfo" }, nameof(OnPhoneNotePostfix));

            // uGUI 原生选中态变化（Tab 入口、方向键按钮导航、鼠标点击选中都会经过这里）。
            Patch(harmony, log, "UnityEngine.EventSystems.EventSystem:SetSelectedGameObject",
                new[] { "UnityEngine.GameObject", "UnityEngine.EventSystems.BaseEventData" }, nameof(OnSelectedChangedPostfix));

            // 控件值变化播报（只在控件当前获得焦点时出声，避免游戏初始化/批量加载时噪声）。
            Patch(harmony, log, "UnityEngine.UI.Toggle:Set",
                new[] { "System.Boolean", "System.Boolean" }, nameof(OnToggleSetPostfix));
            Patch(harmony, log, "UnityEngine.UI.Slider:Set",
                new[] { "System.Single", "System.Boolean" }, nameof(OnSliderSetPostfix));

            return Mounted.Count;
        }

        private static void Patch(Harmony harmony, ManualLogSource log, string target, string[] signature, string postfixName)
        {
            try
            {
                var method = MethodResolver.Resolve(target, signature);
                if (method == null)
                {
                    log.LogInfo("[挂点] 当前游戏无此方法，跳过：" + target);
                    return;
                }

                var postfix = typeof(UtagePatches).GetMethod(postfixName, BindingFlags.Static | BindingFlags.NonPublic);
                if (postfix == null)
                {
                    log.LogWarning("[挂点] 内部错误：找不到 " + postfixName);
                    return;
                }

                harmony.Patch(method, postfix: new HarmonyMethod(postfix));
                Mounted.Add(target);
                log.LogInfo("[挂点] 已挂载 " + target);
            }
            catch (Exception ex)
            {
                log.LogWarning("[挂点] " + target + " 挂载失败：" + ex.GetType().Name + " " + ex.Message);
            }
        }

        // ── 正文 ─────────────────────────────────────────────────────────

        private static void OnDialoguePostfix(object __instance)
        {
            try
            {
                var textData = UtageReflection.GetMemberValue(__instance, "Text");
                var body = UtageText.ReadPlainText(textData);
                if (body.Length == 0)
                {
                    A11yHost.Diag("[Utage] 正文事件：文本为空，未朗读。");
                    return;
                }

                var speaker = UtageText.Clean(UtageReflection.GetString(__instance, "NameText"));
                var composed = UtageText.Combine(speaker, body);
                A11yHost.Diag("[Utage] 正文事件：字数=" + body.Length + "，有说话人=" + (speaker.Length > 0));
                SpeechGate.Say(composed);
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[Utage] 正文读取异常：" + ex.GetType().Name);
            }
        }

        // ── 选项文本 + 原生 uGUI 键盘焦点 ───────────────────────────────

        private static void OnChoicesReadyPostfix(object __instance, bool __result)
        {
            if (!__result)
            {
                return;
            }

            try
            {
                var options = ReadOptionTexts(__instance);
                if (options.Count == 0)
                {
                    return;
                }

                var sb = new StringBuilder();
                sb.Append("共有").Append(options.Count).Append("个选项。");
                for (var i = 0; i < options.Count; i++)
                {
                    sb.Append(i + 1).Append("：").Append(options[i]).Append("。");
                }

                A11yHost.Diag("[Utage] 选项出现：数量=" + options.Count);
                SpeechGate.Say(sb.ToString());
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[Utage] 选项读取异常：" + ex.GetType().Name);
            }
        }

        private static List<string> ReadOptionTexts(object selectionManager)
        {
            var result = new List<string>();
            var list = UtageReflection.AsEnumerable(UtageReflection.GetMemberValue(selectionManager, "Selections"));
            if (list == null)
            {
                return result;
            }

            foreach (var selection in list)
            {
                var text = UtageText.Clean(UtageReflection.GetString(selection, "Text"));
                if (text.Length > 0)
                {
                    result.Add(text);
                }
            }

            return result;
        }

        private static void OnSelectionUiBeginPostfix(object __instance, object manager)
        {
            try
            {
                ChoiceFocus.FocusFirst(__instance, manager);
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[Utage] 选项焦点桥异常：" + ex.GetType().Name);
            }
        }

        private static void OnSelectionUiClearPostfix(object __instance)
        {
            try
            {
                ChoiceFocus.Release(__instance);
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[Utage] 选项焦点清理异常：" + ex.GetType().Name);
            }
        }

        // ── 系统对话框（1/2/3 按钮） ─────────────────────────────────────

        private static void OnDialog1Postfix(string text, string buttonText1)
        {
            if (IsInvokedByDerivedDialog("Utage.SystemUiDialog2Button") || IsInvokedByDerivedDialog("Utage.SystemUiDialog3Button"))
            {
                return;
            }

            SpeakDialog(text, buttonText1);
        }

        private static void OnDialog2Postfix(string text, string buttonText1, string buttonText2)
        {
            if (IsInvokedByDerivedDialog("Utage.SystemUiDialog3Button"))
            {
                return;
            }

            SpeakDialog(text, buttonText1, buttonText2);
        }

        private static void OnDialog3Postfix(string text, string buttonText1, string buttonText2, string buttonText3)
        {
            SpeakDialog(text, buttonText1, buttonText2, buttonText3);
        }

        /// <summary>
        /// 2/3 按钮对话框的 Open 会调用基类 Open。实机 Exit 确认框已证实基类 Postfix 会先播半份内容，
        /// 再由派生 Postfix 续播“，取消”。这里用调用栈识别派生调用：基类/中间类不再出声，只让最派生类播完整一次。
        /// </summary>
        private static bool IsInvokedByDerivedDialog(string declaringTypeFullName)
        {
            try
            {
                var frames = new StackTrace(false).GetFrames();
                if (frames == null)
                {
                    return false;
                }

                foreach (var frame in frames)
                {
                    var method = frame.GetMethod();
                    var declaring = method != null ? method.DeclaringType : null;
                    if (declaring != null &&
                        string.Equals(declaring.FullName, declaringTypeFullName, StringComparison.Ordinal) &&
                        string.Equals(method.Name, "Open", StringComparison.Ordinal))
                    {
                        return true;
                    }
                }
            }
            catch
            {
                // 栈信息不可用时退回逐层播报（不影响功能）。
            }

            return false;
        }

        private static void SpeakDialog(string message, params string[] buttonTexts)
        {
            try
            {
                var clean = UtageText.Clean(message);
                var buttons = new List<string>();
                if (buttonTexts != null)
                {
                    foreach (var raw in buttonTexts)
                    {
                        var cleanButton = UtageText.Clean(raw);
                        if (cleanButton.Length > 0)
                        {
                            buttons.Add(cleanButton);
                        }
                    }
                }

                if (clean.Length == 0 && buttons.Count == 0)
                {
                    return;
                }

                var sb = new StringBuilder(clean);
                if (buttons.Count > 0)
                {
                    sb.Append("。按钮：").Append(string.Join("，", buttons));
                }

                A11yHost.Diag("[Utage] 系统对话框：按钮数=" + buttons.Count);
                SpeechGate.Say(sb.ToString());
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[Utage] 对话框读取异常：" + ex.GetType().Name);
            }
        }

        // ── 2.5 手机笔记 ────────────────────────────────────────────────

        private static void OnPhoneNotePostfix(object __instance)
        {
            try
            {
                var date = UtageText.Clean(UtageReflection.GetString(__instance, "date"));
                var body = UtageText.Clean(UtageReflection.GetString(__instance, "text"));
                if (date.Length == 0 && body.Length == 0)
                {
                    return;
                }

                var composed = date.Length > 0 ? date + "。" + body : body;
                A11yHost.Diag("[手记] 笔记加载：有日期=" + (date.Length > 0) + "，正文字数=" + body.Length);
                SpeechGate.Say(composed);
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[手记] 笔记读取异常：" + ex.GetType().Name);
            }
        }

        // ── 菜单/控件焦点播报 ───────────────────────────────────────────

        private static void OnSelectedChangedPostfix(UnityEngine.GameObject selected)
        {
            UiFocusAccessibility.OnSelected(selected);
        }

        private static void OnToggleSetPostfix(object __instance)
        {
            UiFocusAccessibility.OnToggleValueChanged(__instance);
        }

        private static void OnSliderSetPostfix(object __instance)
        {
            UiFocusAccessibility.OnSliderValueChanged(__instance);
        }
    }
}
