#!/usr/bin/env python3
"""Repete um aviso curto pelo PipeWire enquanto o Folio mantém o alarme ativo."""

import math
from pathlib import Path
import signal
import struct
import subprocess
from tempfile import TemporaryDirectory
import time
import wave


def stopped(*_):
    raise SystemExit(0)


def write_tone(path):
    rate = 24000
    length = int(rate * 0.28)
    with wave.open(str(path), "wb") as sound:
        sound.setnchannels(1)
        sound.setsampwidth(2)
        sound.setframerate(rate)
        for index in range(length):
            fade = min(1.0, index / (rate * 0.018), (length - index) / (rate * 0.025))
            value = int(9000 * max(0.0, fade) * math.sin(2 * math.pi * 880 * index / rate))
            sound.writeframesraw(struct.pack("<h", value))


def main():
    signal.signal(signal.SIGTERM, stopped)
    signal.signal(signal.SIGINT, stopped)
    with TemporaryDirectory(prefix="folio-pomodoro-") as directory:
        tone = Path(directory) / "aviso.wav"
        write_tone(tone)
        while True:
            player = subprocess.Popen(["pw-play", str(tone)])
            try:
                player.wait(timeout=3)
                time.sleep(1.1)
            finally:
                if player.poll() is None:
                    player.terminate()
                    try:
                        player.wait(timeout=1)
                    except subprocess.TimeoutExpired:
                        player.kill()
                        player.wait()


if __name__ == "__main__":
    main()
