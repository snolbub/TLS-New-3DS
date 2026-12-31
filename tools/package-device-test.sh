#!/usr/bin/env bash
# Build an explicit New 3DS profile candidate. Hardware remains unverified.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 2 ]] || { echo "Usage: package-device-test.sh RUNTIME.elf NEW_OUTPUT_DIR" >&2; exit 2; }
elf=$1
out=$2
arm-none-eabi-readelf -h "$elf" | grep -q 'Machine:.*ARM'
python3 "$ROOT/tools/cia-smoke.py" generate "$out"
bannertool makesmdh -s "RGSS3 Runtime Dev" -l "RGSS3 runtime - New 3DS development build" -p "Homebrew" -i "$out/icon.png" -o "$out/icon.smdh"
bannertool makebanner -i "$out/banner.png" -a "$out/silence.wav" -o "$out/banner.bnr"
# No generic access descriptor preset: it silently ignores N3DS settings.
makerom -f cia -target t -elf "$elf" -rsf "$ROOT/packaging/new3ds-device-test.rsf" \
  -icon "$out/icon.smdh" -banner "$out/banner.bnr" -o "$out/RGSS3-New3DS-DEVICE-TEST.cia"
python3 "$ROOT/tools/cia-smoke.py" inspect "$out/RGSS3-New3DS-DEVICE-TEST.cia"
