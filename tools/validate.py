#!/usr/bin/env python3
"""Source-only checks and an isolated installer test (no game assets)."""
import importlib.util
import json
import math
import struct
from pathlib import Path
import tempfile
from azahar_test_config import seed_test_config

ROOT = Path(__file__).resolve().parents[1]
p = ROOT / "compat/v10"
for cfg in p.glob("*.json"):
    spec = json.loads(cfg.read_text())
    assert spec["rgssVersion"] == 3
    assert spec["pathCache"] is False
    assert all((p / x).is_file() for x in spec["preloadScript"])
assert int(json.loads((p/"mkxp.json").read_text())["framebufferScalingFactor"]*416) == 240
spec = importlib.util.spec_from_file_location("installer", ROOT/"tools/install-patch.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
with tempfile.TemporaryDirectory() as td:
    dest = Path(td)
    (dest/"Game.ini").write_text("[Game]\n")
    save = dest/"Save01.rvdata2"
    save.write_bytes(b"synthetic save")
    (dest/"Graphics").mkdir()
    (dest/"Graphics"/"test.png").write_bytes(b"synthetic placeholder")
    assert mod.install(dest) == 1
    assert save.read_bytes() == b"synthetic save"
    assert (dest/"3ds_asset_inventory.txt").read_text() == "Graphics/test.png\n"
    assert (dest/"3ds_playability.rb").is_file()
print("PASS: v10 config references, scaling, and isolated local installation")

# Positive and negative controls for the synthetic-waveform checker.
spec=importlib.util.spec_from_file_location("capture", ROOT/"tools/check-pcm-capture.py")
capture=importlib.util.module_from_spec(spec)
spec.loader.exec_module(capture)
with tempfile.TemporaryDirectory() as td:
    pcm=Path(td)/"synthetic.pcm"
    tone=[int(5000*math.sin(2*math.pi*440*i/capture.RATE)) for i in range(capture.RATE//2)]
    pcm.write_bytes(b"".join(struct.pack("<hh",v,v) for v in tone)+bytes(capture.RATE*2))
    frames,nz,peak,active,counts,ratios,gap=capture.assess(pcm,[220,440,660])
    assert frames==capture.RATE and nz>0 and peak>0
    assert active==5 and counts=={220:0,440:5,660:0}, (active,counts,ratios)
    pcm.write_bytes(bytes(capture.RATE*4))
    frames,nz,peak,active,counts,ratios,gap=capture.assess(pcm,[440])
    assert nz==peak==active==counts[440]==0
print("PASS: synthetic waveform detection and silence rejection")

with tempfile.TemporaryDirectory() as td:
    cfg=seed_test_config(Path(td))
    assert cfg.read_text().count("check_for_update_on_start=false")==1
    assert "check_for_update_on_start\\default=false" in cfg.read_text()
    try:
        seed_test_config(Path(td))
    except FileExistsError:
        pass
    else:
        raise AssertionError("test profile overwrite unexpectedly permitted")
print("PASS: isolated Azahar update check disabled")
