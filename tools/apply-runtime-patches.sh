#!/usr/bin/env bash
# Apply the experimental native changes to the exact pinned source.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
runtime="${1:-$ROOT/upstream/rmxp3ds/runtime}"
pin=73ada718ebbc347f6de2761261c06d672e881185
[[ "$(git -C "$runtime" rev-parse HEAD)" == "$pin" ]] || { echo "Unexpected runtime revision" >&2; exit 1; }
case "${2:-both}" in
  atlas) files=("$ROOT/patches/0001-vx-3ds-paged-atlas.patch");;
  audio) files=("$ROOT/patches/0002-ndsp-pcm-streaming-draft.patch");;
  both|1) files=("$ROOT/patches/0001-vx-3ds-paged-atlas.patch" "$ROOT/patches/0002-ndsp-pcm-streaming-draft.patch");;
  *) echo "Choose atlas, audio, or both" >&2; exit 2;;
esac
git -C "$runtime" apply --check "${files[@]}"
git -C "$runtime" apply "${files[@]}"
echo "Experimental source applied; build and test before distributing."
