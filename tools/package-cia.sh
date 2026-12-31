#!/usr/bin/env bash
# Build a HOME Menu test package from a native runtime ELF, not from game data.
# Requires a reviewed homebrew RSF and original generic banner/icon.
set -euo pipefail
if [[ $# -ne 5 ]]; then
  echo "Usage: bash tools/package-cia.sh RUNTIME.elf HOME_BREW.rsf ICON.smdh BANNER.bnr OUTPUT.cia" >&2
  exit 2
fi
elf=$1; rsf=$2; icon=$3; banner=$4; output=$5
for path in "$elf" "$rsf" "$icon" "$banner"; do
  [[ -f "$path" ]] || { echo "Missing input: $path" >&2; exit 2; }
done
[[ "$output" == *.cia && ! -e "$output" ]] || { echo "Choose a new .cia output path" >&2; exit 2; }
command -v makerom >/dev/null
command -v arm-none-eabi-readelf >/dev/null
arm-none-eabi-readelf -h "$elf" | grep -q 'Machine:.*ARM'
makerom -f cia -target t -elf "$elf" -rsf "$rsf" -icon "$icon" -banner "$banner" -exefslogo -o "$output"
[[ -s "$output" ]]
sha256sum "$output"
echo "Package created; installability and hardware behavior are NOT yet verified."
