using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;

namespace Lovestory.A11y.Utage
{
    /// <summary>
    /// 选项键盘桥：只用游戏自己创建并持有的选项按钮（AdvUguiSelectionManager.Items），
    /// 把 uGUI EventSystem 的选中项设为第一个真实可交互 Selectable。
    /// 不维护补丁侧索引；方向/确认完全由 Unity 原生 Selectable 导航与 Button.onClick 走游戏自己的 OnTap→Select。
    /// </summary>
    internal static class ChoiceFocus
    {
        private static GameObject _focusedChoice;

        internal static bool HasActiveChoiceFocus
        {
            get { return _focusedChoice != null && _focusedChoice.activeInHierarchy; }
        }

        internal static void FocusFirst(object uiManager, object selectionManager)
        {
            if (!(uiManager is Component manager) || EventSystem.current == null)
            {
                return;
            }

            var items = UtageReflection.AsEnumerable(UtageReflection.GetMemberValue(uiManager, "Items"));
            if (items == null)
            {
                return;
            }

            var choices = new List<Selectable>();
            foreach (var item in items)
            {
                if (!(item is GameObject go) || !go.activeInHierarchy)
                {
                    continue;
                }

                var selectable = go.GetComponentInChildren<Selectable>();
                if (selectable == null || !selectable.IsInteractable() || !selectable.gameObject.activeInHierarchy)
                {
                    continue;
                }

                choices.Add(selectable);
            }

            if (choices.Count == 0)
            {
                return;
            }

            ConfigureExplicitNavigation(choices);
            // 正常剧情选项：Selections 非空，稍后由 TryStartWaitInputIfShowing 的 Postfix 统一播报列表，
            // 这里抑制首个按钮的焦点播报以免重复。用户协议等纯按钮面板（ML2.5 实测 Items=1/2 但
            // Selections 为空）不会触发选项列表播报，因此不抑制，让焦点播报把当前按钮读出来。
            var selectionsList = UtageReflection.AsEnumerable(UtageReflection.GetMemberValue(selectionManager, "Selections"));
            var hasSelectionTexts = selectionsList != null && CountItems(selectionsList) > 0;
            var eventSystem = EventSystem.current;
            var current = eventSystem.currentSelectedGameObject;
            if (current != null && current.transform.IsChildOf(manager.transform))
            {
                // 游戏/玩家已经在这组选项里有焦点，不抢。
                return;
            }

            // 首次进入选项时由“选项列表播报”统一说明；后续方向键移动的每个选项由焦点播报逐项读出。
            if (hasSelectionTexts)
            {
                UiFocusAccessibility.SuppressNextAnnouncement();
            }
            eventSystem.SetSelectedGameObject(choices[0].gameObject);
            _focusedChoice = choices[0].gameObject;
            A11yHost.Diag("[Utage] 选项焦点已交给游戏自己的 Selectable：共 " + CountItems(items) + " 项。");
        }

        /// <summary>
        /// 实机发现 Automatic 导航会把焦点从手机选项漏到 BackLogButton/主界面按钮。
        /// 只在这组游戏自己的选项 Selectable 上写 uGUI Explicit 邻接：上/左=上一项，下/右=下一项，单选项指向自己。
        /// 方向键与 Enter 仍由 Unity 原生 Selectable.OnMove / Button.OnSubmit 处理，不调用业务选择函数。
        /// </summary>
        private static void ConfigureExplicitNavigation(List<Selectable> choices)
        {
            var count = choices.Count;
            for (var i = 0; i < count; i++)
            {
                var navigation = choices[i].navigation;
                navigation.mode = Navigation.Mode.Explicit;
                var next = choices[(i + 1) % count];
                var previous = choices[(i - 1 + count) % count];
                navigation.selectOnUp = previous;
                navigation.selectOnLeft = previous;
                navigation.selectOnDown = next;
                navigation.selectOnRight = next;
                choices[i].navigation = navigation;
            }

            A11yHost.Diag("[Utage] 选项显式导航已限定在 " + count + " 个游戏按钮内。");
        }

        internal static void Release(object uiManager)
        {
            _focusedChoice = null;
            var eventSystem = EventSystem.current;
            if (eventSystem == null)
            {
                return;
            }

            var current = eventSystem.currentSelectedGameObject;
            if (current == null)
            {
                return;
            }

            if (uiManager is Component manager && current.transform.IsChildOf(manager.transform))
            {
                eventSystem.SetSelectedGameObject(null);
                A11yHost.Diag("[Utage] 选项关闭，已撤销补丁设置的 uGUI 焦点。");
            }
        }

        internal static void ReleaseAny()
        {
            _focusedChoice = null;
            if (EventSystem.current != null)
            {
                EventSystem.current.SetSelectedGameObject(null);
            }
        }

        private static int CountItems(IEnumerable items)
        {
            var count = 0;
            foreach (var unused in items)
            {
                count++;
            }

            return count;
        }
    }
}
