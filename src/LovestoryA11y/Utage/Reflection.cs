using System;
using System.Collections;
using System.Collections.Generic;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;

namespace Lovestory.A11y.Utage
{
    /// <summary>只读反射访问经反编译核实的游戏字段/属性；不缓存静态游戏类型，跨版本安全。</summary>
    internal static class UtageReflection
    {
        private const BindingFlags InstanceMembers = BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic;

        internal static object GetMemberValue(object instance, string name)
        {
            if (instance == null || string.IsNullOrEmpty(name))
            {
                return null;
            }

            try
            {
                for (var type = instance.GetType(); type != null; type = type.BaseType)
                {
                    var property = type.GetProperty(name, InstanceMembers | BindingFlags.DeclaredOnly);
                    if (property != null && property.GetIndexParameters().Length == 0)
                    {
                        return property.GetValue(instance, null);
                    }

                    var field = type.GetField(name, InstanceMembers | BindingFlags.DeclaredOnly);
                    if (field != null)
                    {
                        return field.GetValue(instance);
                    }
                }
            }
            catch
            {
                // 游戏版本差异时按缺失处理，由调用方决定回退。
            }

            return null;
        }

        internal static string GetString(object instance, string name)
        {
            var value = GetMemberValue(instance, name);
            if (value is string text)
            {
                return text;
            }

            if (value == null)
            {
                return string.Empty;
            }

            // UnityEngine.UI.Text / TMP_Text：读取其公开 text 属性；只做字符串提取。
            var textProperty = value.GetType().GetProperty("text", InstanceMembers);
            if (textProperty != null && textProperty.GetIndexParameters().Length == 0)
            {
                return textProperty.GetValue(value, null) as string ?? string.Empty;
            }

            return string.Empty;
        }

        internal static IEnumerable AsEnumerable(object value)
        {
            return value as IEnumerable;
        }
    }

    /// <summary>把 Utage 文本对象整理成适合朗读的纯文本；不保留任何文本内容。</summary>
    internal static class UtageText
    {
        private static readonly Regex Whitespace = new Regex(@"\s+", RegexOptions.Compiled);

        /// <summary>优先 NoneMetaString（去 Utage 元标签），缺失时回退 OriginalText，再统一清 HTML/空白。</summary>
        internal static string ReadPlainText(object textData)
        {
            if (textData == null)
            {
                return string.Empty;
            }

            var raw = UtageReflection.GetString(textData, "NoneMetaString");
            if (string.IsNullOrWhiteSpace(raw))
            {
                raw = UtageReflection.GetString(textData, "OriginalText");
            }

            return Clean(raw);
        }

        internal static string Clean(string raw)
        {
            if (string.IsNullOrWhiteSpace(raw))
            {
                return string.Empty;
            }

            string clean;
            try
            {
                clean = SpeechGate.StripRichText(raw);
            }
            catch
            {
                clean = raw;
            }

            clean = clean.Replace('\u00A0', ' ').Replace('\u3000', ' ');
            clean = Whitespace.Replace(clean, " ");
            return clean.Trim();
        }

        internal static string Combine(string speaker, string body)
        {
            if (string.IsNullOrEmpty(speaker))
            {
                return body ?? string.Empty;
            }

            if (string.IsNullOrEmpty(body))
            {
                return speaker;
            }

            return body.StartsWith(speaker, StringComparison.Ordinal) ? body : speaker + "：" + body;
        }
    }
}
