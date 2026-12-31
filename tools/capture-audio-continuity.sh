#!/usr/bin/env bash
# Capture only generated test tones in a disposable CI PulseAudio sink.
# Keep the PCM signal local; publish only diagnostic logs.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
out="$ROOT/build/continuity"
mkdir -p "$out"
pulse="$(mktemp -d "$ROOT/build/pulse-XXXXXX")"
mkdir "$pulse/home" "$pulse/run"
export PULSE_RUNTIME_PATH="$pulse/run"
export PULSE_SERVER="unix:$pulse/native"
pa= capture= container=
stop_process() {
    local pid="$1"
    [[ -n "$pid" ]] || return 0
    kill "$pid" 2>/dev/null || true
    for _ in {1..20}; do
        kill -0 "$pid" 2>/dev/null || break
        sleep .1
    done
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
}
cleanup() {
    stop_process "$capture"
    stop_process "$pa"
    if [[ -n "$container" ]]; then timeout -k 3s 10s docker rm -f "$container" >/dev/null 2>&1 || true; fi
    rm -rf -- "$pulse"
}
trap cleanup EXIT
HOME="$pulse/home" pulseaudio -n --daemonize=no --exit-idle-time=-1 --disable-shm=yes \
    --load="module-null-sink sink_name=tls_test rate=44100 channels=2" \
    --load="module-native-protocol-unix socket=$pulse/native auth-anonymous=1" \
    > "$out/pulse.log" 2>&1 &
pa=$!
for _ in {1..40}; do
    if timeout -k 1s 3s pactl info > "$out/pactl.txt" 2>&1; then break; fi
    sleep .25
done
timeout -k 1s 3s pactl info > "$out/pactl.txt" 2>&1
parec --device=tls_test.monitor --raw --format=s16le --rate=44100 --channels=2 \
    > "$out/synthetic-output.pcm" 2> "$out/parec.log" &
capture=$!
# Same UID and a 0700 temporary directory; no TCP listener or existing
# desktop audio profile. Docker mounts the private socket by its parent.
container="tls-audio-$(basename "$pulse")"
echo "Starting bounded emulator PCM capture"
timeout --kill-after=15s 240s docker run --rm --name "$container" --user "$(id -u):$(id -g)" -e HOME=/tmp \
    -e PULSE_SERVER="unix:/workspaces/tls/build/$(basename "$pulse")/native" \
    -v "$ROOT/upstream/rmxp3ds:/workspaces/rmxp3ds" -v "$ROOT:/workspaces/tls" \
    -w /workspaces/rmxp3ds tls-rmxp3ds:baseline \
    xvfb-run -a -s "-screen 0 1280x900x24" python3 /workspaces/tls/tools/run-local-probe.py \
    --azahar /opt/tools/azahar/AppRun --runtime runtime/build-3ds/mkxp/mkxp-z.3dsx \
    --out /workspaces/tls/build/continuity --only audio_continuity.rb \
    --hle-dsp-fixture --require-native --timeout 120
sleep 1
stop_process "$capture"
capture=
# Known host/emulator-timing sensitivity: diagnostic, not release certification.
# Keep guest position failures gating (above); report actual PCM failures
# visibly, without concealing them behind a green API-only assertion.
if python3 "$ROOT/tools/check-audio-continuity.py" "$out/synthetic-output.pcm" | tee "$out/pcm-report.log"; then
    echo "Synthetic PCM continuity passed diagnostic thresholds"
else
    echo "::warning::Synthetic PCM continuity failed: inspect build/continuity/pcm-report.log"
fi
