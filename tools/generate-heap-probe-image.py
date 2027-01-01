#!/usr/bin/env python3
"""Generate a deterministic paletted PNG from scratch for the heap test."""
import struct
import sys
import zlib
from pathlib import Path

def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)

path = Path(sys.argv[1])
path.parent.mkdir(parents=True, exist_ok=True)
width, height = 384, 960
rows = (b"\x00" + b"\x01" * width) * height
image = b"\x89PNG\r\n\x1a\n"
image += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 3, 0, 0, 0))
image += chunk(b"PLTE", b"\x00\x00\x00\xdc\x14\x14")
image += chunk(b"IDAT", zlib.compress(rows))
image += chunk(b"IEND", b"")
path.write_bytes(image)
