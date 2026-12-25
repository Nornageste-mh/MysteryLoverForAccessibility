// 恋爱绮谭／Mystery Lover 系列通用无障碍模组（LovestoryA11y）。
// 正式工程：单一 DLL 覆盖三款已安装作品；游戏侧类型均由 Utage/ 层的已核实签名运行时解析。
using System;
using BepInEx;
using BepInEx.Logging;
using HarmonyLib;
using Lovestory.A11y.Utage;

namespace Lovestory.A11y
{
    [BepInPlugin(Guid, DisplayName, Version)]
    public sealed class Plugin : BaseUnityPlugin
    {
        internal const string Guid = "c3f6a2d1-7b4e-4c8a-9d5f-1e2b3a4c6d81";
        internal const string Version = "0.1.1.1";
        internal const string DisplayName = "恋爱绮谭系列无障碍模组";

        internal static ManualLogSource Log;

        private readonly Harmony _harmony = new Harmony(Guid);
        private Hotkey.Spec _repeatKey;
        private bool _repeatKeyReady;

        private void Awake()
        {
            Log = Logger;
            A11yHost.Log = Logger;

            // 只接语音侧设置；不调用 UniversalNav.Configure，也不调用 SpeechGate.ConfigureWatcher：
            // 本模组没有 F2 导航模式、没有定时扫屏、没有合成鼠标/悬停事件。
            A11yHost.TickUiNav = static () => { };
            A11yHost.BlockGameAdvance = static () => false;

            A11yHost.CfgSpeechBackend = Config.Bind("语音", "后端", "auto",
                "语音后端：auto / nvda / sapi / zdsr。本模组不捆绑语音库；缺少读屏时回退系统语音。");
            A11yHost.CfgDiagLog = Config.Bind("诊断", "详细日志", false,
                "只记录挂点、字数、选项数量等诊断，不把正文写入普通日志。");
            A11yHost.CfgVisibleOnly = Config.Bind("朗读", "只读可见文本", true,
                "保留的平台设置；本模组的正文入口只取游戏当前 page 的文本。");
            A11yHost.CfgSortByPosition = Config.Bind("朗读", "按位置排序", false,
                "保留的平台设置。");
            A11yHost.CfgExcludeNames = Config.Bind("朗读", "排除节点名", string.Empty,
                "保留的平台设置。");
            var fieldRecheckSeconds = Config.Bind("朗读", "字段补读最长等待秒", 4.0f,
                "保留的平台设置。");
            A11yHost.CfgQuitConfirm = Config.Bind("确认", "退出需确认", false,
                "保留的平台设置；本模组不接管退出按钮。");
            A11yHost.CfgQuitNames = Config.Bind("确认", "退出按钮名", string.Empty,
                "保留的平台设置。");
            A11yHost.DiagOn = A11yHost.CfgDiagLog.Value;

            Speech.Init(Logger);
            SpeechGate.ConfigureFieldRecheck(fieldRecheckSeconds.Value);

            // 唯一热键：朗读侧重读上一段。若被游戏占用，生成/规划阶段以外由用户可改配置留空。
            var repeatSpec = Config.Bind("快捷键", "重读", "=",
                "重读上一段文本的按键；留空表示禁用。只读历史，不改变游戏操作。");
            if (!string.IsNullOrWhiteSpace(repeatSpec.Value))
            {
                Hotkey.Spec parsed;
                string why;
                if (Hotkey.Parse(repeatSpec.Value, out parsed, out why))
                {
                    _repeatKey = parsed;
                    _repeatKeyReady = true;
                }
                else
                {
                    Logger.LogWarning("[快捷键] 重读键配置无效：" + why + "；本次会话禁用重读。");
                }
            }

            try
            {
                var mounted = UtagePatches.Install(_harmony, Logger);
                Logger.LogInfo("[系列] LovestoryA11y " + Version + " 已加载；事件挂点=" + mounted);
            }
            catch (Exception ex)
            {
                Logger.LogError("[系列] 安装事件挂点失败：" + ex);
            }

            A11yHost.Validate();
        }

        private void Update()
        {
            if (_repeatKeyReady)
            {
                try
                {
                    if (Hotkey.Down(_repeatKey))
                    {
                        Repeat.Again();
                    }
                }
                catch (Exception ex)
                {
                    Logger.LogWarning("[快捷键] 重读失败：" + ex.GetType().Name + "；本次会话禁用重读。");
                    _repeatKeyReady = false;
                }
            }

            UiFocusAccessibility.Update();
            SpeechGate.Update();
        }

        private void OnDestroy()
        {
            try
            {
                ChoiceFocus.ReleaseAny();
            }
            catch
            {
                // 卸载期对象可能已销毁。
            }

            try
            {
                _harmony.UnpatchSelf();
            }
            catch (Exception ex)
            {
                Logger.LogWarning("[系列] 卸载钩子时出错：" + ex.GetType().Name);
            }

            Speech.Stop();
            Speech.Shutdown();
            A11yHost.Clear();
        }
    }
}
