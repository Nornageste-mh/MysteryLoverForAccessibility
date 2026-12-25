# Read-only static evidence collector for the three installed Mystery Lover titles.
# Requires UnityPy. Reads only serialized metadata (component names / focus fields); extracts no art, audio or dialogue.
import collections
import os
import struct
import sys

import UnityPy

GAMES = [
    ("ml1", r"D:\Steam\steamapps\common\Mystery Lover\MysteryLover_Data"),
    ("ml2", r"D:\Steam\steamapps\common\Mystery Lover 2\MysteryLover2_Data"),
    ("ml25", r"D:\Steam\steamapps\common\Mystery Lover 2.5\MysteryLover2.5_Data"),
]


def parse_header(raw):
    go_pid = struct.unpack_from("<q", raw, 4)[0]
    file_id = struct.unpack_from("<i", raw, 16)[0]
    script_pid = struct.unpack_from("<q", raw, 20)[0]
    return go_pid, file_id, script_pid


def main():
    for tag, base in GAMES:
        env = UnityPy.load(os.path.join(base, "level0"))
        scripts = {}
        gg = UnityPy.load(os.path.join(base, "globalgamemanagers.assets"))
        for so in gg.objects:
            if so.type.name == "MonoScript":
                try:
                    sd = so.read()
                    scripts[so.path_id] = (getattr(sd, "m_ClassName", ""), getattr(sd, "m_Namespace", "") or "")
                except Exception:
                    pass

        names = {o.path_id: o.read().m_Name for o in env.objects if o.type.name == "GameObject"}
        counts = collections.Counter()
        instances = collections.defaultdict(list)
        mapped = 0
        unmapped = 0
        for o in env.objects:
            if o.type.name != "MonoBehaviour":
                continue
            raw = o.get_raw_data()
            try:
                go_pid, file_id, script_pid = parse_header(raw)
            except Exception:
                unmapped += 1
                continue
            cls, ns = scripts.get(script_pid, ("", ""))
            if not cls:
                unmapped += 1
                continue
            mapped += 1
            counts[cls] += 1
            instances[cls].append((o, raw, names.get(go_pid, "?")))

        print(f"=== {tag} ({os.path.basename(base)}) === mapped={mapped} unmapped={unmapped} objects={len(env.objects)}")
        for cls in ("EventSystem", "StandaloneInputModule", "Button", "Toggle", "Slider", "InputField", "Dropdown",
                    "ReturnKeyTriggersButton", "TabNavigationHelper", "UIScrollToSelection", "UIScrollToSelectionXY",
                    "AdvUguiSelectionTMP", "Phone.Note"):
            print(f"  {cls}: {counts.get(cls, 0)}")

        for o, raw, go in instances.get("EventSystem", []):
            if len(raw) >= 52:
                ffid, fpid = struct.unpack_from("<iq", raw, 32)
                send = raw[44]
                drag = struct.unpack_from("<i", raw, 48)[0]
                print(f"  EventSystem raw: firstSelected=file({ffid}),path({fpid}) {'null' if fpid == 0 else 'SET'} sendNavigationEvents={bool(send)} dragThreshold={drag}")

        for o, raw, go in instances.get("StandaloneInputModule", []):
            # Strings are stored as aligned length-prefixed UTF-8 in this Unity version; probe known axis names.
            axes = [a for a in ("Horizontal", "Vertical", "Submit", "Cancel", "Mouse X", "Mouse Y") if a.encode("ascii") in raw]
            print(f"  StandaloneInputModule raw: axes found={axes}")

        modes = collections.Counter()
        for o, raw, go in instances.get("Button", []):
            if len(raw) >= 36:
                modes[struct.unpack_from("<i", raw, 32)[0]] += 1
        mode_names = {0: "None", 1: "Horizontal", 2: "Vertical", 3: "Automatic", 4: "Explicit"}
        print("  Button.Navigation modes: " + ", ".join(f"{mode_names.get(k, k)}={v}" for k, v in sorted(modes.items())))

        focus_helpers = counts.get("ReturnKeyTriggersButton", 0) + counts.get("TabNavigationHelper", 0) + counts.get("UIScrollToSelection", 0) + counts.get("UIScrollToSelectionXY", 0)
        print(f"  attached ReturnKeyTriggersButton/TabNavigationHelper/UIScrollToSelection* total: {focus_helpers}")
        print("  top UI classes: " + ", ".join(f"{k}={v}" for k, v in counts.most_common(12)))


if __name__ == "__main__":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass
    main()
