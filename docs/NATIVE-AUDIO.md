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

## Candidate patch added (not yet cross-compiled)

`patches/0002-ndsp-pcm-streaming-draft.patch` introduces a bounded PCM8/PCM16
WAV reader and an NDSP double/triple-buffered streaming worker, with separate
BGM, BGS, ME and SE voices, basic volume, pitch, fade, loop and seek operations.
The portable reader was tested with host C++14 and UBSan. NDSP thread scheduling,
hardware buffer lifecycle, sample positions, media pause/resume, concurrent
mixing, failure paths, musical-effect interruption/resumption and suspend
behavior remain unverified. Vorbis/MP3 are explicitly unsupported in this
candidate. No claim of audible output is made. There is no new binary.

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
