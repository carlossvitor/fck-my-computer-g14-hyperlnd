#!/usr/bin/env python3
"""Lê o cofre local e salva as ações do painel do Folio."""

import argparse
from datetime import date, datetime
from fcntl import flock, LOCK_EX
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import NamedTemporaryFile
from uuid import uuid4

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "folio-obsidian"
TASK_FILE = "Task/TaskForge.md"
NOTES_FOLDER = "Notas rápidas"
PRIORITIES = {"": "Normal", "🔺": "Highest", "⏫": "High", "🔼": "Medium", "🔽": "Low", "⏬": "Lowest"}
TASK = re.compile(r"^(?P<prefix>[ \t]*[-*+] \[)(?P<status>[ xX])(?P<body>\]\s+.+)$")
DUE = re.compile(r"(?<=\s)📅[ \t]*(\d{4}-\d{2}-\d{2})")
PRIORITY = re.compile(r"(?<=\s)[🔺⏫🔼🔽⏬](?=\s|$)")
ANCHOR = re.compile(r"\s+\^[A-Za-z0-9-]+$")
FIRST_FIELD = re.compile(r"\s+[📅⏳🛫➕✅❌🔁⏫🔺🔼🔽⏬🆔⛔🏁]")


def json_file(path):
    try:
        result = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return result if isinstance(result, dict) else {}


def find_vault():
    configured = os.environ.get("FOLIO_OBSIDIAN_VAULT")
    if configured:
        path = Path(configured).expanduser()
        return path.resolve() if path.is_dir() else None
    available = set()
    locations = (
        CONFIG / "obsidian/obsidian.json",
        HOME / ".var/app/md.obsidian.Obsidian/config/obsidian/obsidian.json",
    )
    for location in locations:
        profiles = json_file(location).get("vaults", {})
        if not isinstance(profiles, dict):
            continue
        for item in profiles.values():
            if isinstance(item, dict) and isinstance(item.get("path"), str) and Path(item["path"]).is_dir():
                available.add(Path(item["path"]).resolve())
    taskforge = [path for path in available if (path / TASK_FILE).is_file()]
    if len(taskforge) == 1:
        return taskforge[0]
    return next(iter(available)) if len(available) == 1 else None


def note_path(vault, name):
    if not isinstance(name, str) or not name or Path(name).is_absolute():
        raise ValueError("Invalid note.")
    path = vault / name
    if path.is_symlink() or not path.resolve().is_relative_to(vault) or path.suffix != ".md" or not path.is_file():
        raise ValueError("A nota saiu do cofre ou foi movida.")
    return path


def task_path(vault):
    path = vault / TASK_FILE
    if path.is_symlink() or not path.is_file() or not path.resolve().is_relative_to(vault):
        raise ValueError("TaskForge is unavailable in this vault.")
    return path


def pins_path(vault):
    key = sha256(os.fsencode(vault)).hexdigest()[:16]
    return STATE / f"fixadas-{key}.json"


def atomic_write(path, content, expected=None):
    mode = path.stat().st_mode & 0o777 if path.exists() else 0o600
    with NamedTemporaryFile(dir=path.parent, delete=False) as file:
        staged = Path(file.name)
        try:
            file.write(content)
            file.flush()
            os.fsync(file.fileno())
            staged.chmod(mode)
            if expected is not None and path.read_bytes() != expected:
                raise ValueError("TaskForge changed while you were editing. Try again.")
            if expected is None and not path.exists():
                os.link(staged, path)
            else:
                staged.replace(path)
        finally:
            staged.unlink(missing_ok=True)


def task_rows(content, today):
    rows = []
    for i, line in enumerate(content.splitlines()):
        match = TASK.fullmatch(line)
        if not match or match["status"] != " ":
            continue
        body = match["body"][1:].strip()
        due_match = DUE.search(line)
        due = due_match[1] if due_match else ""
        priority = PRIORITY.search(line)
        group = "No due date"
        if due:
            group = "Overdue" if due < today else "Today" if due == today else "Upcoming"
        rows.append({
            "title": FIRST_FIELD.split(body, maxsplit=1)[0],
            "due": due,
            "priority": priority[0] if priority else "",
            "group": group,
            "recurring": "🔁" in line,
            "row": i,
            "token": sha256(line.encode()).hexdigest(),
        })
    return sorted(rows, key=lambda row: row["due"] or "9999-12-31")


def overview(vault):
    pinned = set(json_file(pins_path(vault)).get("notes", []))
    notes = []
    for folder, directories, names in os.walk(vault, followlinks=False):
        directories[:] = [item for item in directories if not item.startswith(".")]
        for name in names:
            path = Path(folder) / name
            if name.startswith(".") or path.suffix != ".md" or path.is_symlink() or path == vault / TASK_FILE:
                continue
            try:
                key = path.relative_to(vault).as_posix()
                notes.append({
                    "title": path.stem, "key": key, "path": str(path),
                    "updated": int(path.stat().st_mtime), "pinned": key in pinned,
                    "quick": key.startswith(NOTES_FOLDER + "/"),
                })
            except OSError:
                continue
    notes.sort(key=lambda item: (not item["pinned"], -item["updated"], item["key"]))
    result = {"vault": str(vault), "notes": notes[:100], "taskfile": "", "tasks": [], "priorities": PRIORITIES}
    try:
        path = task_path(vault)
        result["tasks"] = task_rows(path.read_bytes().decode("utf-8-sig"), date.today().isoformat())
        result["taskfile"] = str(path)
    except (OSError, ValueError, UnicodeError):
        pass
    return result


def new_note(vault, payload):
    content = payload.get("text", "")
    if not isinstance(content, str) or not content.strip() or len(content) > 12000:
        raise ValueError("Write a note of up to 12,000 characters.")
    text = content.strip()
    name = re.sub(r'[^\w -]', '', text.splitlines()[0]).strip()[:64] or "Quick note"
    folder = vault / NOTES_FOLDER
    if folder.is_symlink():
        raise ValueError("The quick notes folder is a symbolic link.")
    folder.mkdir(exist_ok=True)
    stamp = datetime.now().strftime("%Y-%m-%d %H-%M")
    path = folder / f"{name} · {stamp} · {uuid4().hex[:6]}.md"
    atomic_write(path, (text + "\n").encode())


def note_action(vault, payload, operation):
    path = note_path(vault, payload.get("key"))
    if operation == "pin":
        pins_file = pins_path(vault)
        pinned = set(json_file(pins_file).get("notes", []))
        pinned.symmetric_difference_update((path.relative_to(vault).as_posix(),))
        atomic_write(pins_file, json.dumps({"notes": sorted(pinned)}, ensure_ascii=False).encode())
    elif operation == "trash-note":
        if not path.relative_to(vault).as_posix().startswith(NOTES_FOLDER + "/"):
            raise ValueError("Use Obsidian to manage this note.")
        subprocess.run(["gio", "trash", "--", str(path)], check=True, timeout=8, capture_output=True)
    else:
        if shutil.which("wl-copy") is None:
            raise ValueError("wl-copy is not installed.")
        if path.stat().st_size > 1024 * 1024:
            raise ValueError("Open this note in Obsidian to copy it.")
        subprocess.run(["wl-copy", "--type", "text/plain;charset=utf-8"], input=path.read_bytes(),
                       check=True, timeout=8, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def task_fields(payload):
    priority = payload.get("priority", "")
    due = payload.get("due", "").strip()
    if priority not in PRIORITIES:
        raise ValueError("Select a valid priority.")
    if due:
        try:
            if date.fromisoformat(due).isoformat() != due:
                raise ValueError
        except ValueError:
            raise ValueError("Use the YYYY-MM-DD date format.") from None
    return priority, due


def modify_task(vault, payload, operation):
    path = task_path(vault)
    raw = path.read_bytes()
    content = raw.decode("utf-8-sig")
    ending = "\r\n" if "\r\n" in content else "\n"
    lines = content.splitlines(keepends=True)
    today = date.today().isoformat()

    if operation == "add-task":
        name = payload.get("title", "").strip()
        if not name or len(name) > 480 or len(name.splitlines()) != 1:
            raise ValueError("Enter a single-line title of up to 480 characters.")
        priority, due = task_fields(payload)
        suffix = (" 📅 " + due) if due else ""
        line = "- [ ] " + name + (" " + priority if priority else "") + " ➕ " + today + suffix
        if lines and not lines[-1].endswith(("\n", "\r")):
            lines[-1] += ending
        lines.append(line + ending)
    else:
        row = payload.get("row")
        if not isinstance(row, int) or row < 0 or row >= len(lines):
            raise ValueError("The task changed in Obsidian. Refresh and try again.")
        raw_line = lines[row]
        current = raw_line.rstrip("\r\n")
        newline = raw_line[len(current):]
        match = TASK.fullmatch(current)
        if not match or match["status"] != " " or sha256(current.encode()).hexdigest() != payload.get("token"):
            raise ValueError("The task changed in Obsidian. Refresh and try again.")
        if "🔁" in current:
            raise ValueError("Complete or edit the recurring task in Obsidian.")
        anchor = ANCHOR.search(current)
        suffix = (" " + anchor[0].strip()) if anchor else ""
        without_anchor = current[:anchor.start()] if anchor else current
        if operation == "complete-task":
            status_index = len(match["prefix"])
            updated = without_anchor[:status_index] + "x" + without_anchor[status_index + 1:]
            if not re.search(r"✅[ \t]*\d{4}-\d{2}-\d{2}", updated):
                updated += " ✅ " + today
            lines[row] = updated + suffix + newline
        elif operation == "change-task":
            priority, due = task_fields(payload)
            # Keep original tags, links and dates other than the deadline.
            updated = re.sub(r"[ \t]+" + PRIORITY.pattern, "", without_anchor)
            updated = re.sub(r"[ \t]+" + DUE.pattern, "", updated).rstrip()
            if priority:
                updated += " " + priority
            if due:
                updated += " 📅 " + due
            lines[row] = updated + suffix + newline
        else:
            prefix_width = len(current) - len(current.lstrip())
            if row + 1 < len(lines):
                following = lines[row + 1]
                if following.strip() and len(following) - len(following.lstrip()) > prefix_width:
                    raise ValueError("Open this task in Obsidian to remove it and its nested content.")
            del lines[row]

    updated = "".join(lines).encode("utf-8-sig" if raw.startswith(b"\xef\xbb\xbf") else "utf-8")
    if updated == raw:
        return
    previous = STATE / ("TaskForge-" + sha256(os.fsencode(vault)).hexdigest()[:16] + ".prev.md")
    atomic_write(previous, raw)
    if operation == "remove-task":
        archive = STATE / ("TaskForge-antes-de-excluir-" + uuid4().hex + ".md")
        atomic_write(archive, raw)
    atomic_write(path, updated, expected=raw)


def handle(operation, payload):
    vault = find_vault()
    if vault is None:
        return {"error": "Could not identify an available Obsidian vault."}
    if operation == "list":
        return overview(vault)
    if payload.get("vault") != str(vault):
        raise ValueError("The vault changed. Reopen the panel.")
    STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (STATE / "write.lock").open("a") as lock:
        flock(lock, LOCK_EX)
        if operation == "new-note":
            new_note(vault, payload)
        elif operation in {"pin", "copy-note", "trash-note"}:
            note_action(vault, payload, operation)
        else:
            modify_task(vault, payload, operation)
    return overview(vault)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("operation", choices=(
        "list", "new-note", "pin", "copy-note", "trash-note", "add-task", "complete-task", "change-task", "remove-task"
    ))
    args = parser.parse_args()
    try:
        payload = {} if args.operation == "list" else json.loads(sys.stdin.readline(256000))
        if not isinstance(payload, dict):
            raise ValueError("Invalid data.")
        result = handle(args.operation, payload)
    except (ValueError, PermissionError) as error:
        result = {"error": str(error)}
    except (OSError, UnicodeError, subprocess.SubprocessError):
        result = {"error": "Could not access or update Obsidian data."}
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main()
