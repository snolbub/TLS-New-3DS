#!/usr/bin/env python3
"""Source-only checks and an isolated installer test (no game assets)."""
import importlib.util
import hashlib
import io
from contextlib import redirect_stdout
import json
import math
import struct
from pathlib import Path
import tempfile
from unittest.mock import patch
from types import SimpleNamespace
from cia_test_install import install_test_cia, DEVICE_TEST_TITLE_ID, DEVICE_SERVICES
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

# Fake CIA header/content ONLY: validates structural parser negative controls.
# This is not an installable archive or a signature test.
spec=importlib.util.spec_from_file_location("cia_smoke",ROOT/"tools/cia-smoke.py")
cia_smoke=importlib.util.module_from_spec(spec)
spec.loader.exec_module(cia_smoke)
with tempfile.TemporaryDirectory() as td:
    tmp=Path(td)
    cia_smoke.generate(tmp/"metadata")
    assert (tmp/"metadata/icon.png").read_bytes()[:8]==b"\x89PNG\r\n\x1a\n"
    with __import__("wave").open(str(tmp/"metadata/silence.wav"),"rb") as w:
        assert w.readframes(w.getnframes())==bytes(44100*4)
    cia=tmp/"fake.cia"
    # Fixed makerom test layout, fabricated TMD and NCCH payload, no keys.
    tmd_start=0x20c0
    tmd_size=0x140+0xc4+64*0x24+0x30
    start=(tmd_start+tmd_size+63)&~63
    b=bytearray(start+0x200)
    struct.pack_into("<IHHIIIIQ",b,0,0x2020,0,0,64,64,tmd_size,0,0x200)
    b[32]=0x80
    b[start+0x100:start+0x104]=b"NCCH"
    struct.pack_into("<Q",b,start+0x118,cia_smoke.TITLE_ID)
    struct.pack_into(">I",b,tmd_start,0x10004)
    body=tmd_start+0x140
    struct.pack_into(">Q",b,body+0x4c,cia_smoke.TITLE_ID)
    struct.pack_into(">H",b,body+0x9e,1)
    record=body+0xc4
    chunk=record+64*0x24
    struct.pack_into(">HH",b,record,0,1)
    struct.pack_into(">IHHQ",b,chunk,0,0,0,0x200)
    b[chunk+0x10:chunk+0x30]=hashlib.sha256(b[start:]).digest()
    b[record+4:record+0x24]=hashlib.sha256(b[chunk:chunk+0x30]).digest()
    b[body+0xa4:body+0xc4]=hashlib.sha256(b[record:chunk]).digest()
    cia.write_bytes(b)
    info=cia_smoke.inspect(cia)
    assert info["content_size"]==0x200
    assert info["content_sha256"]==hashlib.sha256(b[start:]).hexdigest()
    # Payload, TMD info records, and chunk table each have independent hashes.
    damaged=[]
    for offset in (start+0x1ff,record+0x28,chunk+0x1f):
        corrupt=bytearray(b)
        corrupt[offset]^=1
        damaged.append(corrupt)
    for bad in (b[:-1],b[:32]+b"\xC0"+b[33:],b[:start+0x100]+b"FAIL"+b[start+0x104:],*damaged):
        cia.write_bytes(bad)
        try:
            cia_smoke.inspect(cia)
        except ValueError:
            pass
        else:
            raise AssertionError("malformed CIA structure unexpectedly accepted")
    # Mock only the external install process; validate exact installed bytes.
    # No fabricated package is passed to a real emulator.
    cia.write_bytes(b)
    for tamper in (False, True):
        home=tmp/("bad-home" if tamper else "good-home")
        logs=home/"logs"
        logs.mkdir(parents=True)
        env={"HOME":str(home),"XDG_DATA_HOME":str(home/".local/share")}
        app=home/".local/share/azahar-emu/sdmc/title/00040000/0ff2a100/content/00000000.app"
        def fake_install(*args, **kwargs):
            app.parent.mkdir(parents=True)
            payload=bytearray(b[start:])
            if tamper: payload[-1]^=1
            app.write_bytes(payload)
            kwargs["stdout"].write("Mock installer returned success\n")
            return SimpleNamespace(returncode=0)
        with patch("cia_test_install.subprocess.run",side_effect=fake_install), redirect_stdout(io.StringIO()):
            try:
                result=install_test_cia(Path("/mock/azahar"),cia,home,logs,env)
            except RuntimeError:
                assert tamper
            else:
                assert not tamper and result==app
    # Also exercise the device-profile inspector without generating a real
    # package: fabricate just enough extended header and refresh TMD hashes.
    d=bytearray(b[:start])+bytearray(0xa00)
    struct.pack_into("<Q",d,24,0xa00)
    d[start+0x100:start+0x104]=b"NCCH"
    struct.pack_into("<Q",d,start+0x118,DEVICE_TEST_TITLE_ID)
    local=start+0x400
    struct.pack_into("<Q",d,local,DEVICE_TEST_TITLE_ID)
    d[local+0x0c:local+0x0e]=bytes((3,1))
    d[local+0x48:local+0x4f]=(0x8080).to_bytes(7,"little")
    struct.pack_into("<I",d,local+0x1f0,0x300)
    for i,name in enumerate(sorted(DEVICE_SERVICES)):
        offset=local+0x50+i*8
        d[offset:offset+8]=name.encode().ljust(8,b"\0")
    struct.pack_into(">Q",d,body+0x4c,DEVICE_TEST_TITLE_ID)
    struct.pack_into(">Q",d,chunk+8,0xa00)
    def refresh_hashes():
        d[chunk+0x10:chunk+0x30]=hashlib.sha256(d[start:]).digest()
        d[record+4:record+0x24]=hashlib.sha256(d[chunk:chunk+0x30]).digest()
        d[body+0xa4:body+0xc4]=hashlib.sha256(d[record:chunk]).digest()
        cia.write_bytes(d)
    refresh_hashes()
    assert cia_smoke.inspect(cia)["title_id"]==f"{DEVICE_TEST_TITLE_ID:016x}"
    # Rehash a changed permission/memory flag: payload integrity alone
    # must not permit a profile that exceeds or omits requested access.
    for offset in (local+0x0c,local+0x0d,local+0x48,local+0x50,local+0x1f0):
        d[offset]^=1
        refresh_hashes()
        try:
            cia_smoke.inspect(cia)
        except ValueError:
            pass
        else:
            raise AssertionError("unexpected device profile accepted")
        d[offset]^=1
print("PASS: synthetic CIA metadata, TMD hashes, installed-content and New 3DS profile negative controls")

# Positive and negative controls for continuous ordered codec phases.
# Use synthetic stereo signals only; no game content or captures.
spec=importlib.util.spec_from_file_location("continuity",ROOT/"tools/check-audio-continuity.py")
continuity=importlib.util.module_from_spec(spec)
spec.loader.exec_module(continuity)
with tempfile.TemporaryDirectory() as td:
    pcm=Path(td)/"fixture.pcm"
    chunks=[]
    for _,hz in continuity.PHASES:
        tone=bytes().join(struct.pack("<hh",v,v) for v in (
            int(5000*math.sin(2*math.pi*hz*i/continuity.capture.RATE))
            for i in range(continuity.capture.RATE)))
        chunks.append(tone*2)
    silence=bytes(continuity.capture.RATE*4//2)
    pcm.write_bytes(silence+silence.join(chunks)+silence)
    _,metrics=continuity.report(pcm,min_windows=15,max_gap_ms=100)
    assert all(row[1] for row in metrics),metrics
    broken=bytearray(chunks[1])
    a=continuity.capture.RATE*4//2
    broken[a:a+len(silence)]=silence
    pcm.write_bytes(silence+silence.join((chunks[0],broken,chunks[2]))+silence)
    _,metrics=continuity.report(pcm,min_windows=15,max_gap_ms=100)
    assert metrics[0][1] and not metrics[1][1] and metrics[2][1],metrics
    pcm.write_bytes(silence*4)
    _,metrics=continuity.report(pcm,min_windows=3)
    assert not any(row[1] for row in metrics),metrics
print("PASS: PCM continuity, intentional-gap and silence controls")
