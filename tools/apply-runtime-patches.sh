#!/usr/bin/env bash
# Apply the experimental native changes to the exact pinned source.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
runtime="${1:-$ROOT/upstream/rmxp3ds/runtime}"
pin=73ada718ebbc347f6de2761261c06d672e881185
[[ "$(git -C "$runtime" rev-parse HEAD)" == "$pin" ]] || { echo "Unexpected runtime revision" >&2; exit 1; }
case "${2:-both}" in
  atlas) files=("$ROOT/patches/0001-vx-3ds-paged-atlas.patch");;
  audio|audio-ogg) files=("$ROOT/patches/0002-ndsp-pcm-streaming-draft.patch");;
  both|1|both-ogg|both-mp3) files=("$ROOT/patches/0001-vx-3ds-paged-atlas.patch" "$ROOT/patches/0002-ndsp-pcm-streaming-draft.patch");;
  *) echo "Choose atlas, audio, both, audio-ogg, both-ogg, or both-mp3" >&2; exit 2;;
esac
git -C "$runtime" apply --check "${files[@]}"
git -C "$runtime" apply "${files[@]}"
case "${2:-both}" in
  atlas|both|1|both-ogg|both-mp3)
    shader="$ROOT/patches/0004-vx-native-animated-shader.patch"
    git -C "$runtime" apply --check "$shader"
    git -C "$runtime" apply "$shader"
    ;;
esac
case "${2:-both}" in
  audio-ogg|both-ogg|both-mp3)
    codec="$ROOT/patches/0003-ogg-vorbis-streaming-draft.patch"
    git -C "$runtime" apply --check "$codec"
    git -C "$runtime" apply "$codec"
    ;;
esac
case "${2:-both}" in
  both-mp3)
    codec="$ROOT/patches/0005-mp3-streaming-draft.patch"
    git -C "$runtime" apply --check "$codec"
    git -C "$runtime" apply "$codec"
    me="$ROOT/patches/0006-ndsp-me-interruption.patch"
    git -C "$runtime" apply --check "$me"
    git -C "$runtime" apply "$me"
    ;;
esac
case "${2:-both}" in
  atlas|both|1|both-ogg|both-mp3)
    memory="$ROOT/patches/0008-vram-cache-budget.patch"
    git -C "$runtime" apply --check "$memory"
    git -C "$runtime" apply "$memory"
    ;;
esac
if [[ "${TLS_LINEAR_PNG_FALLBACK:-0}" == 1 ]]; then
  png="$ROOT/patches/0010-linear-png-fallback.patch"
  git -C "$runtime" apply --check "$png"
  git -C "$runtime" apply "$png"
fi
if [[ "${TLS_ADAPTIVE_LINEAR_HEAP:-0}" == 1 ]]; then
  [[ "${2:-both}" == both-mp3 ]] || { echo "Adaptive heap experiment requires both-mp3" >&2; exit 2; }
  heap="$ROOT/patches/0009-adaptive-linear-heap.patch"
  git -C "$runtime" apply --check "$heap"
  git -C "$runtime" apply "$heap"
fi
presentation="$ROOT/patches/0011-bounded-frame-skip-and-texture-diagnostics.patch"
git -C "$runtime" apply --check "$presentation"
git -C "$runtime" apply "$presentation"
echo "Experimental source applied; build and test before distributing."
