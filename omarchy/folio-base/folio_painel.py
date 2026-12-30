#!/usr/bin/env python3
import argparse
from datetime import date, datetime, timedelta
import json
import math
import os
from pathlib import Path
import re
import tempfile
import time
from urllib.parse import urlencode
from urllib.request import urlopen

HOME = Path.home()
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "folio-dashboard"
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
DEADLINE = re.compile(r"📅\s*(\d{4}-\d{2}-\d{2})")
TASK = re.compile(r"^\s*[-*+] \[([ xX])\]\s+(.+)$")
PRIORITY = {"⏫": "Highest", "🔺": "High", "🔼": "Medium", "🔽": "Low", "⏬": "Lowest"}
SUFFIX = re.compile(r"\s[📅⏳🛫➕✅❌🔁⏫🔺🔼🔽⏬🆔⛔🏁]")


def read_json(path):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return {}


def cache_json(name, value):
    CACHE.mkdir(parents=True, exist_ok=True, mode=0o700)
    with tempfile.NamedTemporaryFile(mode="w", dir=CACHE, delete=False) as file:
        try:
            json.dump(value, file, ensure_ascii=False, allow_nan=False)
            file.flush()
            Path(file.name).replace(CACHE / name)
        finally:
            Path(file.name).unlink(missing_ok=True)


def weather():
    cached = read_json(CACHE / "weather.json")
    now = int(time.time())
    if cached.get("current") and now - cached.get("updated", 0) < 900:
        return cached
    query = urlencode({
        "latitude": -9.6658,
        "longitude": -35.7353,
        "current": "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m",
        "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max",
        "forecast_days": 5,
        "timezone": "America/Maceio",
    })
    try:
        with urlopen("https://api.open-meteo.com/v1/forecast?" + query, timeout=6) as response:
            result = json.load(response)
        if not result.get("current") or not result.get("daily"):
            raise ValueError("No forecast data")
        result["updated"] = now
        cache_json("weather.json", result)
        return result
    except (OSError, ValueError):
        return {**cached, "stale": True} if cached.get("current") else {}


def codex_rate_limits(path):
    # Read the end first so polling normally reads only one block.
    try:
        with path.open("rb") as file:
            position = file.seek(0, os.SEEK_END)
            trailing = b""
            while position:
                size = min(position, 65536)
                position -= size
                file.seek(position)
                lines = (file.read(size) + trailing).split(b"\n")
                trailing = lines.pop(0) if position else b""
                for line in reversed(lines):
                    if b'"token_count"' not in line or b'"rate_limits"' not in line:
                        continue
                    try:
                        event = json.loads(line)
                        payload = event.get("payload") or {}
                        limits = payload.get("rate_limits")
                        observed = datetime.fromisoformat(event["timestamp"]).timestamp()
                    except (ValueError, KeyError, TypeError, AttributeError, OverflowError):
                        continue
                    if (event.get("type") == "event_msg" and payload.get("type") == "token_count"
                            and isinstance(limits, dict) and limits.get("limit_id") == "codex"):
                        return observed, limits
    except OSError:
        pass
    return 0, {}


def quota():
    now = time.time()
    codex_home = Path(os.environ.get("CODEX_HOME") or HOME / ".codex").expanduser()
    cutoff = now - 7 * 24 * 60 * 60
    candidates = []
    for day in range(8):
        directory = codex_home / "sessions" / (date.today() - timedelta(days=day)).strftime("%Y/%m/%d")
        for path in directory.glob("rollout-*.jsonl"):
            try:
                modified = path.stat().st_mtime
            except OSError:
                continue
            if modified >= cutoff:
                candidates.append((modified, path))

    observed, limits = 0, {}
    for modified, path in sorted(candidates, reverse=True):
        if modified < observed:
            break
        timestamp, snapshot = codex_rate_limits(path)
        if timestamp > observed:
            observed, limits = timestamp, snapshot

    windows = {}
    window_ids = {300: "five_hour", 10080: "seven_day"}
    for slot in ("primary", "secondary"):
        item = limits.get(slot)
        if not isinstance(item, dict):
            continue
        duration = item.get("window_minutes")
        used = item.get("used_percent")
        reset = item.get("resets_at")
        if (type(duration) is int and duration in window_ids
                and type(used) in (int, float) and math.isfinite(used) and 0 <= used <= 100
                and type(reset) is int and reset > now):
            windows[window_ids[duration]] = {"used": used, "reset": reset}
    return {"windows": windows, "updated": int(observed) if windows else 0}


def number(path):
    try:
        return int(path.read_text().strip())
    except (OSError, ValueError):
        return None


def text(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def cpu_ticks():
    fields = list(map(int, text(Path("/proc/stat")).splitlines()[0].split()[1:9]))
    return sum(fields), fields[3] + fields[4]


def network_bytes():
    received = sent = 0
    for line in text(Path("/proc/net/dev")).splitlines()[2:]:
        name, values = line.split(":", 1)
        if name.strip() != "lo":
            fields = values.split()
            received += int(fields[0])
            sent += int(fields[8])
    return received, sent


def sensor_temperatures():
    sensors = []
    for hwmon in Path("/sys/class/hwmon").glob("hwmon*"):
        name = text(hwmon / "name")
        if name not in {"k10temp", "zenpower", "coretemp", "cpu_thermal"}:
            continue
        for path in hwmon.glob("temp*_input"):
            raw = number(path)
            if raw is not None:
                sensors.append(raw / 1000)
    return max(sensors, default=None)


def graphics():
    # On the G14, prefer the AMD driving the internal display. Avoid probing
    # a sleeping GPU and never launch nvidia-smi just to fill the dashboard.
    outputs = sorted(Path("/sys/class/drm").glob("card*-eDP-*"))
    preferred = [path.name.split("-", 1)[0] for path in outputs]
    cards = sorted(
        (card for card in Path("/sys/class/drm").glob("card*") if re.fullmatch(r"card\d+", card.name)),
        key=lambda card: (card.name not in preferred, card.name),
    )
    for card in cards:
        dev = card / "device"
        if text(dev / "vendor") != "0x1002":
            continue
        if text(dev / "power/runtime_status") not in {"active", "unsupported", ""}:
            continue
        usage = number(dev / "gpu_busy_percent")
        temperatures = [number(path) for path in dev.glob("hwmon/hwmon*/temp1_input")]
        degrees = next((raw / 1000 for raw in temperatures if raw is not None), None)
        return {"usage": usage, "temperature": degrees, "name": "AMD · GPU integrada" if card.name in preferred else "AMD"}
    return {"usage": None, "temperature": None, "name": "GPU unavailable"}


def metrics():
    total_before, idle_before = cpu_ticks()
    rx_before, tx_before = network_bytes()
    start = time.monotonic()
    time.sleep(0.18)
    total, idle = cpu_ticks()
    rx, tx = network_bytes()
    elapsed = time.monotonic() - start
    mem = {}
    for line in text(Path("/proc/meminfo")).splitlines():
        name, value = line.split(":", 1)
        mem[name] = int(value.split()[0])
    used = mem["MemTotal"] - mem["MemAvailable"]
    swap_used = mem["SwapTotal"] - mem["SwapFree"]
    return {
        "cpu": {"usage": round(100 * (1 - (idle - idle_before) / max(1, total - total_before))),
                "temperature": sensor_temperatures(), "threads": os.cpu_count()},
        "ram": {"usage": round(100 * used / mem["MemTotal"]), "used": used / 1048576,
                "total": mem["MemTotal"] / 1048576, "swap": swap_used / 1048576},
        "gpu": graphics(),
        "uptime": int(float(text(Path("/proc/uptime")).split()[0])),
        "network": {"down": max(0, rx - rx_before) / elapsed, "up": max(0, tx - tx_before) / elapsed},
    }


def find_vault():
    configured = os.environ.get("FOLIO_OBSIDIAN_VAULT")
    if configured:
        path = Path(configured).expanduser()
        return path if path.is_dir() else None
    vaults = read_json(CONFIG / "obsidian/obsidian.json").get("vaults", {})
    paths = [Path(value["path"]) for value in vaults.values()
             if isinstance(value.get("path"), str) and Path(value["path"]).is_dir()]
    taskforge = [path for path in paths if (path / "Task/TaskForge.md").is_file()]
    if len(taskforge) == 1:
        return taskforge[0]
    return paths[0] if len(paths) == 1 else None


def read_tasks(source):
    entries = []
    today = date.today().isoformat()
    for line in text(source).splitlines():
        match = TASK.match(line)
        if not match or match[1].lower() == "x":
            continue
        body = match[2]
        due = DEADLINE.search(body)
        priority = next((label for symbol, label in PRIORITY.items() if symbol in body), "")
        title = SUFFIX.split(body, maxsplit=1)[0].strip()
        deadline = due[1] if due else ""
        if not deadline:
            group = "No due date"
        elif deadline < today:
            group = "Overdue"
        elif deadline == today:
            group = "Today"
        else:
            group = "Upcoming"
        entries.append({"title": title, "due": deadline, "priority": priority, "group": group})
    return sorted(entries, key=lambda task: task["due"] or "9999-12-31")


def obsidian():
    vault = find_vault()
    if vault is None:
        return {}
    taskfile = vault / "Task/TaskForge.md"
    notes = []
    for folder, dirs, files in os.walk(vault, followlinks=False):
        dirs[:] = [name for name in dirs if not name.startswith(".")]
        for name in files:
            path = Path(folder) / name
            if name.startswith(".") or path.suffix.lower() != ".md" or path.is_symlink() or path == taskfile:
                continue
            try:
                notes.append({"title": path.stem, "path": str(path), "modified": int(path.stat().st_mtime)})
            except OSError:
                continue
    notes.sort(key=lambda note: note["modified"], reverse=True)
    return {
        "vault": str(vault), "notes": notes[:80],
        "taskfile": str(taskfile) if taskfile.is_file() else "",
        "tasks": read_tasks(taskfile) if taskfile.is_file() else [],
        "today": date.today().isoformat(),
    }


def main():
    commands = {"weather": weather, "metrics": metrics, "quota": quota, "obsidian": obsidian}
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=commands)
    args = parser.parse_args()
    data = commands[args.command]()
    print(json.dumps(data, ensure_ascii=False, allow_nan=False))


if __name__ == "__main__":
    main()
