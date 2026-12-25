using System;
using System.Collections.Generic;
using System.Text;
using TMPro;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;

namespace Lovestory.A11y.Utage
{
    /// <summary>
    /// 菜单/控件键盘入口与焦点播报（Framework 路线 B/C 的逐作补全）：
    /// - 真相（ml2）场景实测：EventSystem.sendNavigationEvents=true、StandaloneInputModule 使用
    ///   Horizontal/Vertical/Submit/Cancel、Button.Navigation.Mode=Automatic(3)，但 EventSystem.firstSelected 为空，
    ///   第一方没有菜单键盘循环、场景也没有挂 ReturnKeyTriggersButton/TabNavigationHelper；因此补一个焦点入口。
    /// - Tab/Shift+Tab 只在用户按键时扫描当前可用 Selectable，把焦点交给游戏自己的 EventSystem.Selectable；
    ///   不维护补丁焦点索引、不模拟鼠标/键盘事件；方向键移动、Enter/Space 提交仍由 Unity uGUI 原生路径完成。
    /// - 监听 EventSystem.SetSelectedGameObject 后播报真实获得焦点的控件，标签只取游戏当前可见 Text/TMP 文本。
    /// </summary>
    internal static class UiFocusAccessibility
    {
        private static bool _suppressNextAnnouncement;

        // 实机核实：这些控件是纯图片/模板标签（无可用 Text/Localize 或模板读到错误默认值）。
        // 下面的中文标签来自实际画面可见文字（ML2.5 用户协议按钮、ML1 设置页截图），
        // 只作为已核实的本地化标签表使用；不把内部控件名直接读给用户。
        private static readonly Dictionary<string, string> VerifiedControlLabels = new Dictionary<string, string>(StringComparer.Ordinal)
        {
            { "YHXY_UP", "上一页" },
            { "YHXY_DOWN", "下一页" },
            { "Toggle-PageDisplay", "显示" },
            { "Toggle-PageSound", "声音" },
            { "ButtonExit", "退出游戏" },
            { "ButtonTitle", "游戏标题" },
            { "ButtonBack", "返回" },
            { "Button-DefaultAll", "恢复默认设置" },
            { "ButtonDefaultAll", "恢复默认设置" },
        };

        // 设置页音量/角色音量容器到可见中文标签的映射（父容器名 -> 画面可见标签）。
        private static readonly Dictionary<string, string> SoundContainerLabels = new Dictionary<string, string>(StringComparer.Ordinal)
        {
            { "SliderContainer-Master", "全局音量" },
            { "SliderContainer-Voice", "语音音量" },
            { "SliderContainer-Se", "音效音量" },
            { "SliderContainer-Bgm", "BGM音量" },
            { "SliderContainer-SuBanxia", "苏半夏" },
            { "SliderContainer-GuZhenzhen", "顾真真" },
            { "SliderContainer-ZhongQibei", "钟齐北" },
            { "SliderContainer-MengYetong", "梦野瞳" },
            { "SliderContainer-Others", "配角" },
        };

        internal static void SuppressNextAnnouncement()
        {
            _suppressNextAnnouncement = true;
        }

        /// <summary>EventSystem.SetSelectedGameObject(selected, pointer) 的 Postfix。</summary>
        internal static void OnSelected(GameObject selected)
        {
            if (_suppressNextAnnouncement)
            {
                _suppressNextAnnouncement = false;
                return;
            }

            if (selected == null)
            {
                return;
            }

            try
            {
                var speech = Describe(selected);
                if (speech.Length == 0)
                {
                    return;
                }

                A11yHost.Diag("[界面] 焦点变化：角色=" + RoleOf(selected) + "，控件=" + selected.name
                    + "，字幕组件=" + (selected.GetComponentsInChildren<UnityEngine.UI.Text>(false).Length + selected.GetComponentsInChildren<TMP_Text>(false).Length)
                    + "，上下文=" + DescribeContext(selected) + "，播报字数=" + speech.Length);
                SpeechGate.Say(speech);
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[界面] 焦点播报异常：" + ex.GetType().Name);
            }
        }

        /// <summary>Toggle.Set(bool,bool) Postfix：用户用 Enter/Space/指针改变当前焦点开关后播报新状态。</summary>
        internal static void OnToggleValueChanged(object instance)
        {
            try
            {
                var toggle = instance as Toggle;
                if (toggle == null || !IsCurrentFocus(toggle.gameObject))
                {
                    return;
                }

                var speech = Describe(toggle.gameObject);
                if (speech.Length == 0)
                {
                    return;
                }

                A11yHost.Diag("[界面] 开关值变化：控件=" + toggle.name + "，播报字数=" + speech.Length);
                SpeechGate.Say(speech);
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[界面] 开关值播报异常：" + ex.GetType().Name);
            }
        }

        /// <summary>Slider.Set(float,bool) Postfix：用户调整当前焦点滑块后播报百分比新值。</summary>
        internal static void OnSliderValueChanged(object instance)
        {
            try
            {
                var slider = instance as Slider;
                if (slider == null || !IsCurrentFocus(slider.gameObject))
                {
                    return;
                }

                var speech = Describe(slider.gameObject);
                if (speech.Length == 0)
                {
                    return;
                }

                A11yHost.Diag("[界面] 滑块值变化：控件=" + slider.name + "，播报字数=" + speech.Length);
                SpeechGate.Say(speech);
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[界面] 滑块值播报异常：" + ex.GetType().Name);
            }
        }

        private static bool IsCurrentFocus(GameObject go)
        {
            if (EventSystem.current == null || go == null)
            {
                return false;
            }

            var current = EventSystem.current.currentSelectedGameObject;
            return current != null && (current == go || current.transform.IsChildOf(go.transform));
        }

        /// <summary>Plugin.Update 每帧调用；仅在显式按下 Tab/Shift+Tab 时行动。</summary>
        internal static void Update()
        {
            if (EventSystem.current == null || ChoiceFocus.HasActiveChoiceFocus)
            {
                return;
            }

            if (!Input.GetKeyDown(KeyCode.Tab))
            {
                return;
            }

            try
            {
                var eventSystem = EventSystem.current;
                var current = eventSystem.currentSelectedGameObject;
                if (IsTextInput(current))
                {
                    // 文本框内保留原生输入行为，不抢 Tab。
                    return;
                }

                var list = CollectVisibleSelectables();
                if (list.Count == 0)
                {
                    return;
                }

                var index = -1;
                if (current != null)
                {
                    for (var i = 0; i < list.Count; i++)
                    {
                        if (list[i].gameObject == current)
                        {
                            index = i;
                            break;
                        }
                    }
                }

                var shift = Input.GetKey(KeyCode.LeftShift) || Input.GetKey(KeyCode.RightShift);
                if (index < 0)
                {
                    index = shift ? list.Count - 1 : 0;
                }
                else
                {
                    index = (index + (shift ? -1 : 1) + list.Count) % list.Count;
                }

                eventSystem.SetSelectedGameObject(list[index].gameObject);
            }
            catch (Exception ex)
            {
                A11yHost.Diag("[界面] Tab 焦点切换异常：" + ex.GetType().Name);
            }
        }

        private static bool IsTextInput(GameObject current)
        {
            return current != null &&
                   (current.GetComponentInParent<InputField>() != null ||
                   current.GetComponentInParent<TMP_InputField>() != null);
        }

        private static string DescribeContext(GameObject go)
        {
            var sb = new StringBuilder();
            var t = go.transform;
            for (var depth = 0; t != null && depth < 3; depth++, t = t.parent)
            {
                if (sb.Length > 0) sb.Append(" <- ");
                sb.Append(t.name).Append('(').Append(t.childCount).Append(')');
            }

            var parent = go.transform.parent;
            if (parent != null)
            {
                sb.Append(" 同级:");
                for (var i = 0; i < parent.childCount && i < 20; i++)
                {
                    var child = parent.GetChild(i);
                    if (child == go.transform) continue;
                    sb.Append(child.name).Append(',');
                }
            }

            return sb.ToString();
        }

        private static List<Selectable> CollectVisibleSelectables()
        {
            var result = new List<Selectable>();
            var all = Selectable.allSelectablesArray;
            foreach (var selectable in all)
            {
                if (!IsUsable(selectable))
                {
                    continue;
                }

                // 纯图片且没有任何可见/本地化文本的 Button（例如运行时动态新闻横幅）不纳入
                // Tab 焦点序列：读出孤零零的“按钮”无法让玩家辨认，反而增加噪声。
                // 带游戏本地化 Label 的按钮（含 inactive Label 回退）仍保留。
                if (selectable.GetComponent<Button>() != null &&
                    CollectVisibleLabel(selectable.gameObject).Length == 0)
                {
                    continue;
                }

                result.Add(selectable);
            }

            if (result.Count <= 1)
            {
                return result;
            }

            var centers = new Dictionary<Selectable, Vector2>();
            foreach (var selectable in result)
            {
                centers[selectable] = ScreenCenter(selectable);
            }

            result.Sort((a, b) =>
            {
                var pa = centers[a];
                var pb = centers[b];
                if (Mathf.Abs(pa.y - pb.y) > 8f)
                {
                    return pb.y.CompareTo(pa.y); // 从上到下
                }

                var byX = pa.x.CompareTo(pb.x);
                if (byX != 0)
                {
                    return byX; // 同一行从左到右
                }

                return string.CompareOrdinal(HierarchyKey(a.transform), HierarchyKey(b.transform));
            });
            return result;
        }

        private static bool IsUsable(Selectable selectable)
        {
            if (selectable == null || !selectable.enabled || !selectable.IsInteractable() || !selectable.gameObject.activeInHierarchy)
            {
                return false;
            }

            var canvas = selectable.GetComponentInParent<Canvas>();
            if (canvas == null || !canvas.isActiveAndEnabled)
            {
                return false;
            }

            // 只使用游戏自己的可见/可交互状态；CanvasGroup 淡出或禁用交互时不把隐藏控件交给焦点。
            foreach (var group in selectable.GetComponentsInParent<CanvasGroup>(false))
            {
                if (group != null && group.enabled && (group.alpha <= 0.01f || !group.interactable))
                {
                    return false;
                }
            }

            return true;
        }

        private static Vector2 ScreenCenter(Selectable selectable)
        {
            var rect = selectable.transform as RectTransform;
            if (rect == null)
            {
                return Vector2.zero;
            }

            var canvas = selectable.GetComponentInParent<Canvas>();
            var camera = canvas != null ? canvas.rootCanvas.worldCamera : null;
            return RectTransformUtility.WorldToScreenPoint(camera, rect.TransformPoint(rect.rect.center));
        }

        private static string HierarchyKey(Transform transform)
        {
            var indices = new List<int>();
            for (var t = transform; t != null; t = t.parent)
            {
                indices.Add(t.GetSiblingIndex());
            }

            indices.Reverse();
            return string.Join("/", indices.ConvertAll(i => i.ToString()).ToArray());
        }

        private static string RoleOf(GameObject go)
        {
            if (go.GetComponent<InputField>() != null || go.GetComponent<TMP_InputField>() != null) return "InputField";
            if (go.GetComponent<Button>() != null) return "Button";
            if (go.GetComponent<Toggle>() != null) return "Toggle";
            if (go.GetComponent<Slider>() != null) return "Slider";
            if (go.GetComponent<Dropdown>() != null) return "Dropdown";
            if (go.GetComponent<TMP_Dropdown>() != null) return "TMP_Dropdown";
            return "Selectable";
        }

        private static string Describe(GameObject go)
        {
            var isInput = go.GetComponent<InputField>() != null || go.GetComponent<TMP_InputField>() != null;
            var label = isInput ? string.Empty : CollectVisibleLabel(go);
            var role = string.Empty;
            var toggle = go.GetComponent<Toggle>();
            var slider = go.GetComponent<Slider>();

            if (isInput)
            {
                role = "输入框";
            }
            else if (go.GetComponent<Button>() != null)
            {
                role = "按钮";
            }
            else if (toggle != null)
            {
                role = "开关";
            }
            else if (slider != null)
            {
                role = "滑块";
            }
            else if (go.GetComponent<Dropdown>() != null || go.GetComponent<TMP_Dropdown>() != null)
            {
                role = "下拉框";
            }

            if (label.Length == 0 && role.Length == 0)
            {
                return string.Empty;
            }

            if (toggle != null)
            {
                var state = toggle.isOn ? "已开启" : "已关闭";
                return label.Length == 0 ? role + "，" + state : label + "，" + role + "，" + state;
            }

            if (slider != null)
            {
                var percent = Mathf.RoundToInt(slider.normalizedValue * 100f);
                var text = label.Length == 0 ? role : label + "，" + role;
                return text + "，" + percent + "%";
            }

            if (label.Length == 0)
            {
                return role;
            }

            return role.Length == 0 ? label : label + "，" + role;
        }

        /// <summary>只读游戏当前可见的 UnityEngine.UI.Text / TMP_Text 文本，不用 GameObject.name 当朗读标签。</summary>
        private static string CollectVisibleLabel(GameObject go)
        {
            var verifiedContext = ResolveVerifiedContextLabel(go);
            if (!string.IsNullOrEmpty(verifiedContext))
            {
                return verifiedContext;
            }

            var parts = new List<string>();
            var seen = new HashSet<string>(StringComparer.Ordinal);

            foreach (var text in go.GetComponentsInChildren<UnityEngine.UI.Text>(false))
            {
                AddLabel(parts, seen, text != null && text.enabled ? text.text : null);
            }

            foreach (var text in go.GetComponentsInChildren<TMP_Text>(false))
            {
                AddLabel(parts, seen, text != null && text.enabled ? text.text : null);
            }

            if (parts.Count == 0)
            {
                // 本系列标题/底栏按钮的可见字由图片或自绘实现；游戏在预制体里保留了 inactive 的
                // Label 子节点（UI.Text + Utage.UguiLocalize），运行时已由游戏本地化组件填入文本。
                // 只在没有任何激活文本时回退读这同一份游戏本地化文本；仍不以 GameObject.name 作为朗读标签。
                foreach (var text in go.GetComponentsInChildren<UnityEngine.UI.Text>(true))
                {
                    AddLabel(parts, seen, text != null ? text.text : null);
                }

                foreach (var text in go.GetComponentsInChildren<TMP_Text>(true))
                {
                    AddLabel(parts, seen, text != null ? text.text : null);
                }
            }

            if (parts.Count == 0)
            {
                var key = NormalizeCloneName(go.name);
                string verified;
                if (VerifiedControlLabels.TryGetValue(key, out verified))
                {
                    return verified;
                }
            }

            if (parts.Count == 0)
            {
                return string.Empty;
            }

            var joined = string.Join("，", parts.ToArray());
            return joined.Length > 160 ? joined.Substring(0, 160) : joined;
        }

        private static string ResolveVerifiedContextLabel(GameObject go)
        {
            var name = NormalizeCloneName(go.name);
            var parent = go.transform.parent;
            var parentName = parent != null ? NormalizeCloneName(parent.name) : string.Empty;
            string baseLabel;

            if (name == "Toggle-Mute" && SoundContainerLabels.TryGetValue(parentName, out baseLabel))
            {
                return baseLabel + "静音";
            }

            if ((name == "Slider-Volume" || name == "Slider-MasterVolume") &&
                SoundContainerLabels.TryGetValue(parentName, out baseLabel))
            {
                return baseLabel;
            }

            string mapped;
            return VerifiedControlLabels.TryGetValue(name, out mapped) ? mapped : null;
        }

        private static string NormalizeCloneName(string name)
        {
            var key = name ?? string.Empty;
            if (key.EndsWith("(Clone)", StringComparison.Ordinal))
            {
                key = key.Substring(0, key.Length - "(Clone)".Length);
            }

            return key;
        }

        private static void AddLabel(List<string> parts, HashSet<string> seen, string raw)
        {
            var clean = UtageText.Clean(raw);
            if (clean.Length > 0 && seen.Add(clean))
            {
                parts.Add(clean);
            }
        }
    }
}
