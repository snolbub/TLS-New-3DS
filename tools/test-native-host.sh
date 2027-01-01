#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UP="${1:-$ROOT/upstream/rmxp3ds/runtime}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
units=(vxatlaspage pcmwave texpoolbudget)
if [[ "${TLS_ADAPTIVE_LINEAR_HEAP:-0}" == 1 ]]; then units+=(heapbudget3ds); fi
for unit in "${units[@]}"; do
  "${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all \
    -I"$UP/src/display/gl" -I"$UP/3ds/platform" "$ROOT/tests/native/${unit}_test.cpp" -o "$TMP/$unit"
  "$TMP/$unit"
done
