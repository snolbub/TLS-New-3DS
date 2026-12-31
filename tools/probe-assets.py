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

# A distinct, short synthetic tone for musical-effect interruption tests.
with wave.open(str(dest/"me.wav"), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(22050)
    w.writeframes(b"".join(struct.pack("<h", int(5000*math.sin(2*math.pi*880*i/22050))) for i in range(22050*4//5)))

# A lower-frequency ambient fixture lets a capture distinguish BGS from BGM.
with wave.open(str(dest/"ambient.wav"), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(22050)
    w.writeframes(b"".join(struct.pack("<h", int(5000*math.sin(2*math.pi*330*i/22050))) for i in range(22050*4)))

# Deliberately malformed, tiny fixture for graceful decoder rejection.
(dest/"invalid.wav").write_bytes(b"RIFF")
