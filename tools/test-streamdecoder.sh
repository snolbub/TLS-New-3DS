#!/usr/bin/env bash
# Tests only generated tones. Requires host ffmpeg, libvorbis-dev, C++.
# both-mp3 additionally needs libmpg123-dev.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UP="${1:-$ROOT/upstream/rmxp3ds/runtime}"
VARIANT="${2:-both-ogg}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ffmpeg -hide_banner -loglevel error -f lavfi -i 'sine=frequency=440:duration=2:sample_rate=22050' -ac 1 "$TMP/mono.wav"
ffmpeg -hide_banner -loglevel error -i "$TMP/mono.wav" -c:a libvorbis "$TMP/mono.ogg"
ffmpeg -hide_banner -loglevel error -i "$TMP/mono.wav" -ac 2 -c:a libvorbis "$TMP/stereo.ogg"
flags=(-DTLS_HAVE_VORBIS)
pkgs=(vorbisfile)
fixtures=("$TMP/mono.wav" "$TMP/mono.ogg" "$TMP/stereo.ogg")
if [[ "$VARIANT" == both-mp3 ]]; then
  ffmpeg -hide_banner -loglevel error -i "$TMP/mono.wav" -c:a libmp3lame -b:a 64k "$TMP/mono.mp3"
  ffmpeg -hide_banner -loglevel error -i "$TMP/mono.wav" -ac 2 -c:a libmp3lame -q:a 4 "$TMP/stereo.mp3"
  flags+=(-DTLS_HAVE_MP3)
  pkgs+=(libmpg123)
  fixtures+=("$TMP/mono.mp3" "$TMP/stereo.mp3")
fi
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all \
  "${flags[@]}" -I"$UP/3ds/platform" $(pkg-config --cflags "${pkgs[@]}") \
  "$ROOT/tests/native/streamdecoder_test.cpp" $(pkg-config --libs "${pkgs[@]}") -o "$TMP/test"
"$TMP/test" "${fixtures[@]}"
