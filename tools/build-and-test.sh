#!/usr/bin/env bash
# Run on a host with Docker, or a GitHub Actions Linux runner.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UP="$ROOT/upstream/rmxp3ds"
bash "$ROOT/tools/bootstrap-upstream.sh"
variant="${TLS_EXPERIMENTAL_RUNTIME:-0}"
heap_mib="${TLS_LINEAR_HEAP_MIB:-40}"
case "$heap_mib" in 40|48|50|52|56|64) ;; *) echo "Invalid linear heap budget" >&2; exit 2;; esac
case "$variant" in
  atlas|audio|both|1|audio-ogg|both-ogg|both-mp3)
    bash "$ROOT/tools/apply-runtime-patches.sh" "$UP/runtime" "$TLS_EXPERIMENTAL_RUNTIME"
    if [[ "$TLS_EXPERIMENTAL_RUNTIME" == both || "$TLS_EXPERIMENTAL_RUNTIME" == 1 || "$TLS_EXPERIMENTAL_RUNTIME" == both-ogg || "$variant" == both-mp3 ]]; then
      bash "$ROOT/tools/test-native-host.sh" "$UP/runtime"
    fi
    ;;
  0) ;;
  *) echo "Unrecognized experimental runtime selection" >&2; exit 2;;
esac
mkdir -p "$ROOT/build/probe" "$UP/build"
exec > >(tee "$ROOT/build/build-and-test.log") 2>&1
python3 "$ROOT/tools/probe-assets.py" "$ROOT/build/probe"
# Azahar HLE intentionally does not execute DSP program code. Use a generated
# empty container ONLY in the smoke harness's temporary emulated SD card.
# It is not firmware for real consoles and must never be packaged.
python3 "$ROOT/tools/generate-hle-dsp-fixture.py" "$ROOT/build/probe/hle-dsp.test"
if [[ "$variant" == *-ogg || "$variant" == both-mp3 ]]; then
  bash "$ROOT/tools/test-streamdecoder.sh" "$UP/runtime" "$variant"
  ffmpeg -hide_banner -loglevel error -y -i "$ROOT/build/probe/tone.wav" -c:a libvorbis "$ROOT/build/probe/tone.ogg"
fi
if [[ "$variant" == atlas || "$variant" == both || "$variant" == 1 || "$variant" == both-ogg || "$variant" == both-mp3 ]]; then
  c++ -std=c++14 -Wall -Wextra -Werror -fsanitize=undefined -I"$UP/runtime/3ds/display" "$ROOT/tests/native/vxanimate_test.cpp" -o "$ROOT/build/vxanimate_test"
  "$ROOT/build/vxanimate_test"
fi
if [[ "$variant" != 0 ]]; then
  c++ -std=c++14 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all \
    -I"$UP/runtime/src/display" "$ROOT/tests/native/frameskipbudget3ds_test.cpp" -o "$ROOT/build/frameskipbudget3ds_test"
  "$ROOT/build/frameskipbudget3ds_test"
fi
if [[ "$variant" == both-mp3 ]]; then
  ffmpeg -hide_banner -loglevel error -y -i "$ROOT/build/probe/tone.wav" -c:a libmp3lame "$ROOT/build/probe/tone.mp3"
  c++ -std=c++14 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all \
    -I"$ROOT/tests/native/ndsp_mock" -I"$UP/runtime/3ds/platform" \
    "$ROOT/tests/native/ndsp_me_test.cpp" -o "$ROOT/build/ndsp_me_test"
  "$ROOT/build/ndsp_me_test" "$ROOT/build/probe/tone.wav" "$ROOT/build/probe/me.wav" "$ROOT/build/probe/invalid.wav"
fi
# Allow extra parallel compilation only when the runner has sufficient CPU and RAM.
build_jobs=2
if [[ "$(nproc)" -ge 4 ]] && awk '/MemAvailable:/ {exit ($2 < 8388608)}' /proc/meminfo; then build_jobs=4; fi
echo "Native compile jobs: $build_jobs"
docker build --tag tls-rmxp3ds:baseline "$UP/.devcontainer"
run() {
  docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e TLS_BUILD_JOBS="$build_jobs" -e TLS_LINEAR_HEAP_MIB="$heap_mib" -e TLS_ADAPTIVE_LINEAR_HEAP="${TLS_ADAPTIVE_LINEAR_HEAP:-0}" \
    -v "$UP:/workspaces/rmxp3ds" -v "$ROOT:/workspaces/tls" \
    -w /workspaces/rmxp3ds tls-rmxp3ds:baseline "$@"
}
run bash -c 'set -euo pipefail
runtime/3ds/ruby/build.sh --jobs "$TLS_BUILD_JOBS"
runtime/3ds/deps/build.sh --jobs "$TLS_BUILD_JOBS"
heap_args=()
if [[ "$TLS_ADAPTIVE_LINEAR_HEAP" == 1 ]]; then heap_args=(-DTLS_LINEAR_HEAP_MIB="$TLS_LINEAR_HEAP_MIB"); fi
cmake -S runtime/3ds -B runtime/build-3ds/mkxp -G Ninja -DCMAKE_TOOLCHAIN_FILE="$DEVKITPRO/cmake/3DS.cmake" "${heap_args[@]}"
cmake --build runtime/build-3ds/mkxp --parallel "$TLS_BUILD_JOBS"'
# The upstream smoke runner copies this optional profile into its fresh HOME.
# Avoid screenshots obscured by updater popups; preserve any pre-existing
# local upstream configuration and remove only the file we created.
smoke_seed="$UP/.devcontainer/azahar/qt-config.ini"
if [[ ! -e "$smoke_seed" ]]; then
  python3 "$ROOT/tools/azahar_test_config.py" "$smoke_seed"
  trap 'rm -f "$smoke_seed"' EXIT
fi
run tests/smoke/azahar-smoke.sh --3dsx runtime/build-3ds/mkxp/mkxp-z.3dsx \
  --result rmxp3ds/test/mkxp.txt --expect '^RMXP3DS_TEST mkxp PASS' \
  --sd-file tests/runtime/enginecheck/mkxp.json=rmxp3ds/game/mkxp.json \
  --sd-file tests/runtime/enginecheck/enginecheck.rb=rmxp3ds/game/enginecheck.rb \
  --timeout 300 --screenshot build/mkxp-smoke.png
run bash -c 'set -euo pipefail
ruby tests/runtime/rendercheck/make-transmap.rb --out build/trans-map.png
tests/smoke/azahar-smoke.sh --3dsx runtime/build-3ds/mkxp/mkxp-z.3dsx \
  --result rmxp3ds/test/render.txt --expect "^RMXP3DS_TEST render PASS" \
  --sd-file tests/runtime/rendercheck/mkxp.json=rmxp3ds/game/mkxp.json \
  --sd-file tests/runtime/rendercheck/rendercheck.rb=rmxp3ds/game/rendercheck.rb \
  --sd-file build/trans-map.png=rmxp3ds/game/trans-map.png \
  --timeout 300 --screenshot build/render-smoke.png'
# Record each independent capability and never skip later probes on failure.
python3 - "$ROOT" <<'PYCONFIG'
import json, sys
from pathlib import Path
root=Path(sys.argv[1])
config=json.loads((root/"tests/rgss3/mkxp.json").read_text())
for stem in ("probe","diagnostic","atlas_pages","save_roundtrip","atlas_extended","atlas_animation","audio_formats","audio_mp3","audio_lifecycle","atlas_stress","audio_interruption"):
    c=dict(config, customScript=stem+".rb", enableHires=(stem=="probe"))
    (root/"build/probe"/(stem+".json")).write_text(json.dumps(c))
PYCONFIG
failed=0
probe() {
  local script="$1" result="$2" sentinel="$3"
  shift 3
  if ! run tests/smoke/azahar-smoke.sh --3dsx runtime/build-3ds/mkxp/mkxp-z.3dsx \
    --result "rmxp3ds/test/$result.txt" --expect "^$sentinel COMPLETE" \
    --sd-file "/workspaces/tls/build/probe/$script.json=rmxp3ds/game/mkxp.json" \
    --sd-file "/workspaces/tls/tests/rgss3/$script.rb=rmxp3ds/game/$script.rb" \
    --sd-file /workspaces/tls/build/probe/tone.wav=rmxp3ds/game/Audio/BGM/tone.wav \
    --sd-file /workspaces/tls/build/probe/hle-dsp.test=3ds/dspfirm.cdc \
    --timeout 300 --screenshot "build/$result.png" "$@" 2>&1 | tee "$ROOT/build/$result.log"; then
      failed=1
  fi
}
probe probe tls-probe TLS_PROBE
probe diagnostic diagnostic TLS_DIAGNOSTIC
probe atlas_pages atlas-pages TLS_PAGES
probe save_roundtrip save-roundtrip TLS_SAVE
probe atlas_extended atlas-extended TLS_MIXED
probe atlas_animation atlas-animation TLS_FRAME
if [[ "$variant" == *-ogg || "$variant" == both-mp3 ]]; then
  probe audio_formats audio-formats TLS_OGG --sd-file /workspaces/tls/build/probe/tone.ogg=rmxp3ds/game/Audio/BGM/tone.ogg
fi
if [[ "$variant" == both-mp3 ]]; then
  probe audio_mp3 audio-mp3 TLS_MP3 --sd-file /workspaces/tls/build/probe/tone.mp3=rmxp3ds/game/Audio/BGM/tone.mp3
  probe audio_lifecycle audio-lifecycle TLS_LIFECYCLE \
    --sd-file /workspaces/tls/build/probe/tone.ogg=rmxp3ds/game/Audio/BGM/tone.ogg \
    --sd-file /workspaces/tls/build/probe/tone.mp3=rmxp3ds/game/Audio/BGM/tone.mp3
  probe atlas_stress atlas-stress TLS_STRESS \
    --sd-file /workspaces/tls/build/probe/tone.mp3=rmxp3ds/game/Audio/BGM/tone.mp3
  probe audio_interruption audio-interruption TLS_ME \
    --sd-file /workspaces/tls/build/probe/tone.mp3=rmxp3ds/game/Audio/BGM/tone.mp3 \
    --sd-file /workspaces/tls/build/probe/me.wav=rmxp3ds/game/Audio/BGM/me.wav \
    --sd-file /workspaces/tls/build/probe/ambient.wav=rmxp3ds/game/Audio/BGM/ambient.wav
  # Keep the SD directory across both launches, and compare the bytes after
  # restoring the synthetic Marshal payload. No actual save is uploaded.
  if ! run timeout 300 xvfb-run -a -s "-screen 0 1280x900x24" bash -c '
    python3 /workspaces/tls/tools/run-local-probe.py \
      --azahar /opt/tools/azahar/AppRun \
      --runtime runtime/build-3ds/mkxp/mkxp-z.3dsx \
      --out /workspaces/tls/build/save-restart --only save_roundtrip.rb \
      --timeout 120 --hle-dsp-fixture
  ' 2>&1 | tee "$ROOT/build/save-restart.log"; then
    failed=1
  fi
  # Drive real emulated inputs in an isolated Xvfb display rather than just
  # testing Ruby cursor functions in isolation.
  if ! run timeout 180 xvfb-run -a -s "-screen 0 1280x900x24" bash -c '
    python3 /workspaces/tls/tools/run-input-probe.py \
      --azahar /opt/tools/azahar/AppRun \
      --runtime runtime/build-3ds/mkxp/mkxp-z.3dsx \
      --out /workspaces/tls/build/input-v10 --display "$DISPLAY" --v10
  ' 2>&1 | tee "$ROOT/build/input-v10.log"; then
    failed=1
  fi
fi

# Smoke script prints result lines with indentation; check explicit markers.
gate() {
  local file="$1" marker="$2"
  if ! grep -Eq "^[[:space:]]*$marker PASS([[:space:]]|$)" "$ROOT/build/$file.log"; then
    echo "Capability gate failed: $marker"; failed=1
  fi
}
gate diagnostic TLS_BITMAP
gate diagnostic TLS_SPRITE
gate save-roundtrip TLS_SAVE_TABLE
gate save-roundtrip TLS_SAVE_DATA
for page in 0 1 2 3; do gate atlas-pages "TLS_PAGE_$page"; done
# Baseline documents known missing capabilities, independent candidates gate
# only the feature they implement, and the combined runtime requires both.
case "$variant" in
  atlas|both|1|both-ogg|both-mp3)
    gate tls-probe TLS_TILE
    for sheet in B D A5; do gate diagnostic "TLS_TILE_$sheet"; done
    for sheet in A1 A2 A3 A4 A5 B C D E OVERLAY SHADOW ANIMATION; do gate atlas-extended "TLS_MIXED_$sheet"; done
    for marker in FRAME_PHASE_0 FRAME_PHASE_1 FRAME_PHASE_2 FRAME_PHASE_3 PRIORITY_ABOVE PRIORITY_BELOW LAYER_ALPHA; do gate atlas-animation "TLS_$marker"; done ;;
esac
case "$variant" in
  audio|both|1|audio-ogg|both-ogg|both-mp3) gate tls-probe TLS_AUDIO ;;
esac
if [[ "$variant" == *-ogg || "$variant" == both-mp3 ]]; then
  gate audio-formats TLS_OGG_POSITION
  gate audio-formats TLS_OGG_BGS
fi
if [[ "$variant" == both-mp3 ]]; then
  gate audio-mp3 TLS_MP3_POSITION
  gate audio-mp3 TLS_MP3_BGS
  for format in WAV OGG MP3; do
    gate audio-lifecycle "TLS_LOOP_$format"
    gate audio-lifecycle "TLS_FADE_$format"
  done
  for marker in TLS_PITCH TLS_BGS_FADE TLS_RESTART_AUDIO; do gate audio-lifecycle "$marker"; done
  for marker in PAUSE BGS NATURAL_RESUME STOP_RESUME REPLACEMENT NO_RESURRECT; do gate audio-interruption "TLS_ME_$marker"; done
  gate atlas-stress TLS_STRESS_MAPS
  gate atlas-stress TLS_STRESS_AUDIO
  gate save-restart TLS_SAVE_RESTART
  gate save-restart TLS_SAVE_HOST_HASH
fi
{
  echo "variant=$variant"
  grep -Eh '^[[:space:]]*TLS_' "$ROOT/build/"{tls-probe,diagnostic,atlas-pages,save-roundtrip,atlas-extended,atlas-animation}.log || true
  if [[ "$variant" == *-ogg || "$variant" == both-mp3 ]]; then grep -Eh "^[[:space:]]*TLS_" "$ROOT/build/audio-formats.log" || true; fi
  if [[ "$variant" == both-mp3 ]]; then grep -Eh "^[[:space:]]*TLS_" "$ROOT/build/"{audio-mp3,audio-lifecycle,atlas-stress,audio-interruption,save-restart}.log || true; fi
  echo "gates_exit=$failed"
  echo "Audio position is not a test of audible sound; no release certification."
} | tee "$ROOT/build/capability.log"
sha256sum "$UP/runtime/build-3ds/mkxp/mkxp-z.3dsx" > "$ROOT/build/binary-sha256.txt"
exit "$failed"
