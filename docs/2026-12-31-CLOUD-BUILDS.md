# Native build and mixed-map/Vorbis iteration — 2026-12-31

## Verified cloud build results

Run: https://github.com/snolbub/TLS-New-3DS/actions/runs/52995886444
Commit bfeef78adc9b15cfd8e5012efd36d8e4e4ddf234.

- Static checks passed (including Ruby syntax). Baseline and atlas-only
  devkitARM cross-compilation and headless Azahar smoke tests passed: upstream
  engine 20 checks, renderer 27 checks each.
- Baseline retained expected black VX tile pixels and audio position 0 -> 0.
  Downloaded artifact 18342317936; ZIP CRC checked. The new baseline .3dsx is
  10,620,428 bytes, SHA256
  7420f3f1cb4ed4dd5c887626f0de0dc2f62cd0bdaa8b7f7a9ad420e76498ffbc
  (matches the build's checksum).
- Atlas-only native candidate passed formerly black B, D, and A5 tile tests
  with RGB [255,20,20]. Bitmap, sprite and all four atlas-page tests passed.
  Audio is intentionally unpatched in this variant. Downloaded artifact
  18343216328; ZIP CRC checked. The .3dsx is 10,620,836 bytes, SHA256
  117df9adfc8c7602bdeb03fdb179bdce006b6f44f00c6695af350f154bec1f5e
  (matches the build's checksum).
- Audio-only/combined were still running at checkpoint, not claimed passed.

## Mixed-map testing revealed a second bug

A new RGSS3 fixture uses all nine proper-sized tileset sheets, solid distinct
colors, an overlay, full shadow, and an animation cycle. It was run on the
downloaded, checksum-verified atlas-only cloud .3dsx in local Azahar 2127.1.1.
Result: A3, C, D and overlay passed, but A1, A2, A4, A5, B, E, shadow and
animation failed with black or misplaced colors. This proves the simple
single-sheet test was not sufficient.

Pinned 3ds/display/gl3ds.cpp only recognizes the XP tilemap vertex shader.
The separate VX Ace vertex shader (tilemapvx.vert) was treated as Unknown, so
its translation and animated offsets were ignored whenever A1 is present.
Patch 0004 adds a native shader kind, translation and CPU animation coordinates
following the upstream GLSL predicates. Its host geometry test passed;
cross-compilation and mixed-map validation remain pending. The first
atlas-only build is NOT a complete graphics fix.

## OGG / OGA streaming candidate

The supplied Audio.zip contains 491 OGG, 1 OGA, 156 WAV, and 53 MP3 files.
Patch 0003 introduces a format-neutral streaming decoder; the 3DS path uses
the devkitPro fixed-point Tremor/Vorbis portlib if present. A host
libvorbisfile version uses the same callback/seek/loop/frame logic. The user
audio files stay local; none were uploaded. Native decoder support is
conditioned on the portlib being installed, and OGG position and concurrent
BGS tests fail the OGG candidate gate if absent.

Synthetic mono and stereo OGG plus PCM WAV passed host UBSan decode, seek,
EOF and looping checks. On a local scan of all 492 OGG/OGA files, the host
decoder accepted 492, verified read/seek/end/loop in 492, and found nonzero
sample windows in 492. Native fixed-point decoding, NDSP audio output, and
audibility are NOT established by these results. MP3 remains outstanding.
The two library packages are distinct: the host libvorbisfile and the 3DS
libvorbisidec (Tremor). Host tests do not certify native DSP output.

All four patches applied in sequence to a clean subset reconstructed from
the pinned upstream files. Host PCM, atlas geometry, animation predicate
and stream decoder tests passed. Python v10 validation and shell syntax
checks passed.

## Next actions

Compile patch 0004 with the newest atlas candidate and repeat the mixed
map test. Compile combined OGG candidate separately, inspect whether the image
contains 3ds-libvorbisidec and 3ds-libogg, and test audio position and actual
sound output. If packages are missing, build or source the pinned portlibs
rather than claiming OGG support. Original game asset gaps remain. No new
hardware FPS or CIA installation evidence.
