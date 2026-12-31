#!/usr/bin/env python3
"""Source-only checks and an isolated installer test (no game assets)."""
import importlib.util
import json
from pathlib import Path
import tempfile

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
