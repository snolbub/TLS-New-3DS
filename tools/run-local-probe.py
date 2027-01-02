#!/usr/bin/env python3
"""Run the synthetic RGSS3 probes with an installed/extracted Azahar.
Needs a working display (e.g. xvfb-run on Linux). No game data is used.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
from azahar_test_config import seed_test_config
from cia_test_install import install_test_cia
ROOT = Path(__file__).resolve().parents[1]
P = argparse.ArgumentParser(description=__doc__)
P.add_argument("--azahar", type=Path, required=True, help="Azahar binary or extracted AppRun")
P.add_argument("--runtime", type=Path, required=True)
P.add_argument("--out", type=Path, required=True)
P.add_argument("--install-test-cia", action="store_true", help="Install a disposable CI-only CIA before launching its installed content")
P.add_argument("--font-fixture", type=Path, help="Local freely licensed DejaVu Sans TTF for text regression")
P.add_argument("--text-font-scale",type=float,default=1.08,help="Test-only text scaling profile (default v10)")
P.add_argument("--text-font-hinting",type=int,choices=(0,1,2,3),default=0,help="Test-only SDL_ttf hinting mode")
P.add_argument("--screenshot", action="store_true", help="Capture disposable X11 display after each completed probe")
P.add_argument("--games-folder", action="store_true", help="Test a single named installation under rmxp3ds/games")
P.add_argument("--transition-scaled", action="store_true", help="Exercise map transition using the scaled v10 render profile")
P.add_argument("--timeout", type=int, default=120)
P.add_argument("--heap-probe-max-mib",type=int,choices=(52,54),default=52,help="Ordinary heap probe ceiling; 54 only for the 50 MiB diagnostic candidate")
P.add_argument("--require-native", action="store_true", help="Fail if native tile/audio capabilities fail")
P.add_argument("--only", action="append", choices=["probe.rb","diagnostic.rb","atlas_pages.rb","save_roundtrip.rb","atlas_extended.rb","atlas_animation.rb","audio_formats.rb","audio_mp3.rb","audio_lifecycle.rb","atlas_stress.rb","audio_interruption.rb","audio_continuity.rb","text_readability.rb","asset_resolution.rb","map_transition.rb","vram_pressure.rb","heap_image_pressure.rb","frame_skip_overload.rb"], help="Run selected probes in suite order; repeat to select multiple")
P.add_argument("--hle-dsp-fixture", action="store_true", help="Use generated non-executable DSP1 test container in isolated Azahar HLE SD only")
ARGS = P.parse_args()
selected=set(ARGS.only or [])
if ARGS.transition_scaled and selected not in ({"map_transition.rb"},{"vram_pressure.rb"}):
    P.error("--transition-scaled requires only map_transition.rb or vram_pressure.rb")
if ARGS.install_test_cia and (not selected or ARGS.runtime.suffix.lower()!=".cia"):
    P.error("--install-test-cia requires a CIA and explicit --only probes")
if not 0.8<=ARGS.text_font_scale<=1.5:
    P.error("text scale must be between 0.8 and 1.5")
if "asset_resolution.rb" in selected and not ARGS.games_folder:
    P.error("asset resolution requires --games-folder")
if "text_readability.rb" in selected and not (ARGS.font_fixture and ARGS.font_fixture.is_file()):
    P.error("text readability requires an explicit local DejaVu Sans TTF fixture")
if "save_roundtrip.rb" in selected:
    selected.add("save_restart.rb")
ARGS.out.mkdir(parents=True, exist_ok=True)
out=ARGS.out.resolve()
env=os.environ.copy()
failed=False
with tempfile.TemporaryDirectory(prefix="tls-azahar-") as work:
    home=Path(work)
    seed_test_config(home)
    env.update(HOME=str(home), XDG_DATA_HOME=str(home/".local/share"),
               XDG_CONFIG_HOME=str(home/".config"), XDG_CACHE_HOME=str(home/".cache"),
               XDG_STATE_HOME=str(home/".local/state"), LIBGL_ALWAYS_SOFTWARE="1")
    base=home/".local/share/azahar-emu/sdmc/rmxp3ds"
    game=base/"games"/"Synthetic" if ARGS.games_folder else base/"game"
    (game/"Audio/BGM").mkdir(parents=True)
    (base/"test").mkdir()
    if ARGS.games_folder:
        (game/"Game.ini").write_text("[Game]\nTitle=Synthetic runtime probe\n")
    if ARGS.hle_dsp_fixture:
        subprocess.run([sys.executable,str(ROOT/"tools/generate-hle-dsp-fixture.py"),str(base.parent/"3ds/dspfirm.cdc")],check=True)
    subprocess.run([sys.executable,str(ROOT/"tools/probe-assets.py"),str(game/"Audio/BGM")],check=True)
    if "heap_image_pressure.rb" in selected:
        subprocess.run([sys.executable, str(ROOT/"tools/generate-heap-probe-image.py"), str(game/"Graphics/fixture.png")], check=True)
    if "text_readability.rb" in selected:
        (game/"Fonts").mkdir()
        shutil.copyfile(ARGS.font_fixture,game/"Fonts/DejaVuSans.ttf")
    runtime=ARGS.runtime.resolve()
    if ARGS.install_test_cia:
        runtime=install_test_cia(ARGS.azahar,runtime,home,out,env)
    cases=[("probe.rb","tls-probe.txt","TLS_PROBE COMPLETE",["TLS_TILE PASS","TLS_AUDIO PASS"],True),
           ("diagnostic.rb","diagnostic.txt","TLS_DIAGNOSTIC COMPLETE",["TLS_BITMAP PASS","TLS_SPRITE PASS"],False),
           ("atlas_pages.rb","atlas-pages.txt","TLS_PAGES COMPLETE",[f"TLS_PAGE_{i} PASS" for i in range(4)],False),
           ("save_roundtrip.rb","save-roundtrip.txt","TLS_SAVE COMPLETE",["TLS_SAVE_TABLE PASS","TLS_SAVE_DATA PASS"],False),
           ("save_restart.rb","save-restart.txt","TLS_RESTART COMPLETE",["TLS_SAVE_RESTART PASS"],False),
           ("atlas_extended.rb","atlas-extended.txt","TLS_MIXED COMPLETE",[],False),
           ("atlas_animation.rb","atlas-animation.txt","TLS_FRAME COMPLETE",[],False),
           ("audio_formats.rb","audio-formats.txt","TLS_OGG COMPLETE",["TLS_OGG_POSITION PASS","TLS_OGG_BGS PASS"],False),
           ("audio_mp3.rb","audio-mp3.txt","TLS_MP3 COMPLETE",["TLS_MP3_POSITION PASS","TLS_MP3_BGS PASS"],False),
           ("audio_lifecycle.rb","audio-lifecycle.txt","TLS_LIFECYCLE COMPLETE",[f"TLS_{kind}_{ext} PASS" for kind in ("LOOP","FADE") for ext in ("WAV","OGG","MP3")]+["TLS_PITCH PASS","TLS_BGS_FADE PASS","TLS_RESTART_AUDIO PASS"],False),
           ("atlas_stress.rb","atlas-stress.txt","TLS_STRESS COMPLETE",["TLS_STRESS_MAPS PASS","TLS_STRESS_AUDIO PASS"],False),
           ("audio_interruption.rb","audio-interruption.txt","TLS_ME COMPLETE",[f"TLS_ME_{m} PASS" for m in ("PAUSE","BGS","NATURAL_RESUME","STOP_RESUME","REPLACEMENT","NO_RESURRECT")],False),
           ("audio_continuity.rb","audio-continuity.txt","TLS_CONTINUITY COMPLETE",[f"TLS_CONTINUITY_{ext} PASS" for ext in ("WAV","OGG","MP3")],False),
           ("text_readability.rb","text-readability.txt","TLS_TEXT COMPLETE",[f"TLS_TEXT_{tag} PASS" for tag in ("FONT","TITLE","PROMPT","MENU","SMALL")],True)]
    cases.append(("asset_resolution.rb","asset-resolution.txt","TLS_ASSET COMPLETE",
                  ["TLS_ASSET_CASE PASS","TLS_ASSET_MISSING PASS","TLS_ASSET_RETRY PASS"],False))
    cases.append(("map_transition.rb","map-transition.txt","TLS_TRANSITION COMPLETE", [f"TLS_TRANSITION_{tag} PASS" for tag in ("TITLE","MAP","FADE","VIEWPORT","DARK_UI","DARK_WINDOW","RESTORE")],False))
    cases.append(("vram_pressure.rb","vram-pressure.txt","TLS_VRAM COMPLETE", [f"TLS_VRAM_{tag} PASS" for tag in [*(f"LIVE_{i}" for i in range(6)),"DIALOGUE","DARK_WORLD","ASSET"]],False))
    if "heap_image_pressure.rb" in selected:
        cases.append(("heap_image_pressure.rb","image-heap.txt","HEAP_IMAGE COMPLETE",
                      [f"HEAP_IMAGE {n} MiB PASS" for n in (*[0,16,24,32,36,40,44,48,52],*range(53,ARGS.heap_probe_max_mib+1))]+["MEGA_IMAGE 0 PASS","MEGA_IMAGE 1 PASS"],True))
    if "frame_skip_overload.rb" in selected:
        cases.append(("frame_skip_overload.rb","frame-starvation.txt","TLS_FRAME_STARVATION COMPLETE",["TLS_FRAME_STARVATION PIXELS PASS"],False))
    save_hash=None
    executed=set()
    for script,result,sentinel,expects,hires in cases:
        if script in ("audio_formats.rb","audio_mp3.rb","audio_lifecycle.rb","atlas_stress.rb","audio_interruption.rb","audio_continuity.rb","text_readability.rb","asset_resolution.rb") and not selected:continue
        if selected and script not in selected: continue
        if script in ("audio_formats.rb","audio_mp3.rb","audio_lifecycle.rb","atlas_stress.rb","audio_interruption.rb","audio_continuity.rb"):
            audio=game/"Audio/BGM"
            formats=[("ogg","libvorbis"),("mp3","libmp3lame")]
            for fmt,encoder in formats:
                if script in ("audio_lifecycle.rb","audio_interruption.rb","audio_continuity.rb") or (script=="atlas_stress.rb" and fmt=="mp3") or script==("audio_formats.rb" if fmt=="ogg" else "audio_mp3.rb"):
                    subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-y","-i",str(audio/"tone.wav"),"-c:a",encoder,str(audio/("tone."+fmt))],check=True)
        executed.add(script)
        config=json.loads((ROOT/"tests/rgss3/mkxp.json").read_text())
        config.update(customScript=script,enableHires=hires)
        if script in ("map_transition.rb","vram_pressure.rb") and ARGS.transition_scaled:
            profile=json.loads((ROOT/"compat/v10/mkxp.json").read_text())
            for key in ("enableHires","framebufferScalingFactor","frameSkip","smoothScaling","smoothScalingDown"):
                config[key]=profile[key]
        if script=="heap_image_pressure.rb":
            config.update(framebufferScalingFactor=0.577, textureScalingFactor=1.0, frameSkip=True)
        if script=="frame_skip_overload.rb":
            # Explicitly exercise the optional native frame skip path despite the safe v10 default.
            config.update(frameSkip=True, enableHires=True, framebufferScalingFactor=0.577)
        if script=="text_readability.rb":
            config.update(fontScale=ARGS.text_font_scale,fontHinting=ARGS.text_font_hinting,smoothScaling=0,smoothScalingDown=1)
        if script=="asset_resolution.rb":
            shutil.copy(ROOT/"compat/v10/3ds_asset_compat.rb",game/"3ds_asset_compat.rb")
            (game/"3ds_asset_inventory.txt").write_text("Audio/BGM/tone.wav\n")
        (game/"mkxp.json").write_text(json.dumps(config))
        shutil.copy(ROOT/"tests/rgss3"/script,game/script)
        if script=="heap_image_pressure.rb":
            path=game/script
            text=path.read_text()
            marker="max_mib=52 # PROBE_MAX_MIB"
            if text.count(marker)!=1:raise RuntimeError("Heap probe ceiling marker missing")
            path.write_text(text.replace(marker,f"max_mib={ARGS.heap_probe_max_mib} # PROBE_MAX_MIB"))
        res=base/"test"/result
        runtime_log=base/"mkxp-stderr.txt"
        azahar_log=home/".local/share/azahar-emu/log/azahar_log.txt"
        for stale in (res,runtime_log,azahar_log):
            stale.unlink(missing_ok=True)
        with (out/(result+".host.log")).open("w") as log:
            proc=subprocess.Popen([str(ARGS.azahar.resolve()),str(runtime)],env=env,stdout=log,stderr=subprocess.STDOUT)
            try:
                end=time.monotonic()+ARGS.timeout
                log_offset=0
                log_tail=b""
                while time.monotonic()<end and proc.poll() is None:
                    if script=="heap_image_pressure.rb" and azahar_log.exists():
                        # Abort promptly on bad guest memory accesses instead of
                        # allowing a log flood and waiting for the timeout.
                        with azahar_log.open("rb") as guest:
                            guest.seek(log_offset)
                            chunk=guest.read(65536)
                            log_offset=guest.tell()
                        sample=log_tail+chunk
                        if b"unmapped Write" in sample or b"unmapped Read" in sample:
                            print("HEAP_IMAGE INVALID_GUEST_MEMORY",flush=True)
                            failed=True
                            break
                        log_tail=sample[-32:]
                    if res.exists() and sentinel in res.read_text(errors="replace"):break
                    time.sleep(.5)
                text=res.read_text(errors="replace") if res.exists() else "TIMEOUT OR PROCESS EXIT\n"
                (out/result).write_text(text)
                print(text,end="")
                if ARGS.screenshot and sentinel in text:
                    try:
                        subprocess.run(["import","-window","root",str(out/(result+".png"))],env=env,timeout=15,check=True)
                    except (OSError,subprocess.SubprocessError) as e:
                        print("PROBE_SCREENSHOT unavailable:",e,flush=True)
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
        if runtime_log.exists():shutil.copy(runtime_log,out/(result+".runtime.log"))
        if script=="frame_skip_overload.rb":
            native_log=runtime_log.read_text(errors="replace") if runtime_log.exists() else ""
            if "RGSS3 frame skip cap: forced present" not in native_log:
                print("TLS_FRAME_STARVATION NATIVE_PRESENT FAIL",flush=True)
                failed=True
            else:
                print("TLS_FRAME_STARVATION NATIVE_PRESENT PASS",flush=True)
        if azahar_log.exists():
            shutil.copy(azahar_log,out/(result+".emulator.log"))
            if script in ("heap_image_pressure.rb","frame_skip_overload.rb"):
                with azahar_log.open("rb") as guest:
                    invalid=any(b"unmapped Write" in line or b"unmapped Read" in line for line in guest)
                if invalid:
                    print("HEAP_IMAGE MEMORY_SAFETY FAIL",flush=True)
                    failed=True
                else:
                    print("HEAP_IMAGE MEMORY_SAFETY PASS",flush=True)
        if script in ("save_roundtrip.rb","save_restart.rb"):
            generated=base/"test/tls-generated-save.rvdata2"
            digest=hashlib.sha256(generated.read_bytes()).hexdigest() if generated.is_file() else None
            if script=="save_roundtrip.rb":
                save_hash=digest
            else:
                hash_ok=bool(save_hash) and digest==save_hash
                report=f"TLS_SAVE_HOST_HASH {'PASS' if hash_ok else 'FAIL'} before={save_hash} after={digest}\n"
                (out/"save-hash.txt").write_text(report)
                print(report,end="")
                if not hash_ok:failed=True
    if selected and executed!=selected:
        print("PROBE_SELECTION FAIL",sorted(selected-executed))
        failed=True
    if ARGS.install_test_cia:
        print("CIA_PROBES", "FAIL" if failed else "PASS", "scripts="+",".join(sorted(executed)))
sys.exit(1 if failed else 0)
