#!/usr/bin/env python3
import subprocess
import json
import sys
import time
import os
import re


def nm_running():
    try:
        res = subprocess.run(
            ["nmcli", "-t", "-f", "RUNNING", "general"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=1.5,
        )
        return res.returncode == 0 and "running" in res.stdout.lower()
    except Exception:
        return False


def get_nm_dev_states():
    states = {}
    try:
        out = subprocess.check_output(
            ["nmcli", "-t", "-f", "DEVICE,STATE,CONNECTION", "dev", "status"],
            text=True,
            stderr=subprocess.DEVNULL,
            timeout=1.5,
        )
        for line in out.splitlines():
            parts = line.split(":", 2)
            if len(parts) >= 2:
                states[parts[0].strip()] = {
                    "state": parts[1].strip().lower(),
                    "connection": parts[2].strip() if len(parts) > 2 else "",
                }
    except Exception:
        pass
    return states


def get_saved_wifi_profiles():
    """Map SSID -> {name, has_secret} for saved 802-11-wireless NetworkManager profiles."""
    profiles = {}
    try:
        out = subprocess.check_output(
            ["nmcli", "-t", "-f", "NAME,TYPE", "con", "show"],
            text=True,
            stderr=subprocess.DEVNULL,
            timeout=1.5,
        )
        for line in out.splitlines():
            parts = line.split(":", 1)
            if len(parts) != 2:
                continue
            name, ctype = parts[0].strip(), parts[1].strip()
            if ctype != "802-11-wireless" or not name:
                continue
            try:
                details = subprocess.check_output(
                    ["nmcli", "-s", "-g", "802-11-wireless.ssid,802-11-wireless-security.key-mgmt,802-11-wireless-security.psk", "con", "show", name],
                    text=True,
                    stderr=subprocess.DEVNULL,
                    timeout=1.5,
                ).splitlines()
                ssid = details[0].strip() if len(details) > 0 else name
                key_mgmt = details[1].strip() if len(details) > 1 else ""
                psk = details[2].strip() if len(details) > 2 else ""
                has_secret = (key_mgmt in ("", "none")) or (bool(psk) and psk != "--")
                if ssid and (ssid not in profiles or has_secret):
                    profiles[ssid] = {"name": name, "has_secret": has_secret}
            except Exception:
                pass
    except Exception:
        pass
    return profiles


def get_wifi_rfkill_blocked():
    try:
        out = subprocess.check_output(["rfkill", "-J"], text=True, stderr=subprocess.DEVNULL, timeout=1.5)
        data = json.loads(out)
        devs = data.get("rfkilldevices", [])
        wlan_devs = [d for d in devs if d.get("type") == "wlan"]
        if not wlan_devs:
            return False
        return all(d.get("soft") == "blocked" or d.get("hard") == "blocked" for d in wlan_devs)
    except Exception:
        return False


def get_default_route():
    try:
        out = subprocess.check_output(["ip", "-j", "route", "show", "default"], text=True, stderr=subprocess.DEVNULL, timeout=1.5)
        routes = json.loads(out)
        if routes:
            return routes[0].get("dev", ""), routes[0].get("gateway", "")
    except Exception:
        pass
    return "", ""


def get_dns_servers():
    servers = []
    try:
        with open("/etc/resolv.conf", "r", encoding="utf-8", errors="ignore") as f:
            for line in f:
                line = line.strip()
                if line.startswith("nameserver "):
                    parts = line.split()
                    if len(parts) >= 2 and parts[1] not in servers:
                        servers.append(parts[1])
    except Exception:
        pass
    return ", ".join(servers[:2]) if servers else ""


def get_iface_speed(iface):
    if not iface:
        return ""
    try:
        with open(f"/sys/class/net/{iface}/speed", "r", encoding="utf-8") as f:
            spd = int(f.read().strip())
            if spd >= 1000:
                return f"{spd // 1000} Gbps" if spd % 1000 == 0 else f"{spd / 1000:.1f} Gbps"
            if spd > 0:
                return f"{spd} Mbps"
    except Exception:
        pass
    return ""


def wifi_signal_icon(sig_int):
    if sig_int >= 75:
        return "󰤨"
    if sig_int >= 50:
        return "󰤥"
    if sig_int >= 25:
        return "󰤢"
    return "󰤟"


def freq_to_band(freq_str):
    m = re.search(r"(\d+)", str(freq_str or ""))
    if not m:
        return ""
    mhz = int(m.group(1))
    if mhz >= 5900:
        return "6 GHz"
    if mhz >= 4900:
        return "5 GHz"
    if mhz >= 2400:
        return "2.4 GHz"
    return f"{mhz} MHz"


def format_rate(bps):
    if bps < 0:
        bps = 0.0
    if bps >= 1024 * 1024 * 1024:
        return f"{bps / (1024 * 1024 * 1024):.2f} GB/s"
    if bps >= 1024 * 1024:
        return f"{bps / (1024 * 1024):.1f} MB/s"
    if bps >= 1024:
        return f"{bps / 1024:.0f} KB/s"
    return f"{int(bps)} B/s"


def format_bytes(b):
    if b >= 1024 * 1024 * 1024:
        return f"{b / (1024 * 1024 * 1024):.2f} GB"
    if b >= 1024 * 1024:
        return f"{b / (1024 * 1024):.1f} MB"
    if b >= 1024:
        return f"{b / 1024:.0f} KB"
    return f"{int(b)} B"


def _read_net_counters(iface):
    rx_b = tx_b = rx_drop = tx_drop = rx_err = tx_err = 0
    if not iface:
        return rx_b, tx_b, rx_drop, tx_drop, rx_err, tx_err
    base = f"/sys/class/net/{iface}/statistics"
    def rd(name):
        try:
            with open(f"{base}/{name}", "r", encoding="utf-8") as f:
                return int(f.read().strip())
        except Exception:
            return 0
    return (
        rd("rx_bytes"),
        rd("tx_bytes"),
        rd("rx_dropped"),
        rd("tx_dropped"),
        rd("rx_errors"),
        rd("tx_errors"),
    )


def get_telemetry():
    def_iface, gateway = get_default_route()
    wifi_blocked = get_wifi_rfkill_blocked()
    has_nm = nm_running()
    nm_states = get_nm_dev_states() if has_nm else {}

    conn_type = "none"
    conn_name = "Disconnected"
    ipv4 = ""
    link_speed = ""
    signal = 0
    icon = "󰤭" if wifi_blocked else "󰤮"

    try:
        out = subprocess.check_output(["ip", "-j", "addr"], text=True, stderr=subprocess.DEVNULL, timeout=1.5)
        ifaces = json.loads(out)
        iface_map = {it.get("ifname", ""): it for it in ifaces}
        if not def_iface:
            # Pick any UP interface with IPv4
            for name, it in iface_map.items():
                if name == "lo":
                    continue
                for a in it.get("addr_info", []):
                    if a.get("family") == "inet":
                        def_iface = name
                        break
                if def_iface:
                    break
        if def_iface and def_iface in iface_map:
            it = iface_map[def_iface]
            for a in it.get("addr_info", []):
                if a.get("family") == "inet":
                    ipv4 = a.get("local", "")
                    break
            if def_iface.startswith("en") or def_iface.startswith("eth"):
                conn_type = "ethernet"
                conn_name = nm_states.get(def_iface, {}).get("connection") or f"Ethernet ({def_iface})"
                icon = "󰌗"
                link_speed = get_iface_speed(def_iface)
            elif def_iface.startswith("wl"):
                conn_type = "wifi"
                conn_name = nm_states.get(def_iface, {}).get("connection") or def_iface
                icon = "󰤨"
                if has_nm:
                    try:
                        wout = subprocess.check_output(
                            ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,RATE", "dev", "wifi", "list", "--rescan", "no"],
                            text=True,
                            stderr=subprocess.DEVNULL,
                            timeout=1.5,
                        )
                        for line in wout.splitlines():
                            p = line.split(":")
                            if len(p) >= 4 and p[0].strip() == "*":
                                if p[1].strip():
                                    conn_name = p[1].strip()
                                signal = int(p[2].strip()) if p[2].strip().isdigit() else 0
                                link_speed = p[3].strip().replace("Mbit/s", "Mbps")
                                icon = wifi_signal_icon(signal)
                                break
                    except Exception:
                        pass
            else:
                conn_type = "other"
                conn_name = def_iface
                icon = "󰛳"
                link_speed = get_iface_speed(def_iface)
    except Exception:
        pass

    rx_b, tx_b, rx_drop, tx_drop, rx_err, tx_err = _read_net_counters(def_iface)
    now = time.time()
    cache_path = f"/tmp/zaphshell-net-telemetry-{os.getuid()}.json"
    rx_bps = 0.0
    tx_bps = 0.0
    try:
        if os.path.exists(cache_path):
            with open(cache_path, "r", encoding="utf-8") as f:
                prev = json.load(f)
            dt = now - float(prev.get("ts", 0))
            if prev.get("iface") == def_iface and 0.15 <= dt <= 30.0:
                rx_bps = max(0.0, (rx_b - int(prev.get("rx", rx_b))) / dt)
                tx_bps = max(0.0, (tx_b - int(prev.get("tx", tx_b))) / dt)
    except Exception:
        pass
    try:
        with open(cache_path, "w", encoding="utf-8") as f:
            json.dump({"ts": now, "iface": def_iface, "rx": rx_b, "tx": tx_b}, f)
    except Exception:
        pass

    print(json.dumps({
        "connected": bool(ipv4),
        "type": conn_type,
        "iface": def_iface,
        "name": conn_name,
        "ipv4": ipv4,
        "gateway": gateway,
        "dns": get_dns_servers(),
        "linkSpeed": link_speed,
        "signal": signal,
        "wifiRadioOn": not wifi_blocked,
        "icon": icon,
        "rxBps": round(rx_bps, 1),
        "txBps": round(tx_bps, 1),
        "rxText": format_rate(rx_bps),
        "txText": format_rate(tx_bps),
        "rxTotal": format_bytes(rx_b),
        "txTotal": format_bytes(tx_b),
        "droppedPackets": rx_drop + tx_drop,
        "errorPackets": rx_err + tx_err,
    }))


def run_probe():
    _, gateway = get_default_route()
    target = "1.1.1.1"
    result = {
        "reachable": False,
        "target": target,
        "pingMs": -1.0,
        "jitterMs": 0.0,
        "packetLoss": 100.0,
    }

    for candidate in ([target, gateway] if gateway else [target]):
        if not candidate:
            continue
        try:
            res = subprocess.run(
                ["ping", "-n", "-c", "4", "-i", "0.2", "-W", "1", "-q", candidate],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
                timeout=3.5,
            )
            out = res.stdout or ""
            loss_m = re.search(r"(\d+(?:\.\d+)?)%\s+packet loss", out)
            rtt_m = re.search(r"=\s*[\d.]+/([\d.]+)/[\d.]+/([\d.]+)\s*ms", out)
            loss = float(loss_m.group(1)) if loss_m else (0.0 if res.returncode == 0 else 100.0)
            avg_ms = float(rtt_m.group(1)) if rtt_m else -1.0
            jitter_ms = float(rtt_m.group(2)) if rtt_m else 0.0
            result = {
                "reachable": avg_ms >= 0.0,
                "target": candidate,
                "pingMs": round(avg_ms, 1),
                "jitterMs": round(jitter_ms, 1),
                "packetLoss": round(loss, 1),
            }
            if result["reachable"]:
                break
        except Exception:
            continue

    print(json.dumps(result))


def set_wifi_radio(enable):
    state = "on" if enable else "off"
    if nm_running():
        res = subprocess.run(
            ["nmcli", "radio", "wifi", state],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=3.0,
        )
        if res.returncode == 0:
            time.sleep(0.25)
            return

    action = "unblock" if enable else "block"
    subprocess.run(["rfkill", action, "wifi"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2.0)
    time.sleep(0.2)


def set_ethernet_state(iface, enable):
    if not iface:
        return ""
    if nm_running():
        cmd = ["nmcli", "dev", "connect" if enable else "disconnect", iface]
        res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=8.0)
        time.sleep(0.25)
        if res.returncode != 0:
            return (res.stderr or res.stdout or "Failed to change Ethernet state").strip()
        return ""
    action = "up" if enable else "down"
    res = subprocess.run(["pkexec", "networkctl", action, iface], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=15.0)
    time.sleep(0.25)
    if res.returncode != 0:
        return "Permission denied (enable NetworkManager for passwordless toggle)"
    return ""


def connect_wifi(ssid, password=""):
    if not ssid:
        return ("", False)
    if not nm_running():
        return ("NetworkManager is not running", False)

    saved = get_saved_wifi_profiles()
    existing = saved.get(ssid)

    if password:
        if existing and not existing["has_secret"]:
            subprocess.run(["nmcli", "con", "delete", existing["name"]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3.0)
        cmd = ["nmcli", "dev", "wifi", "connect", ssid, "password", password]
    elif existing and existing["has_secret"]:
        cmd = ["nmcli", "con", "up", existing["name"]]
    else:
        cmd = ["nmcli", "dev", "wifi", "connect", ssid]

    res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=18.0)
    if res.returncode != 0:
        err = (res.stderr or res.stdout or "Connection failed").strip()
        err_low = err.lower()
        needs_pw = ("secret" in err_low or "password" in err_low or "psk" in err_low or "key" in err_low or "802-11-wireless-security" in err_low)
        if needs_pw and not password:
            refreshed = get_saved_wifi_profiles().get(ssid)
            if refreshed and not refreshed["has_secret"]:
                subprocess.run(["nmcli", "con", "delete", refreshed["name"]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3.0)
        return (err, needs_pw)
    time.sleep(0.25)
    return ("", False)


def forget_wifi(ssid):
    if not ssid or not nm_running():
        return ""
    saved = get_saved_wifi_profiles()
    existing = saved.get(ssid)
    target = existing["name"] if existing else ssid
    res = subprocess.run(["nmcli", "con", "delete", target], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=5.0)
    if res.returncode != 0:
        return (res.stderr or res.stdout or "Could not forget network").strip()
    time.sleep(0.2)
    return ""


def disconnect_wifi_dev():
    if not nm_running():
        return ""
    states = get_nm_dev_states()
    for dev, info in states.items():
        if dev.startswith("wl") and info["state"] in ("connected", "connecting"):
            subprocess.run(["nmcli", "dev", "disconnect", dev], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5.0)
            time.sleep(0.2)
    return ""


def get_networks(error_msg="", needs_pw_ssid=""):
    items = []
    has_nm = nm_running()
    nm_states = get_nm_dev_states() if has_nm else {}
    saved_wifi = get_saved_wifi_profiles() if has_nm else {}
    wifi_blocked = get_wifi_rfkill_blocked()
    _, gateway = get_default_route()
    dns = get_dns_servers()

    try:
        out = subprocess.check_output(["ip", "-j", "addr"], text=True, stderr=subprocess.DEVNULL, timeout=1.5)
        ifaces = json.loads(out)
        for iface in ifaces:
            name = iface.get("ifname", "")
            if name == "lo":
                continue
            oper = iface.get("operstate", "DOWN").upper()
            flags = iface.get("flags", [])
            is_up = ("UP" in flags) and (oper in ("UP", "UNKNOWN"))
            mac = iface.get("address", "")

            ipv4 = ""
            for a in iface.get("addr_info", []):
                if a.get("family") == "inet":
                    ipv4 = a.get("local", "")
                    break

            if name.startswith("en") or name.startswith("eth"):
                nm_info = nm_states.get(name, {})
                nm_state = nm_info.get("state", "")
                link_spd = get_iface_speed(name)
                if has_nm and nm_state:
                    eth_active = nm_state in ("connected", "connecting")
                    if nm_state == "connected":
                        subtitle = f"Connected • {ipv4}" if ipv4 else "Connected"
                    elif nm_state == "connecting":
                        subtitle = "Connecting..."
                    elif nm_state == "unavailable":
                        subtitle = "Cable Unplugged"
                    else:
                        subtitle = "Disconnected"
                else:
                    eth_active = bool(ipv4)
                    subtitle = f"Connected • {ipv4}" if ipv4 else ("Link Up (Unmanaged)" if is_up else "Disconnected / Down")

                items.append({
                    "id": name,
                    "title": f"Ethernet ({name})",
                    "subtitle": subtitle,
                    "icon": "󰌗",
                    "status": "Disable" if eth_active else "Enable",
                    "active": eth_active,
                    "type": "ethernet",
                    "security": "Wired",
                    "hasSecret": True,
                    "saved": True,
                    "signal": 100 if eth_active else 0,
                    "band": link_spd or "Wired",
                    "rate": link_spd,
                    "ipv4": ipv4,
                    "gateway": gateway if eth_active else "",
                    "dns": dns if eth_active else "",
                    "mac": mac,
                })
            elif name.startswith("wl"):
                radio_on = not wifi_blocked
                nm_info = nm_states.get(name, {})
                nm_conn = nm_info.get("connection", "")
                if not radio_on:
                    subtitle = "Radio Off"
                    status = "Enable"
                    icon = "󰤭"
                elif ipv4:
                    subtitle = f"{nm_conn + ' • ' if nm_conn else 'Connected • '}{ipv4}"
                    status = "Disable"
                    icon = "󰤨"
                elif not has_nm:
                    subtitle = "NetworkManager inactive"
                    status = "Disable"
                    icon = "󰤯"
                else:
                    subtitle = "Enabled • Disconnected" if "UP" in flags else "Enabled • Standby"
                    status = "Disable"
                    icon = "󰤯"

                items.append({
                    "id": name,
                    "title": f"Wi-Fi ({name})",
                    "subtitle": subtitle,
                    "icon": icon,
                    "status": status,
                    "active": radio_on,
                    "type": "wifi",
                    "security": "",
                    "hasSecret": True,
                    "saved": True,
                    "signal": 0,
                    "band": "",
                    "rate": "",
                    "ipv4": ipv4,
                    "gateway": gateway if ipv4 else "",
                    "dns": dns if ipv4 else "",
                    "mac": mac,
                })
    except Exception:
        pass

    if has_nm and not wifi_blocked:
        try:
            nm_out = subprocess.check_output(
                ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY,FREQ,RATE", "dev", "wifi", "list", "--rescan", "no"],
                text=True,
                stderr=subprocess.DEVNULL,
                timeout=2.0,
            )
            seen = set()
            wifi_rows = []
            for line in nm_out.splitlines():
                parts = line.split(":")
                if len(parts) >= 4:
                    in_use = (parts[0].strip() == "*")
                    ssid = parts[1].strip()
                    sig_raw = parts[2].strip()
                    sig_int = int(sig_raw) if sig_raw.isdigit() else 0
                    sec = parts[3].strip() or "Open"
                    freq = parts[4].strip() if len(parts) > 4 else ""
                    rate = (parts[5].strip() if len(parts) > 5 else "").replace("Mbit/s", "Mbps")
                    if not ssid or ssid in seen:
                        continue
                    seen.add(ssid)
                    is_open = (sec.lower() in ("open", "--", ""))
                    prof = saved_wifi.get(ssid)
                    is_saved = bool(prof and prof.get("has_secret"))
                    has_secret = is_open or is_saved
                    band = freq_to_band(freq)
                    wifi_rows.append({
                        "id": ssid,
                        "title": ssid,
                        "subtitle": f"{sec} • {sig_int}%" + (f" • {band}" if band else ""),
                        "icon": wifi_signal_icon(sig_int),
                        "status": "Disconnect" if in_use else "Connect",
                        "active": in_use,
                        "type": "ssid",
                        "security": "Open" if is_open else sec,
                        "hasSecret": has_secret,
                        "saved": is_saved,
                        "signal": sig_int,
                        "band": band,
                        "rate": rate,
                        "ipv4": "",
                        "gateway": gateway if in_use else "",
                        "dns": dns if in_use else "",
                        "mac": "",
                    })
            wifi_rows.sort(key=lambda r: (0 if r["active"] else 1, 0 if r["saved"] else 1, -r["signal"], r["title"].lower()))
            items.extend(wifi_rows)
        except Exception:
            pass

    print(json.dumps({
        "items": items,
        "error": error_msg,
        "needsPasswordSsid": needs_pw_ssid,
    }))


if __name__ == "__main__":
    err_msg = ""
    pw_ssid = ""
    if len(sys.argv) > 1:
        cmd = sys.argv[1]
        if cmd == "telemetry":
            get_telemetry()
            sys.exit(0)
        elif cmd == "probe":
            run_probe()
            sys.exit(0)
        elif cmd == "on":
            set_wifi_radio(True)
        elif cmd == "off":
            set_wifi_radio(False)
        elif cmd == "toggle":
            set_wifi_radio(get_wifi_rfkill_blocked())
        elif cmd == "eth_on" and len(sys.argv) > 2:
            err_msg = set_ethernet_state(sys.argv[2], True)
        elif cmd == "eth_off" and len(sys.argv) > 2:
            err_msg = set_ethernet_state(sys.argv[2], False)
        elif cmd == "rescan" and nm_running():
            subprocess.run(["nmcli", "dev", "wifi", "rescan"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=4.0)
        elif cmd == "connect" and len(sys.argv) > 2:
            target_ssid = sys.argv[2]
            pw = sys.argv[3] if len(sys.argv) > 3 else ""
            err_msg, needs_pw = connect_wifi(target_ssid, pw)
            if needs_pw:
                pw_ssid = target_ssid
        elif cmd == "forget" and len(sys.argv) > 2:
            err_msg = forget_wifi(sys.argv[2])
        elif cmd == "disconnect":
            err_msg = disconnect_wifi_dev()
    get_networks(err_msg, pw_ssid)
