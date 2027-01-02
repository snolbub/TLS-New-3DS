#!/usr/bin/env python3
"""Generate a reproducible high-entropy indexed PNG with palette transparency."""
import random
import struct
import sys
import zlib
from pathlib import Path


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)


path = Path(sys.argv[1])
path.parent.mkdir(parents=True, exist_ok=True)
width, height = 384, 960
rng = random.Random(0x3353)
palette = bytes([0, 0, 0, 220, 20, 20, 17, 123, 201]) + bytes(rng.randrange(256) for _ in range(13 * 3))
rows = bytearray()
for y in range(height):
    row = bytearray(rng.randrange(3, 16) for _ in range(width))
    if y == 5:
        row[5:8] = bytes([1, 1, 2])
    rows.extend(b"\x00" + row)
image = b"\x89PNG\r\n\x1a\n"
image += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 3, 0, 0, 0))
image += chunk(b"PLTE", palette)
image += chunk(b"tRNS", bytes([0, 255, 96] + [255] * 13))
image += chunk(b"IDAT", zlib.compress(rows))
image += chunk(b"IEND", b"")
path.write_bytes(image)

# Large generic RGBA source atlas; color changes at predetermined coordinates,
# not a reproduction of any artwork. No extra full-image allocation in the host.
mega = path.with_name("mega-fixture.png")
width, height = 400, 12288
compressor = zlib.compressobj()
compressed = bytearray()
for y in range(height):
    row = bytearray(bytes((31, 62, 93, 255)) * width)
    if y == 5:
        row[20:24] = bytes((220, 20, 20, 255))
    if y == height - 2:
        row[20:28] = bytes((17, 123, 201, 96, 190, 70, 15, 255))
    compressed.extend(compressor.compress(b"\x00" + row))
compressed.extend(compressor.flush())
mega.write_bytes(b"\x89PNG\r\n\x1a\n" +
    chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)) +
    chunk(b"IDAT", compressed) + chunk(b"IEND", b""))
