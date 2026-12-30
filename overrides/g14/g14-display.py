"""Read Hyprland outputs and manage a reversible mode preview for the Folio."""
import fcntl
import json
import math
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
import time
from uuid import uuid4

MODE = re.compile(r"([1-9][0-9]*)x([1-9][0-9]*)@([0-9]+(?:\.[0-9]+)?)")
SCALES = (1, 1.25, 1.5, 1.75, 2, 2.5, 3)
PREVIEW_SECONDS = 15
HYBRID_MODE = "1650x1200@119.95"
HYBRID_MODELINE = "modeline 652.264 1650 2912 2920 2980 1200 1808 1816 1824 -hsync -vsync"
SCALING_PLUGIN = Path.home() / "Projects/folio-screen-scaling/scaling-lua.so"
ULTIMATE_MODE = "1650x1200@120.00"
ULTIMATE_NATIVE = "2880x1800@120.00"
ULTIMATE_PLUGIN = SCALING_PLUGIN.with_name("logical.so")
ULTIMATE_SHADER = SCALING_PLUGIN.with_name("logical.frag")


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True, timeout=4).stdout.strip()


def ultimate_shader_active():
    option = json.loads(run("hyprctl", "-j", "getoption", "decoration:screen_shader"))
    return option.get("str") == str(ULTIMATE_SHADER)


def monitors():
    result = []
    for output in json.loads(run("hyprctl", "-j", "monitors", "all")):
        name = output["name"]
        if not re.fullmatch(r"[A-Za-z0-9_.-]+", name):
            continue
        active = not output.get("disabled", False) and output["width"] > 0 and output["height"] > 0
        mode = f'{output["width"]}x{output["height"]}@{output["refreshRate"]}' if active else ""
        modes = [
            m.removesuffix("Hz") for m in output.get("availableModes", [])
            if MODE.fullmatch(m.removesuffix("Hz"))
        ]
        if (active and name == "eDP-1" and SCALING_PLUGIN.is_file()
                and not any(same_mode(HYBRID_MODE, item) for item in modes)):
            modes.append(HYBRID_MODE)
        result.append({
            "name": name, "mode": mode, "scale": output["scale"], "active": active,
            "description": output.get("description", ""),
            "identity": name if name.startswith("eDP-") or not output.get("serial")
            else " ".join(str(output.get(field, "")) for field in ("make", "model", "serial")),
            "width": output["width"], "height": output["height"],
            "x": output.get("x", 0), "y": output.get("y", 0),
            "transform": output.get("transform", 0),
            "modes": modes,
        })
    active_outputs = [output for output in result if output["active"]]
    if len(active_outputs) == 1 and active_outputs[0]["name"] == "eDP-2":
        output = active_outputs[0]
        if output["transform"] == 0 and any(same_mode(ULTIMATE_NATIVE, mode) for mode in output["modes"]):
            if ULTIMATE_PLUGIN.is_file() and ULTIMATE_SHADER.is_file():
                output["modes"].append(ULTIMATE_MODE)
                output["logicalMode"] = ULTIMATE_MODE
        if output["scale"] == 1 and same_mode(ULTIMATE_NATIVE, output["mode"]) and ultimate_shader_active():
            output.update(mode=ULTIMATE_MODE, width=1650, height=1200)
    return result


def supported_scales(mode):
    width, height, _ = MODE.fullmatch(mode).groups()
    return [scale for scale in SCALES if int(width) % scale == 0 and int(height) % scale == 0]


def runtime_dir():
    instance = os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", instance):
        raise ValueError("Invalid Hyprland instance.")
    directory = Path(os.environ["XDG_RUNTIME_DIR"]) / f"folio-g14-display-{instance}"
    directory.mkdir(mode=0o700, exist_ok=True)
    return directory


def read_preview(directory):
    try:
        return json.loads((directory / "preview").read_text())
    except FileNotFoundError:
        return None


def backlight(outputs):
    devices = Path("/sys/class/backlight")
    for output in outputs:
        if not output["active"] or not output["name"].startswith("eDP-"):
            continue
        for connector in Path("/sys/class/drm").glob("card*-" + output["name"]):
            if (connector / "status").read_text().strip() != "connected":
                continue
            card = connector.name.split("-", 1)[0]
            gpu = (connector.parent / card / "device").resolve()
            for device in devices.iterdir():
                if device.resolve().is_relative_to(gpu):
                    return ["brightnessctl", "-d", device.name]
        prefix = {"eDP-1": "amdgpu_bl", "eDP-2": "nvidia_"}.get(output["name"])
        if prefix:
            device = next(iter(sorted(devices.glob(prefix + "*"))), None)
            if device:
                return ["brightnessctl", "-d", device.name]
    raise ValueError("The active built-in display has no brightness control.")


def snapshot(directory):
    outputs = monitors()
    try:
        brightness = int(run(*backlight(outputs), "-m", "info").split(",")[3].rstrip("%"))
    except (OSError, subprocess.SubprocessError, ValueError, IndexError):
        brightness = None
    pending = read_preview(directory)
    if pending:
        pending["seconds"] = max(0, math.ceil(pending.pop("deadline") - time.monotonic()))
    error_file = directory / "error"
    error = error_file.read_text().strip() if error_file.exists() else ""
    print(json.dumps({"outputs": outputs, "brightness": brightness, "preview": pending, "error": error}))


def evaluate(rule):
    try:
        result = run("hyprctl", "eval", rule)
    except subprocess.CalledProcessError as error:
        message = (error.stderr or error.stdout or "").strip()
        raise ValueError(message or "Hyprland rejected the display change.") from error
    if result != "ok":
        raise ValueError(result or "Hyprland rejected the display change.")


def apply(name, mode, scale, transform, position):
    logical = name == "eDP-2" and same_mode(ULTIMATE_MODE, mode)
    if name == "eDP-2":
        if logical:
            if scale != 1 or transform != 0:
                raise ValueError("Use 100% scale and 0° rotation in stretched mode.")
            probe = 'assert(hl.plugin.folio_desktop and hl.plugin.folio_desktop.resize, "Display stretching plugin unavailable.")'
            try:
                evaluate(probe)
            except ValueError:
                result = run("hyprctl", "plugin", "load", str(ULTIMATE_PLUGIN))
                if result != "ok":
                    raise ValueError(result or "Could not load the display stretching plugin.")
                evaluate(probe)
            mode = ULTIMATE_NATIVE
        elif ultimate_shader_active():
            evaluate("if hl.plugin.folio_desktop then hl.plugin.folio_desktop.resize(false) end")
            run("hyprctl", "reload")
    stretch = name == "eDP-1" and same_mode(HYBRID_MODE, mode)
    if stretch:
        evaluate(f"if not hl.plugin.folio_screen then hl.plugin.load({json.dumps(str(SCALING_PLUGIN))}) end")
        mode = HYBRID_MODELINE
    elif name == "eDP-1":
        current = next((item for item in monitors() if item["name"] == name), None)
        if current and same_mode(HYBRID_MODE, current["mode"]):
            evaluate('if hl.plugin.folio_screen then pcall(hl.plugin.folio_screen.scaling, "aspect") end')
            # Reload removes the temporary modeline before installing a standard mode.
            run("hyprctl", "reload")
    rule = (
        f'hl.monitor({{output = "{name}", mode = "{mode}", scale = {scale}, '
        f'transform = {transform}, position = "{position[0]}x{position[1]}"}})'
    )
    evaluate(rule)
    if logical:
        evaluate(
            "hl.config({cursor={no_hardware_cursors=1},debug={damage_tracking=0},"
            f"render={{direct_scanout=0}},decoration={{screen_shader={json.dumps(str(ULTIMATE_SHADER))}}}}})"
            "\nhl.plugin.folio_desktop.resize(true)"
        )
    if stretch:
        for attempt in range(5):
            current = next((item for item in monitors() if item["name"] == name), None)
            if current and same_mode(HYBRID_MODE, current["mode"]):
                break
            time.sleep(0.1)
        evaluate('hl.plugin.folio_screen.scaling("full")')


def same_mode(requested, actual):
    left = MODE.fullmatch(requested)
    right = MODE.fullmatch(actual)
    return (left and right and left.groups()[:2] == right.groups()[:2]
            and abs(float(left[3]) - float(right[3])) < 0.02)


def settings_file():
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
    return state / "folio-g14" / "displays.json"


def saved_displays():
    try:
        return json.loads(settings_file().read_text())
    except FileNotFoundError:
        return {}


def save_display(identity, mode, scale, transform, position):
    path = settings_file()
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (path.parent / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        profiles = saved_displays()
        profiles[identity] = [mode, scale, transform, position]
        temporary = path.with_suffix(".tmp")
        temporary.write_text(json.dumps(profiles, indent=2) + "\n")
        temporary.replace(path)


def restore_displays(directory):
    with (directory / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        profiles = saved_displays()
        if not profiles:
            return
        for output in monitors():
            profile = profiles.get(output["identity"])
            if not output["active"] or not profile:
                continue
            mode, scale, transform, position = profile
            available_mode = next((item for item in output["modes"] if same_mode(mode, item)), None)
            if not available_mode or not isinstance(scale, (int, float)) or not 0.1 <= scale <= 10:
                continue
            if not isinstance(transform, int) or not 0 <= transform <= 7:
                continue
            if len(position) != 2 or any(not isinstance(value, int) or abs(value) > 30000 for value in position):
                continue
            if (same_mode(mode, output["mode"]) and abs(scale - output["scale"]) < 0.01
                    and transform == output["transform"] and position == [output["x"], output["y"]]):
                continue
            try:
                apply(output["name"], available_mode, scale, transform, position)
            except (ValueError, OSError, subprocess.SubprocessError) as error:
                print(f'{output["name"]}: {error}', file=sys.stderr)


def watch_displays(directory):
    socket_path = directory.parent / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"] / ".socket2.sock"
    with socket.socket(socket.AF_UNIX) as connection:
        connection.connect(str(socket_path))
        restore_displays(directory)
        with connection.makefile() as events:
            for line in events:
                if line.partition(">>")[0] in {"monitoraddedv2", "configreloaded"}:
                    restore_displays(directory)


def preview(directory, name, mode, scale_text, *geometry):
    transform = int(geometry[0]) if geometry else None
    position = tuple(map(int, geometry[1:])) if len(geometry) == 3 else None
    if transform is not None and not 0 <= transform <= 7:
        raise ValueError("Invalid rotation.")
    if position is not None and any(abs(value) > 30000 for value in position):
        raise ValueError("Invalid position.")
    with (directory / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        previous = next((output for output in monitors() if output["name"] == name and output["active"]), None)
        scale = float(scale_text)
        if not previous or not MODE.fullmatch(previous["mode"]):
            raise ValueError("The display is inactive.")
        if mode not in previous["modes"] and mode != previous["mode"]:
            raise ValueError("This mode is unavailable for this display.")
        if scale not in supported_scales(mode) and scale != previous["scale"]:
            raise ValueError("The scale is incompatible with this resolution.")
        if not math.isfinite(scale) or not 0.1 <= scale <= 10:
            raise ValueError("Invalid scale.")
        old_position = (previous["x"], previous["y"])
        if position is None:
            position = old_position
        if transform is None:
            transform = previous["transform"]
        token = uuid4().hex
        response = directory / f"response-{token}"
        confirmed = False
        try:
            apply(name, mode, scale, transform, position)
            deadline = time.monotonic() + PREVIEW_SECONDS
            temporary = directory / "preview.tmp"
            temporary.write_text(json.dumps({"name": name, "deadline": deadline, "token": token}))
            temporary.replace(directory / "preview")
            while time.monotonic() < deadline:
                if response.exists():
                    if response.read_text() == "keep":
                        actual = next((output for output in monitors() if output["name"] == name), None)
                        applied = bool(actual and actual["active"] and same_mode(mode, actual["mode"])
                                         and abs(actual["scale"] - scale) < 0.01
                                         and actual["transform"] == transform
                                         and (actual["x"], actual["y"]) == position)
                        if not applied:
                            raise ValueError("Hyprland could not apply the requested display change.")
                        save_display(previous["identity"], mode, scale, transform, position)
                        confirmed = True
                    break
                time.sleep(0.2)
        finally:
            try:
                if not confirmed:
                    apply(name, previous["mode"], previous["scale"], previous["transform"], old_position)
            finally:
                (directory / "preview").unlink(missing_ok=True)
                response.unlink(missing_ok=True)


def main(action, *args):
    directory = runtime_dir()
    if action == "snapshot":
        snapshot(directory)
    elif action == "watch":
        watch_displays(directory)
    elif action == "test":
        # A transient user service owns the timer beyond a Quickshell restart.
        # Pass the session variables explicitly so hyprctl reaches this session.
        error_file = directory / "error"
        error_file.unlink(missing_ok=True)
        signature = os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
        runtime = os.environ["XDG_RUNTIME_DIR"]
        started = subprocess.run([
            "systemd-run", "--user", "--quiet", "--collect",
            f"--setenv=HYPRLAND_INSTANCE_SIGNATURE={signature}",
            f"--setenv=XDG_RUNTIME_DIR={runtime}",
            f"--setenv=PATH={os.environ.get('PATH', '/usr/bin:/bin')}",
            sys.executable, str(Path(__file__).resolve()), "preview", *args,
        ], capture_output=True, text=True, timeout=4)
        if started.returncode:
            raise ValueError(started.stderr.strip() or "Could not start the display preview.")
        for _ in range(40):
            if read_preview(directory):
                break
            if error_file.exists():
                raise ValueError(error_file.read_text().strip())
            time.sleep(0.05)
        else:
            raise ValueError("The display preview timed out.")
    elif action == "preview":
        preview(directory, *args)
    elif action in ("keep", "revert", "revert-preview"):
        pending = read_preview(directory)
        if pending and time.monotonic() < pending["deadline"]:
            if action == "revert-preview" and not args:
                action = "revert"
            elif args != (pending["token"],) or action == "revert-preview":
                return
            temporary = directory / f"response.{os.getpid()}"
            temporary.write_text(action)
            temporary.replace(directory / f'response-{pending["token"]}')
    elif action == "brightness":
        value = args[0]
        if value not in ("5%+", "5%-") and (not value.isdecimal() or not 5 <= int(value) <= 100):
            raise ValueError("Brightness must be between 5% and 100%.")
        run(*backlight(monitors()), "--min-value=1", "set", value if "%" in value else f"{value}%")
    else:
        raise ValueError("Unknown operation.")


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except (KeyError, OSError, ValueError, subprocess.SubprocessError) as error:
        if len(sys.argv) > 1 and sys.argv[1] == "preview":
            try:
                (runtime_dir() / "error").write_text(str(error))
            except (KeyError, OSError, ValueError):
                pass
        print(error, file=sys.stderr)
        sys.exit(1)
