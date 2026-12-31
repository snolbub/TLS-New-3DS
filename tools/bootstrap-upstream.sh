#!/usr/bin/env bash
# Bootstrap the exact upstream revision from a Git checkout or source ZIP.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UP="$ROOT/upstream/rmxp3ds"
PIN=8781764632ff86f28c43ad6c41e83e03d91b2e2e
RUNTIME=73ada718ebbc347f6de2761261c06d672e881185
if [[ ! -f "$UP/.devcontainer/Dockerfile" ]]; then
  if git -C "$ROOT" ls-files --stage upstream/rmxp3ds 2>/dev/null | grep -q '^160000 '; then
    git -C "$ROOT" submodule update --init --recursive
  else
    mkdir -p "$ROOT/upstream"
    git clone --no-checkout https://github.com/michvllni/rmxp3ds.git "$UP"
    git -C "$UP" checkout --detach "$PIN"
    git -C "$UP" submodule update --init --recursive
  fi
fi
[[ "$(git -C "$UP" rev-parse HEAD)" == "$PIN" ]]
[[ "$(git -C "$UP/runtime" rev-parse HEAD)" == "$RUNTIME" ]]
printf 'Verified upstream %s / runtime %s\n' "$PIN" "$RUNTIME"
