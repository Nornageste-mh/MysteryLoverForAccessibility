using Mono.Cecil;

namespace Lovestory.ContractCheck;

internal static class Program
{
    private sealed record MethodContract(string Type, string Name, string[] ParameterTypes, bool Required);

    private static readonly MethodContract[] CoreMethods =
    {
        new("Utage.AdvMessageWindow", "PageTextChange", new[] { "Utage.AdvPage" }, true),
        new("Utage.AdvSelectionManager", "TryStartWaitInputIfShowing", Array.Empty<string>(), true),
        new("Utage.AdvUguiSelectionManager", "OnBeginWaitInput", new[] { "Utage.AdvSelectionManager" }, true),
        new("Utage.AdvUguiSelectionManager", "OnClear", new[] { "Utage.AdvSelectionManager" }, true),
        new("Utage.SystemUiDialog1Button", "Open", new[] { "System.String", "System.String", "UnityEngine.Events.UnityAction" }, true),
        new("Utage.SystemUiDialog2Button", "Open", new[] { "System.String", "System.String", "System.String", "UnityEngine.Events.UnityAction", "UnityEngine.Events.UnityAction" }, true),
        new("Utage.SystemUiDialog3Button", "Open", new[] { "System.String", "System.String", "System.String", "System.String", "UnityEngine.Events.UnityAction", "UnityEngine.Events.UnityAction", "UnityEngine.Events.UnityAction" }, false),
        new("MysteryLover.Phone.Note", "LoadNote", new[] { "MysteryLover.Phone.Model.NoteInfo" }, false),
    };

    private static readonly (string Type, string Member, bool Required)[] Members =
    {
        ("Utage.AdvMessageWindow", "get_Text", true),
        ("Utage.AdvMessageWindow", "get_NameText", true),
        ("Utage.TextData", "get_NoneMetaString", true),
        ("Utage.TextData", "get_OriginalText", true),
        ("Utage.AdvSelectionManager", "get_Selections", true),
        ("Utage.AdvSelection", "get_Text", true),
        ("Utage.AdvUguiSelectionManager", "get_Items", true),
        ("MysteryLover.Phone.Note", "date", false),
        ("MysteryLover.Phone.Note", "text", false),
    };

    private static readonly (string Type, string Member, string[] Params)[] UiContracts =
    {
        ("UnityEngine.EventSystems.EventSystem", "SetSelectedGameObject", new[] { "UnityEngine.GameObject", "UnityEngine.EventSystems.BaseEventData" }),
        ("UnityEngine.EventSystems.EventSystem", "get_currentSelectedGameObject", Array.Empty<string>()),
        ("UnityEngine.EventSystems.EventSystem", "get_sendNavigationEvents", Array.Empty<string>()),
        ("UnityEngine.UI.Selectable", "get_allSelectablesArray", Array.Empty<string>()),
        ("UnityEngine.UI.Selectable", "IsInteractable", Array.Empty<string>()),
        ("UnityEngine.UI.Selectable", "get_navigation", Array.Empty<string>()),
        ("UnityEngine.UI.Button", "OnSubmit", new[] { "UnityEngine.EventSystems.BaseEventData" }),
        ("UnityEngine.UI.Toggle", "get_isOn", Array.Empty<string>()),
        ("UnityEngine.UI.Toggle", "Set", new[] { "System.Boolean", "System.Boolean" }),
        ("UnityEngine.UI.Slider", "get_value", Array.Empty<string>()),
        ("UnityEngine.UI.Slider", "get_normalizedValue", Array.Empty<string>()),
        ("UnityEngine.UI.Slider", "Set", new[] { "System.Single", "System.Boolean" }),
        ("UnityEngine.UI.InputField", "get_text", Array.Empty<string>()),
        ("TMPro.TMP_InputField", "get_text", Array.Empty<string>()),
        ("TMPro.TMP_Text", "get_text", Array.Empty<string>()),
    };

    private static int Main(string[] args)
    {
        if (args.Length < 2)
        {
            Console.Error.WriteLine("usage: ContractCheck <tag=Assembly-CSharp.dll> [...]");
            Console.Error.WriteLine("       ContractCheck --ui <tag=UnityEngine.UI.dll;Unity.TextMeshPro.dll;...> [...]");
            return 2;
        }

        return args[0] == "--ui" ? CheckUnityUi(args.Skip(1).ToArray()) : CheckGameAssemblies(args);
    }

    private static int CheckGameAssemblies(string[] args)
    {
        var failed = 0;
        foreach (var arg in args)
        {
            var split = arg.IndexOf('=');
            if (split <= 0 || !File.Exists(arg[(split + 1)..]))
            {
                Console.Error.WriteLine($"INVALID ARGUMENT: {arg}");
                failed++;
                continue;
            }

            var tag = arg[..split];
            var path = arg[(split + 1)..];
            using var asm = AssemblyDefinition.ReadAssembly(path, new ReaderParameters { InMemory = true, ReadSymbols = false });
            Console.WriteLine($"=== {tag} ({Path.GetFileName(path)}, {new FileInfo(path).Length} bytes) ===");
            var is25 = tag == "ml25";

            foreach (var c in CoreMethods)
            {
                var required = c.Required || (is25 && c.Type == "MysteryLover.Phone.Note");
                var ok = HasMethodInAssembly(asm, c.Type, c.Name, c.ParameterTypes);
                if (!ok && required) failed++;
                Console.WriteLine($"  [{(ok ? "OK" : required ? "MISSING(required)" : "absent(optional)")}] method {c.Type}::{c.Name}({string.Join(", ", c.ParameterTypes)})");
            }

            foreach (var m in Members)
            {
                var isTitleSpecific = m.Type.StartsWith("MysteryLover.", StringComparison.Ordinal);
                if (isTitleSpecific && !is25)
                {
                    Console.WriteLine($"  [skip] member {m.Type}.{m.Member} (other title)");
                    continue;
                }

                var required = m.Required || isTitleSpecific;
                var type = FindType(asm, m.Type);
                var ok = type != null && (type.Methods.Any(x => x.Name == m.Member) || type.Fields.Any(x => x.Name == m.Member));
                if (!ok && required) failed++;
                Console.WriteLine($"  [{(ok ? "OK" : required ? "MISSING(required)" : "absent(optional)")}] member {m.Type}.{m.Member}");
            }

            Console.WriteLine("  [info] Utage.AdvUguiSelectionTMP exists = " + (FindType(asm, "Utage.AdvUguiSelectionTMP") != null));
        }

        Console.WriteLine(failed == 0 ? "CONTRACT CHECK PASSED" : $"CONTRACT CHECK FAILED: {failed}");
        return failed == 0 ? 0 : 1;
    }

    private static int CheckUnityUi(string[] args)
    {
        var failed = 0;
        foreach (var arg in args)
        {
            var split = arg.IndexOf('=');
            var paths = split > 0 ? arg[(split + 1)..].Split(';', StringSplitOptions.RemoveEmptyEntries) : Array.Empty<string>();
            if (split <= 0 || paths.Length == 0 || paths.Any(p => !File.Exists(p)))
            {
                Console.Error.WriteLine($"INVALID ARGUMENT: {arg}");
                failed++;
                continue;
            }

            var assets = new List<AssemblyDefinition>();
            try
            {
                foreach (var path in paths)
                {
                    assets.Add(AssemblyDefinition.ReadAssembly(path, new ReaderParameters { InMemory = true, ReadSymbols = false }));
                }

                Console.WriteLine($"=== Unity UI {arg[..split]} ({string.Join(", ", paths.Select(Path.GetFileName))}) ===");
                foreach (var c in UiContracts)
                {
                    var found = assets.Any(a => HasMethodInAssembly(a, c.Type, c.Member, c.Params));
                    if (!found) failed++;
                    Console.WriteLine($"  [{(found ? "OK" : "MISSING")}] {c.Type}::{c.Member}({string.Join(", ", c.Params)})");
                }
            }
            finally
            {
                foreach (var asset in assets) asset.Dispose();
            }
        }

        Console.WriteLine(failed == 0 ? "UI CONTRACT CHECK PASSED" : $"UI CONTRACT CHECK FAILED: {failed}");
        return failed == 0 ? 0 : 1;
    }

    private static TypeDefinition FindType(AssemblyDefinition asm, string fullName)
    {
        return asm.MainModule.Types.FirstOrDefault(t => t.FullName == fullName);
    }

    private static bool HasMethodInAssembly(AssemblyDefinition asm, string typeName, string methodName, string[] parameterTypes)
    {
        var type = FindType(asm, typeName);
        if (type == null)
        {
            return false;
        }

        return type.Methods.Any(m =>
            m.Name == methodName &&
            m.Parameters.Count == parameterTypes.Length &&
            m.Parameters.Zip(parameterTypes, (p, expected) => p.ParameterType.FullName == expected).All(equal => equal));
    }
}
