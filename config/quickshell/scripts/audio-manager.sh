#!/usr/bin/env python3
import sys
import subprocess
import json
import re


def _parse_vol_pct(vol_dict):
    if not isinstance(vol_dict, dict):
        return 100
    vals = []
    for v in vol_dict.values():
        if isinstance(v, dict) and "value_percent" in v:
            m = re.search(r"(\d+)", str(v["value_percent"]))
            if m:
                vals.append(int(m.group(1)))
    if not vals:
        return 100
    return int(round(sum(vals) / len(vals)))


def _fetch_sinks():
    try:
        out = subprocess.check_output(["pactl", "-f", "json", "list", "sinks"], text=True, stderr=subprocess.DEVNULL)
        default_sink = subprocess.check_output(["pactl", "get-default-sink"], text=True, stderr=subprocess.DEVNULL).strip()
        sinks = json.loads(out)
        result = []
        for s in sinks:
            name = s.get("name", "")
            desc = s.get("description", "")
            props = s.get("properties", {})
            nick = props.get("node.nick", "") or props.get("alsa.name", "")

            title = desc
            subtitle = "Audio Output"
            icon = "󰓃"

            low_desc = (desc + " " + name + " " + nick).lower()
            if "headset" in low_desc or "g733" in low_desc:
                icon = "󰋎"
                if "g733" in low_desc:
                    title = "G733 Gaming Headset"
                    subtitle = "Wireless / USB Headset"
                else:
                    subtitle = "Headset Output"
            elif "headphone" in low_desc:
                icon = "󰋋"
                subtitle = "Headphones Output"
            elif "hdmi" in low_desc or "displayport" in low_desc:
                icon = "󰍹"
                if nick and nick != "USB Audio":
                    title = f"{nick} (HDMI)"
                subtitle = "Monitor / HDMI Audio"
            elif "spdif" in low_desc or "s/pdif" in low_desc or "iec958" in low_desc:
                icon = "󰤽"
                subtitle = "Digital Optical (S/PDIF)"
            elif "speaker" in low_desc:
                icon = "󰓃"
                subtitle = "Desktop Speakers"

            vol_pct = _parse_vol_pct(s.get("volume", {}))
            is_default = (name == default_sink)
            result.append({
                "id": int(s.get("index", 0)),
                "name": name,
                "title": title,
                "subtitle": f"{subtitle} • {vol_pct}%",
                "icon": icon,
                "volume": vol_pct,
                "muted": bool(s.get("mute", False)),
                "active": is_default,
            })
        return result, default_sink
    except Exception:
        return [], ""


def _pick_app_glyph(name_low):
    if "spotify" in name_low or "music" in name_low or "rhythmbox" in name_low:
        return "󰓇"
    if "discord" in name_low or "vesktop" in name_low or "teamspeak" in name_low:
        return "󰙯"
    if "firefox" in name_low or "zen" in name_low:
        return "󰈹"
    if "chrom" in name_low or "brave" in name_low or "vivaldi" in name_low:
        return "󰊯"
    if "vlc" in name_low or "mpv" in name_low or "video" in name_low:
        return "󰕼"
    if "steam" in name_low or "game" in name_low or "wine" in name_low or "proton" in name_low:
        return "󰊗"
    return "󰎈"


def _fetch_apps():
    try:
        out = subprocess.check_output(["pactl", "-f", "json", "list", "sink-inputs"], text=True, stderr=subprocess.DEVNULL)
        inputs = json.loads(out)
        apps = []
        for inp in inputs:
            props = inp.get("properties", {}) or {}
            app_name = (
                props.get("application.name")
                or props.get("node.name")
                or props.get("media.name")
                or "Audio App"
            ).strip()
            media_name = (props.get("media.name") or "").strip()
            binary = (props.get("application.process.binary") or "").strip()
            icon_name = (props.get("application.icon_name") or "").strip()
            if not icon_name:
                low_bin = binary.lower()
                low_app = app_name.lower()
                if "firefox" in low_bin or "firefox" in low_app:
                    icon_name = "firefox"
                elif "spotify" in low_bin or "spotify" in low_app:
                    icon_name = "spotify"
                elif "discord" in low_bin or "discord" in low_app or "vesktop" in low_app:
                    icon_name = "discord"
                elif "chromium" in low_bin or "chromium" in low_app:
                    icon_name = "chromium"
                elif "chrome" in low_bin or "chrome" in low_app:
                    icon_name = "google-chrome"
                elif binary:
                    icon_name = binary.lower()
                else:
                    icon_name = app_name.lower().split()[0]

            # Avoid showing duplicate subtitle if media_name == app_name
            subtitle = ""
            if media_name and media_name.lower() != app_name.lower():
                subtitle = media_name
            elif binary and binary.lower() != app_name.lower():
                subtitle = binary

            vol_pct = _parse_vol_pct(inp.get("volume", {}))
            vol_norm = max(0.0, min(1.5, vol_pct / 100.0))
            apps.append({
                "id": int(inp.get("index", 0)),
                "name": app_name,
                "subtitle": subtitle,
                "icon": icon_name,
                "glyph": _pick_app_glyph((app_name + " " + binary).lower()),
                "volume": round(vol_norm, 3),
                "volumePct": vol_pct,
                "muted": bool(inp.get("mute", False)),
                "corked": bool(inp.get("corked", False)),
                "sinkId": int(inp.get("sink", -1)),
            })
        # Active (uncorked) streams first, then stable by index
        apps.sort(key=lambda a: (1 if a["corked"] else 0, a["id"]))
        return apps
    except Exception:
        return []


def get_sinks():
    sinks, _ = _fetch_sinks()
    print(json.dumps(sinks))


def get_mixer():
    sinks, default_sink = _fetch_sinks()
    apps = _fetch_apps()
    print(json.dumps({
        "sinks": sinks,
        "defaultSink": default_sink,
        "apps": apps,
    }))


def set_sink(target_name, target_id=""):
    try:
        if target_name:
            subprocess.run(["pactl", "set-default-sink", target_name], stderr=subprocess.DEVNULL)
            inputs_out = subprocess.check_output(["pactl", "list", "short", "sink-inputs"], text=True, stderr=subprocess.DEVNULL)
            for line in inputs_out.splitlines():
                parts = line.split()
                if parts:
                    subprocess.run(["pactl", "move-sink-input", parts[0], target_name], stderr=subprocess.DEVNULL)
        if target_id:
            subprocess.run(["wpctl", "set-default", str(target_id)], stderr=subprocess.DEVNULL)
    except Exception:
        pass


def set_app_volume(input_id, pct_str):
    try:
        pct = int(round(float(pct_str)))
        pct = max(0, min(150, pct))
        subprocess.run(["pactl", "set-sink-input-volume", str(int(input_id)), f"{pct}%"], stderr=subprocess.DEVNULL)
        if pct > 0:
            subprocess.run(["pactl", "set-sink-input-mute", str(int(input_id)), "0"], stderr=subprocess.DEVNULL)
    except Exception:
        pass


def set_app_mute(input_id, mode="toggle"):
    try:
        val = mode if mode in ("0", "1", "toggle") else "toggle"
        subprocess.run(["pactl", "set-sink-input-mute", str(int(input_id)), val], stderr=subprocess.DEVNULL)
    except Exception:
        pass


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "set":
        name_arg = sys.argv[2] if len(sys.argv) > 2 else ""
        id_arg = sys.argv[3] if len(sys.argv) > 3 else ""
        set_sink(name_arg, id_arg)
        get_sinks()
    elif cmd == "set-mixer":
        name_arg = sys.argv[2] if len(sys.argv) > 2 else ""
        id_arg = sys.argv[3] if len(sys.argv) > 3 else ""
        set_sink(name_arg, id_arg)
        get_mixer()
    elif cmd == "mixer":
        get_mixer()
    elif cmd == "app-vol" and len(sys.argv) >= 4:
        set_app_volume(sys.argv[2], sys.argv[3])
    elif cmd == "app-mute" and len(sys.argv) >= 3:
        mode_arg = sys.argv[3] if len(sys.argv) > 3 else "toggle"
        set_app_mute(sys.argv[2], mode_arg)
        get_mixer()
    else:
        get_sinks()
