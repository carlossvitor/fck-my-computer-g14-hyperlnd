"""Read Hyprland outputs and manage a reversible mode preview for the Folio."""
import fcntl
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from uuid import uuid4

MODE = re.compile(r"([1-9][0-9]*)x([1-9][0-9]*)@([0-9]+(?:\.[0-9]+)?)")
BACKLIGHT = ["brightnessctl", "-d", "amdgpu_bl1"]
SCALES = (1, 1.25, 1.5, 1.75, 2, 2.5, 3)
PREVIEW_SECONDS = 15


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True, timeout=4).stdout.strip()


def monitors():
    result = []
    for output in json.loads(run("hyprctl", "-j", "monitors", "all")):
        name = output["name"]
        if not re.fullmatch(r"[A-Za-z0-9_.-]+", name):
            continue
        active = not output.get("disabled", False) and output["width"] > 0 and output["height"] > 0
        mode = f'{output["width"]}x{output["height"]}@{output["refreshRate"]}' if active else ""
        result.append({
            "name": name, "mode": mode, "scale": output["scale"], "active": active,
            "description": output.get("description", ""),
            "width": output["width"], "height": output["height"],
            "x": output.get("x", 0), "y": output.get("y", 0),
            "transform": output.get("transform", 0),
            "modes": [
                m.removesuffix("Hz") for m in output.get("availableModes", [])
                if MODE.fullmatch(m.removesuffix("Hz"))
            ],
        })
    return result


def supported_scales(mode):
    width, height, _ = MODE.fullmatch(mode).groups()
    return [scale for scale in SCALES if int(width) % scale == 0 and int(height) % scale == 0]


def runtime_dir():
    instance = os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", instance):
        raise ValueError("Instância Hyprland inválida.")
    directory = Path(os.environ["XDG_RUNTIME_DIR"]) / f"folio-g14-display-{instance}"
    directory.mkdir(mode=0o700, exist_ok=True)
    return directory


def read_preview(directory):
    try:
        return json.loads((directory / "preview").read_text())
    except FileNotFoundError:
        return None


def snapshot(directory):
    try:
        brightness = int(run(*BACKLIGHT, "-m", "info").split(",")[3].rstrip("%"))
    except (OSError, subprocess.SubprocessError, ValueError, IndexError):
        brightness = None
    pending = read_preview(directory)
    if pending:
        pending["seconds"] = max(0, math.ceil(pending.pop("deadline") - time.monotonic()))
    error_file = directory / "error"
    error = error_file.read_text().strip() if error_file.exists() else ""
    print(json.dumps({"outputs": monitors(), "brightness": brightness, "preview": pending, "error": error}))


def apply(name, mode, scale, transform=None, position=None):
    rule = f'output = "{name}", mode = "{mode}", scale = {scale}'
    if transform is not None:
        rule += f", transform = {transform}"
    if position is not None:
        rule += f', position = "{position[0]}x{position[1]}"'
    rule = "hl.monitor({" + rule + "})"
    if run("hyprctl", "eval", rule) != "ok":
        raise ValueError("O Hyprland recusou o modo de tela.")


def same_mode(requested, actual):
    left = MODE.fullmatch(requested)
    right = MODE.fullmatch(actual)
    return (left and right and left.groups()[:2] == right.groups()[:2]
            and abs(float(left[3]) - float(right[3])) < 0.02)


def preview(directory, name, mode, scale_text, *geometry):
    transform = int(geometry[0]) if geometry else None
    position = tuple(map(int, geometry[1:])) if len(geometry) == 3 else None
    if transform is not None and not 0 <= transform <= 7:
        raise ValueError("Rotação inválida.")
    if position is not None and any(abs(value) > 30000 for value in position):
        raise ValueError("Posição inválida.")
    with (directory / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        previous = next((output for output in monitors() if output["name"] == name and output["active"]), None)
        scale = float(scale_text)
        if not previous or not MODE.fullmatch(previous["mode"]):
            raise ValueError("A tela não está ativa.")
        if mode not in previous["modes"] and mode != previous["mode"]:
            raise ValueError("O modo não está disponível para esta tela.")
        if scale not in supported_scales(mode) and scale != previous["scale"]:
            raise ValueError("Escala incompatível com a resolução.")
        if not math.isfinite(scale) or not 0.1 <= scale <= 10:
            raise ValueError("Escala inválida.")
        token = uuid4().hex
        response = directory / f"response-{token}"
        confirmed = False
        try:
            if geometry:
                apply(name, mode, scale, transform, position)
            else:
                apply(name, mode, scale)
            deadline = time.monotonic() + PREVIEW_SECONDS
            temporary = directory / "preview.tmp"
            temporary.write_text(json.dumps({"name": name, "deadline": deadline, "token": token}))
            temporary.replace(directory / "preview")
            while time.monotonic() < deadline:
                if response.exists():
                    if response.read_text() == "keep":
                        actual = next((output for output in monitors() if output["name"] == name), None)
                        confirmed = bool(actual and actual["active"] and same_mode(mode, actual["mode"])
                                         and abs(actual["scale"] - scale) < 0.01
                                         and (transform is None or actual["transform"] == transform)
                                         and (position is None or (actual["x"], actual["y"]) == position))
                        if not confirmed:
                            raise ValueError("O Hyprland não aplicou o modo ou a escala solicitada.")
                    break
                time.sleep(0.2)
        finally:
            try:
                if not confirmed:
                    if geometry:
                        old_position = (previous["x"], previous["y"]) if position is not None else None
                        apply(name, previous["mode"], previous["scale"], previous["transform"], old_position)
                    else:
                        apply(name, previous["mode"], previous["scale"])
            finally:
                (directory / "preview").unlink(missing_ok=True)
                response.unlink(missing_ok=True)


def main(action, *args):
    directory = runtime_dir()
    if action == "snapshot":
        snapshot(directory)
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
            raise ValueError(started.stderr.strip() or "Não foi possível iniciar a prévia de tela.")
        for _ in range(40):
            if read_preview(directory):
                break
            if error_file.exists():
                raise ValueError(error_file.read_text().strip())
            time.sleep(0.05)
        else:
            raise ValueError("A prévia de tela demorou para iniciar.")
    elif action == "preview":
        preview(directory, *args)
    elif action in ("keep", "revert"):
        pending = read_preview(directory)
        if pending and args == (pending["token"],) and time.monotonic() < pending["deadline"]:
            temporary = directory / f"response.{os.getpid()}"
            temporary.write_text(action)
            temporary.replace(directory / f'response-{pending["token"]}')
    elif action == "brightness":
        percent = int(args[0])
        if not 5 <= percent <= 100:
            raise ValueError("Brilho fora do intervalo de 5 a 100%.")
        run(*BACKLIGHT, "set", f"{percent}%")
    else:
        raise ValueError("Operação desconhecida.")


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
