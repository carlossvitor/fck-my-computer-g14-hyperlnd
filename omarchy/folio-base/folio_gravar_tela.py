#!/usr/bin/env python3
"""Inicia uma gravação sem áudio no monitor selecionado do Folio."""

from datetime import datetime
import os
from pathlib import Path
import shutil
import subprocess
import sys
from uuid import uuid4


def main():
    program = shutil.which("wf-recorder")
    if program is None or len(sys.argv) != 2 or not sys.argv[1]:
        raise SystemExit(1)
    home = Path.home()
    lookup = shutil.which("xdg-user-dir")
    result = subprocess.run([lookup, "VIDEOS"], capture_output=True, text=True, timeout=3) if lookup else None
    videos = Path(result.stdout.strip()) if result and result.returncode == 0 and result.stdout.strip() else home / "Vídeos"
    if videos == home or not videos.is_absolute():
        videos = home / "Vídeos"
    folder = videos / "Gravações"
    folder.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y-%m-%d %H-%M-%S")
    target = folder / f"Folio {stamp} {uuid4().hex[:6]}.mp4"
    os.execv(program, [program, "-o", sys.argv[1], "-f", str(target)])


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.SubprocessError):
        raise SystemExit(1) from None
