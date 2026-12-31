#!/usr/bin/env bash
# Disposable CI-only package. This is not a release RSF or a hardware install.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 2 ]] || { echo "Usage: package-smoke.sh RUNTIME.elf NEW_OUTPUT_DIR" >&2; exit 2; }
elf=$1
out=$2
arm-none-eabi-readelf -h "$elf" | grep -q 'Machine:.*ARM'
python3 "$ROOT/tools/cia-smoke.py" generate "$out"
bannertool makesmdh -s "RGSS3 Runtime Test" -l "Synthetic runtime test" -p "Homebrew" -i "$out/icon.png" -o "$out/icon.smdh"
bannertool makebanner -i "$out/banner.png" -a "$out/silence.wav" -o "$out/banner.bnr"
# makerom's documented generic app descriptor is deliberately not a reviewed
# New 3DS production access profile. The fixed test ID is for isolated CI only.
makerom -f cia -target t -desc app:4 -elf "$elf" -rsf "$out/smoke.rsf" \
  -icon "$out/icon.smdh" -banner "$out/banner.bnr" -o "$out/runtime-test.cia"
python3 "$ROOT/tools/cia-smoke.py" inspect "$out/runtime-test.cia"
