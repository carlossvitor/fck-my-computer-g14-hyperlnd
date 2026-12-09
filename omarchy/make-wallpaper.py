#!/usr/bin/env python3
"""Generate the Folio dark dotted background with only the Python stdlib."""

import base64
import pathlib
import random
import struct
import zlib

ROOT = pathlib.Path(__file__).resolve().parent
WIDTH, HEIGHT = 1920, 1080
BACKGROUND = bytes.fromhex("0d0d0e")
DOT = bytes.fromhex("e6e1d5")

rows = [bytearray(BACKGROUND * WIDTH) for _ in range(HEIGHT)]
rng = random.Random(14)


def dot(x, y, size):
    for py in range(max(0, y), min(HEIGHT, y + size)):
        for px in range(max(0, x), min(WIDTH, x + size)):
            rows[py][px * 3 : px * 3 + 3] = DOT


for x in range(245, 1675, 15):
    if rng.random() > 0.2:
        dot(x + rng.randint(-4, 4), 108 + rng.randint(-12, 12), rng.choice((2, 3, 4)))
    if rng.random() > 0.2:
        dot(x + rng.randint(-4, 4), 972 + rng.randint(-12, 12), rng.choice((2, 3, 4)))
for y in range(120, 960, 15):
    if rng.random() > 0.2:
        dot(242 + rng.randint(-12, 12), y + rng.randint(-4, 4), rng.choice((2, 3, 4)))
    if rng.random() > 0.2:
        dot(1678 + rng.randint(-12, 12), y + rng.randint(-4, 4), rng.choice((2, 3, 4)))


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


raw = b"".join(b"\0" + bytes(row) for row in rows)
png = b"\x89PNG\r\n\x1a\n"
png += chunk(b"IHDR", struct.pack(">IIBBBBB", WIDTH, HEIGHT, 8, 2, 0, 0, 0))
png += chunk(b"IDAT", zlib.compress(raw, 9))
png += chunk(b"IEND", b"")
encoded = base64.b64encode(png).decode("ascii")
(ROOT / "theme/backgrounds").mkdir(parents=True, exist_ok=True)
(ROOT / "theme/backgrounds/folio.png.b64").write_text(encoded + "\n")
(ROOT / "theme/preview.png.b64").write_text(encoded + "\n")
