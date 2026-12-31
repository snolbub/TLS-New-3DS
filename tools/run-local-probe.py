#!/usr/bin/env python3
"""Run the synthetic RGSS3 probes with an installed/extracted Azahar.
Needs a working display (e.g. xvfb-run on Linux). No game data is used.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
ROOT = Path(__file__).resolve().parents[1]
P = argparse.ArgumentParser(description=__doc__)
P.add_argument("--azahar", type=Path, required=True, help="Azahar binary or extracted AppRun")
P.add_argument("--runtime", type=Path, required=True)
P.add_argument("--out", type=Path, required=True)
P.add_argument("--timeout", type=int, default=120)
P.add_argument("--require-native", action="store_true", help="Fail if native tile/audio capabilities fail")
P.add_argument("--only", choices=["probe.rb","diagnostic.rb","atlas_pages.rb","save_roundtrip.rb","atlas_extended.rb","atlas_animation.rb","audio_formats.rb","audio_mp3.rb"], help="Run one probe")
P.add_argument("--hle-dsp-fixture", action="store_true", help="Use generated non-executable DSP1 test container in isolated Azahar HLE SD only")
ARGS = P.parse_args()
ARGS.out.mkdir(parents=True, exist_ok=True)
out=ARGS.out.resolve()
env=os.environ.copy()
failed=False
with tempfile.TemporaryDirectory(prefix="tls-azahar-") as work:
    home=Path(work)
    env.update(HOME=str(home), XDG_DATA_HOME=str(home/".local/share"),
               XDG_CONFIG_HOME=str(home/".config"), XDG_CACHE_HOME=str(home/".cache"),
               XDG_STATE_HOME=str(home/".local/state"), LIBGL_ALWAYS_SOFTWARE="1")
    base=home/".local/share/azahar-emu/sdmc/rmxp3ds"
    game=base/"game"
    (game/"Audio/BGM").mkdir(parents=True)
    (base/"test").mkdir()
    if ARGS.hle_dsp_fixture:
        subprocess.run([sys.executable,str(ROOT/"tools/generate-hle-dsp-fixture.py"),str(base.parent/"3ds/dspfirm.cdc")],check=True)
    subprocess.run([sys.executable,str(ROOT/"tools/probe-assets.py"),str(game/"Audio/BGM")],check=True)
    cases=[("probe.rb","tls-probe.txt","TLS_PROBE COMPLETE",["TLS_TILE PASS","TLS_AUDIO PASS"],True),
           ("diagnostic.rb","diagnostic.txt","TLS_DIAGNOSTIC COMPLETE",["TLS_BITMAP PASS","TLS_SPRITE PASS"],False),
           ("atlas_pages.rb","atlas-pages.txt","TLS_PAGES COMPLETE",[f"TLS_PAGE_{i} PASS" for i in range(4)],False),
           ("save_roundtrip.rb","save-roundtrip.txt","TLS_SAVE COMPLETE",["TLS_SAVE_TABLE PASS","TLS_SAVE_DATA PASS"],False),
           ("save_restart.rb","save-restart.txt","TLS_RESTART COMPLETE",["TLS_SAVE_RESTART PASS"],False),
           ("atlas_extended.rb","atlas-extended.txt","TLS_MIXED COMPLETE",[],False),
           ("atlas_animation.rb","atlas-animation.txt","TLS_FRAME COMPLETE",[],False),
           ("audio_formats.rb","audio-formats.txt","TLS_OGG COMPLETE",["TLS_OGG_POSITION PASS","TLS_OGG_BGS PASS"],False),
           ("audio_mp3.rb","audio-mp3.txt","TLS_MP3 COMPLETE",["TLS_MP3_POSITION PASS","TLS_MP3_BGS PASS"],False)]
    for script,result,sentinel,expects,hires in cases:
        if script in ("audio_formats.rb","audio_mp3.rb") and not ARGS.only:continue
        if ARGS.only and script != ARGS.only and not (ARGS.only == "save_roundtrip.rb" and script == "save_restart.rb"): continue
        if script in ("audio_formats.rb","audio_mp3.rb"):
            fmt,encoder=("ogg","libvorbis") if script=="audio_formats.rb" else ("mp3","libmp3lame")
            audio=game/"Audio/BGM"
            subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-y","-i",str(audio/"tone.wav"),"-c:a",encoder,str(audio/("tone."+fmt))],check=True)
        config=json.loads((ROOT/"tests/rgss3/mkxp.json").read_text())
        config.update(customScript=script,enableHires=hires)
        (game/"mkxp.json").write_text(json.dumps(config))
        shutil.copy(ROOT/"tests/rgss3"/script,game/script)
        res=base/"test"/result
        with (out/(result+".host.log")).open("w") as log:
            proc=subprocess.Popen([str(ARGS.azahar.resolve()),str(ARGS.runtime.resolve())],env=env,stdout=log,stderr=subprocess.STDOUT)
            try:
                end=time.monotonic()+ARGS.timeout
                while time.monotonic()<end and proc.poll() is None:
                    if res.exists() and sentinel in res.read_text(errors="replace"):break
                    time.sleep(.5)
                text=res.read_text(errors="replace") if res.exists() else "TIMEOUT OR PROCESS EXIT\n"
                (out/result).write_text(text)
                print(text,end="")
                if sentinel not in text:failed=True
                elif not all(item in text for item in expects) and (script!="probe.rb" or ARGS.require_native):failed=True
                if ARGS.require_native and script=="atlas_animation.rb":
                    if not all(f"TLS_{marker} PASS" in text for marker in ("FRAME_PHASE_0","FRAME_PHASE_1","FRAME_PHASE_2","FRAME_PHASE_3","PRIORITY_ABOVE","PRIORITY_BELOW","LAYER_ALPHA")):failed=True
                if ARGS.require_native and script=="atlas_extended.rb":
                    if not all(f"TLS_MIXED_{sheet} PASS" in text for sheet in ("A1","A2","A3","A4","A5","B","C","D","E","OVERLAY","SHADOW","ANIMATION")):failed=True
                if ARGS.require_native and script=="diagnostic.rb":
                    if not all(f"TLS_TILE_{sheet} PASS" in text for sheet in ("B","D","A5")):failed=True
            finally:
                if proc.poll() is None:
                    proc.terminate()
                    try:proc.wait(timeout=5)
                    except subprocess.TimeoutExpired:proc.kill();proc.wait()
        runtime_log=base/"mkxp-stderr.txt"
        if runtime_log.exists():shutil.copy(runtime_log,out/(result+".runtime.log"))
        azahar_log=home/".local/share/azahar-emu/log/azahar_log.txt"
        if azahar_log.exists():shutil.copy(azahar_log,out/(result+".emulator.log"))
sys.exit(1 if failed else 0)
