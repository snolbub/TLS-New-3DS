#!/usr/bin/env python3
"""Generate an emulator-only DSP1 test container, not executable firmware.

Azahar's HLE DSP interprets the NDSP protocol without running DSP program
instructions. Its DSP service accepts custom DSP1 containers after structure
and segment hash validation. This fixture contains two ZERO bytes and no
Nintendo program or signature. Never place it on a physical console.
"""
import hashlib
import struct
import sys
from pathlib import Path
p=Path(sys.argv[1])
header=bytearray(0x300)
segment=b"\0\0"
header[0x100:0x104]=b"DSP1"
struct.pack_into("<I",header,0x104,len(header)+len(segment))
header[0x10e]=1
struct.pack_into("<III",header,0x120,len(header),0,len(segment))
header[0x12f]=0
header[0x130:0x150]=hashlib.sha256(segment).digest()
p.parent.mkdir(parents=True,exist_ok=True)
p.write_bytes(header+segment)
