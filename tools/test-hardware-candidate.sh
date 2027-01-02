#!/usr/bin/env bash
# Gate the exact candidate on the reproduced render-target blackout.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 3 ]] || { echo "Usage: $0 ELF OUTPUT_DIR RUNTIME_SOURCE" >&2; exit 2; }
elf=$1; out=$2; source=$3
bash "$root/tools/package-device-test.sh" "$elf" "$out"
cia="$out/RGSS3-New3DS-DEVICE-TEST.cia"
# Ordinary-heap gate for the experimental heap candidates. Verify every
# phase to the requested ceiling, including the single-pixel readback and memory-safety log.
if [[ "${TLS_GATE_ORDINARY_HEAP:-0}" == 1 ]]; then
  xvfb-run -a -s "-screen 0 1280x900x24" python3 "$root/tools/run-local-probe.py" \
    --azahar /opt/tools/azahar/AppRun --runtime "$cia" --out "$out/ordinary-heap" \
    --only heap_image_pressure.rb --heap-probe-max-mib "${TLS_HEAP_PROBE_MAX_MIB:-52}" --install-test-cia --games-folder --hle-dsp-fixture --require-native --timeout 180
  # A passing pixel test without exercising the new decoder is insufficient.
  grep -Eq "RGSS3 PNG: linear decoder ok \(384x960, peak work=[1-9][0-9]*, retained work=0\)" "$out/ordinary-heap/image-heap.txt.runtime.log"
  # Verify both huge image loads took the fallback, and both allocations were released.
  log="$out/ordinary-heap/image-heap.txt.runtime.log"
  [[ $(grep -cF 'RGSS3 PNG: linear mega backing 400x12288 (19660800 bytes)' "$log") -eq 2 ]]
  [[ $(grep -cF 'RGSS3 PNG: linear mega backing released (19660800 bytes)' "$log") -eq 2 ]]
  [[ $(grep -Ec 'RGSS3 PNG: linear decoder ok \(400x12288, peak work=[1-9][0-9]*, retained work=0\)' "$log") -eq 2 ]]
fi
xvfb-run -a -s "-screen 0 1280x900x24" python3 "$root/tools/run-local-probe.py" \
  --azahar /opt/tools/azahar/AppRun --runtime "$cia" --out "$out/frame-starvation" \
  --only frame_skip_overload.rb --install-test-cia --games-folder --hle-dsp-fixture --require-native --screenshot --timeout 120
for profile in standard scaled; do
  extra=()
  if [[ "$profile" == scaled ]]; then extra+=(--transition-scaled); fi
  xvfb-run -a -s "-screen 0 1280x900x24" python3 "$root/tools/run-local-probe.py" \
    --azahar /opt/tools/azahar/AppRun --runtime "$cia" --out "$out/pressure-$profile" \
    --only vram_pressure.rb "${extra[@]}" --install-test-cia --games-folder --require-native --screenshot --timeout 180
  if grep -Ei 'out of (VRAM|linear memory)' "$out/pressure-$profile/vram-pressure.txt.runtime.log"; then
    echo "VRAM allocation failure under pressure: $profile"; exit 1
  fi
done
xvfb-run -a -s "-screen 0 1280x900x24" python3 "$root/tools/run-local-probe.py" \
  --azahar /opt/tools/azahar/AppRun --runtime "$cia" --out "$out/regression" \
  --only map_transition.rb --only atlas_extended.rb --only save_roundtrip.rb --only audio_lifecycle.rb \
  --only audio_interruption.rb --only audio_continuity.rb --only asset_resolution.rb \
  --install-test-cia --games-folder --hle-dsp-fixture --require-native --timeout 120
for profile in hold tap; do
  xvfb-run -a -s "-screen 0 1280x900x24" bash -c '
    extra=(); [[ "$1" == tap ]] && extra+=(--short-taps)
    python3 "$2/tools/run-input-probe.py" --azahar /opt/tools/azahar/AppRun --runtime "$3" \
      --out "$4/input-$1" --display "$DISPLAY" --install-test-cia --games-folder --v10 "${extra[@]}"
  ' _ "$profile" "$root" "$cia" "$out"
done
mkdir "$out/SD-compat"
cp "$root"/compat/v10/*.rb "$root"/compat/v10/mkxp.json "$out/SD-compat/"
printf 'Runtime source: %s\nPackaging source: %s\n' "$source" "${GITHUB_SHA:-local}" > "$out/SOURCE-COMMIT.txt"
cp "$root/packaging/DEVICE-TEST.md" "$out/README.md"
cat >> "$out/README.md" <<'EOF'

Hardware blackout repair candidate: mandatory standard and scaled synthetic VRAM pressure,
map transition, installed input single taps/holds, save restart, and audio API tests.
Install SD-compat files into existing game directory only after backing up configuration.
Preserve original assets, inventory, and saves. Smooth audio and actual hardware gameplay
remain unverified. Do not replace a different title with this title ID.
EOF
(cd "$out" && sha256sum RGSS3-New3DS-DEVICE-TEST.cia > SHA256SUMS.txt)
