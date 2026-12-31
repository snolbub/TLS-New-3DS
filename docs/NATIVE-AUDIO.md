# Mandatory native audio

Verified from pinned mkxp-z-3ds source:
https://github.com/michvllni/mkxp-z-3ds/blob/73ada718ebbc347f6de2761261c06d672e881185/3ds/platform/audio3ds.cpp

The Audio implementation is a no-op; positions are always 0. No Ruby shim or
asset conversion alone can restore sound. Native backend work is P0.
Local supplied Audio.zip inventory had 491 OGG, 156 WAV, 53 MP3, 1 OGA
files; no audio bytes or filenames were published. Treat OGA as a container
candidate, verify actual codecs locally.

## Implementation plan
1. Reproduce the pinned build and record binary hash. Keep the working v9/v10
   runtime available separately; do not overwrite the user's working install.
2. Implement NDSP lifecycle and a synthetic sine-tone PCM queue test on the
   native hardware, including coherent linear buffers, flush, channel cleanup
   and thread synchronization. Verify emulator and physical audio separately.
3. Add streaming Ogg Vorbis and MP3 decoding, WAV PCM support and bounded
   buffer allocation. Resolve paths through the runtime filesystem rather
   than assuming all files are loose; verify seek/loop and decode errors.
4. Integrate BGM/BGS streams, ME playback, SE mixing, pitch/volume/fade/reset
   and positions. Add concurrency and resource lifetime tests.
5. Test actual local game audio with the user-owned installation only; record
   audible hardware playback, overlap, transitions and responsive gameplay.

The RGSS3 synthetic audio probe requires a progressing playback position and
is expected to fail on the silent baseline. It can't certify actual audio
output on its own. The pinned baseline itself still has no functional audio backend.

## Initial PCM candidate (historical baseline)

`patches/0002-ndsp-pcm-streaming-draft.patch` introduces a bounded PCM8/PCM16
WAV reader and an NDSP double/triple-buffered streaming worker, with separate
BGM, BGS, ME and SE voices, basic volume, pitch, fade, loop and seek operations.
The portable reader was tested with host C++14 and UBSan. NDSP thread scheduling,
hardware buffer lifecycle, sample positions, media pause/resume, concurrent
mixing, failure paths, musical-effect interruption/resumption and suspend
behavior remain unverified. Vorbis/MP3 are explicitly unsupported in this
candidate. These statements describe the initial candidate only; see the current results below.

To repeat the optional local asset scan after applying the audio candidate:

```sh
c++ -std=c++14 -Iupstream/rmxp3ds/runtime/3ds/platform \
  tests/native/pcmwave_scan.cpp -o /tmp/tls-pcm-scan
# Bash array, local private installation only.
mapfile -d '' wavs < <(find /path/to/local/Audio -type f -iname '*.wav' -print0)
/tmp/tls-pcm-scan "${wavs[@]}"
```

The scanner emits aggregate counts only. The portable parser now also expands
unsigned PCM8 into signed PCM16 NDSP buffers and accepts the supplied 6 kHz
WAV. One malformed RIFF file remains rejected rather than silently reading
outside declared bounds.

## Combined candidate status (2026-12-31)

The cloud-compiled combined candidate (run 53002348554) has working PCM WAV,
Vorbis, and MPEG audio position tests in Azahar. Synthetic 440 Hz output was
captured for Vorbis and MP3. An additional lifecycle probe verified all three
formats wrap at the four-second fixture boundary and fade to a stopped
position; 50% and 150% pitch produced a 3:1 position-advance ratio and the
expected synthetic 220 Hz and 660 Hz captured signals. BGS fade and audio
restart after exercising one-shot channels passed. This is not proof of
individual ME/SE audibility, ME interruption/resumption, native SD latency,
hardware audio timing, or suspend/resume.

For a local capture of synthetic signed 16-bit little-endian stereo PCM
at 44100 Hz, verify dominant expected tone windows with:

```sh
python3 tools/check-pcm-capture.py /path/to/synthetic.pcm --expected 220 440 660
```

The capture checker reads bounded 100 ms windows and checks actual energy
at expected tones, not just API positions. It distinguishes signal presence
from certification of smooth playback; no game music or raw capture is
required in source control. Use the HLE-only generated DSP test fixture in
the emulator, not on physical hardware.

## Musical-effect interruption candidate

The pinned desktop audio implementation has an ME watcher that temporarily
pauses BGM and resumes it afterwards. The initial NDSP candidate lacks that
state transition. On the verified combined binary, the synthetic
audio_interruption probe reproduced BGM advancing during ME, while BGS
correctly kept advancing. Patch 0006 implements a narrow NDSP channel
pause/resume: successful ME starts pause BGM, natural completion, explicit
stop and fade completion resume it, replacement BGM remains paused, and
explicitly stopped BGM does not restart. Failed ME opens preserve the current
state. This uses immediate pause/resume, not the upstream desktop fade envelope.

The C++14 mock-NDSP test compiles the actual patched implementation and
checks state/queue behavior with synthetic WAV streams; UBSan passed. The
real native cross-compile, Azahar output/position behavior, and smooth
hardware transitions remain pending. The new combined CI gate covers
ME pause, ambient continuity, natural/explicit/fade resume, new BGM during
ME and no resurrection after stop. No game audio is included.
