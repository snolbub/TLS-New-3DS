#!/usr/bin/env bash
# Tests only generated tones. Requires host ffmpeg, libvorbis-dev and a C++ compiler.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UP="${1:-$ROOT/upstream/rmxp3ds/runtime}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ffmpeg -hide_banner -loglevel error -f lavfi -i 'sine=frequency=440:duration=2:sample_rate=22050' -ac 1 "$TMP/mono.wav"
ffmpeg -hide_banner -loglevel error -i "$TMP/mono.wav" -c:a libvorbis "$TMP/mono.ogg"
ffmpeg -hide_banner -loglevel error -i "$TMP/mono.wav" -ac 2 -c:a libvorbis "$TMP/stereo.ogg"
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all \
  -DTLS_HAVE_VORBIS -I"$UP/3ds/platform" $(pkg-config --cflags vorbisfile) \
  "$ROOT/tests/native/streamdecoder_test.cpp" $(pkg-config --libs vorbisfile) -o "$TMP/test"
"$TMP/test" "$TMP/mono.wav" "$TMP/mono.ogg" "$TMP/stereo.ogg"
