#!/usr/bin/env python3
"""Generate a short synthetic test tone, not commercial game music."""
import math, struct, wave, sys
from pathlib import Path
dest = Path(sys.argv[1])
dest.mkdir(parents=True, exist_ok=True)
with wave.open(str(dest/"tone.wav"), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(22050)
    w.writeframes(b"".join(struct.pack("<h", int(6000*math.sin(2*math.pi*440*i/22050))) for i in range(22050*4)))
