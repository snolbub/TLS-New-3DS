# TLS iteration: native renderer/audio diagnosis

Date: 2026-12-31. Runtime baseline: the previously supplied 10,620,428-byte
`mkxp-z.3dsx`, not a newly compiled executable.

## Verified in this session

- Recovered commit e1e7440, v10 compatibility files, original local asset
  archives, previous emulator report, and user-supplied Azahar AppImage.
- Azahar 2127.1.1 ran locally using a TCP Xorg dummy display (the environment
  blocks Unix sockets and lacks Xvfb). The host uses Mesa llvmpipe.
- The upstream hello program wrote `RMXP3DS_TEST hello PASS frames=60 new3ds=1`.
- The baseline RGSS3 probe completed: tile sampled black; audio playback
  position remained 0. The engine logged texture larger than 1024:
  1024x2048. The independent diagnostics found normal bitmap and sprite
  pixels correct, B/D/A5 tiles black even with hi-res disabled.
- Initial two 1024x1024 texture experiment failed; runtime logged VRAM
  allocation failure. Revised four 1024x512 page experiment succeeded:
  red, green, blue and yellow synthetic pixels all correct.
- The standalone local probe runner reproduced the results in a fresh
  virtual SD card and completed with baseline expectations. It is not a
  passing release test. Run with --require-native when a patched binary exists.
- Host C++14/UBSan tests passed for four-page band clipping, page selection,
  native PCM8/PCM16 WAV reading, mono/stereo, seek, loop, odd chunk padding and
  truncated input. Python v10 validation passed; shell scripts checked.
- Both native patches applied cleanly to a fresh checkout of the fetched
  source subset for pinned revision 73ada718ebbc347f6de2761261c06d672e881185.
  This is patch applicability, not full runtime compilation.

## Candidate code

1. Native-only VX Ace atlas paging: original virtual coordinates stay
   1024x2048. Four physical textures of 1024x512 preserve source pixels and
   quad order; clipped blits are assigned to pages and texture coordinates
   rebased at draw time. Ground/above layering and existing autotile geometry
   stay in the engine. Hi-res duplication is disabled for these 3DS atlases.
   The four-page render-target feasibility is verified, but the integrated
   candidate requires actual compilation and regression testing.
2. Native NDSP PCM8/PCM16 draft: opens assets via the existing runtime filesystem,
   streams bounded PCM16 output buffers, separates BGM/BGS/ME/SE, supports basic pitch,
   volume, looping, seek, fade and position. The portable parser is tested;
   native API calls, buffer synchronization, suspend/resume and hardware
   playback are NOT verified. OGG, MP3, and MIDI are not implemented.
   No early claim is made about gameplay audio. A local-only host scan of
   the user's 156 WAVs successfully decoded and sought in 155, with nonzero
   sample windows in all 155. One was rejected because its RIFF size exceeds
   its physical file length. No samples were exported.

## Full game startup

A separate copy of the supplied data, graphics, fonts, system files and audio
was staged on an emulated SD card. The unmodified v10 setup initially failed
with missing custom title image `Graphics/Titles1/TLS Title`. This file was
not in either supplied Graphics archive or the old SD package. A clearly
marked synthetic placeholder was used for diagnosis in a separate SD copy;
it revealed the next missing asset, `Graphics/System/titlescreen/Window`.
A separate diagnostic copy of the supplied generic window skin let the
title initialization proceed to the BGM request and native input bridge,
then it failed on absent `Graphics/System/titlescreen/Selectbar`.
A third temporary diagnostic substitute for Selectbar allowed the real
title scene to run and render a menu at 544x416 logical resolution. The
game's internal timing report measured 60-61.3 logical updates/s, graphics
update 3.2-5.1 ms and input update 8.6-9.1 ms. The Azahar UI screenshot
reported about 45% emulator speed and 19 app FPS, so those logical timing
figures must NOT be treated as physical 3DS frame rate. An isolated follow-up used XTest keyboard events mapped to D-pad down/up
and A on the primary Azahar window. The game accepted confirmation:
Decision3 was requested, World_A1, World_A2 and World_B were resolved,
then map loading stopped at missing Graphics/Tilesets/field c. Neither
provided Graphics archive contains a matching filename. Actual exploration
and directional repeat remain unverified. These tests do not restore missing
original artwork. No source game data,
save data, or provided archives were modified. No copyrighted game assets or
diagnostic substitutions are included in the development deliverables.

## Build/repository blockers

- devkitARM/libctru, Docker, CMake, and Ruby were absent in this executor.
  apt.devkitpro.org and github.com did not resolve. An actual ARM toolchain,
  upstream source with dependencies, and build environment are required.
- GitHub integration rejected branch creation with HTTP 403. No remote
  commit was made. Source and local commit history are retained. The separately reported overnight bundle/commit was not available in this workspace or the Library search; this iteration uses the recovered e1e7440 history.
- Host emulator audio sink initialization failed, so audible output is not
  verified even independently of the runtime's current no-op backend.
- No CIA or new 3DSX has been built. The four-page probe is not the patched
  tilemap engine. Performance on physical New 3DS hardware is unknown.

## Next iteration

Compile the atlas-only patch first against pinned runtime and run all three
synthetic probes; inspect B/D/A5, autotiles, shadows, above-player flags, page
boundary seams, VRAM, draw count and FPS. Then compile NDSP-only and test a
synthetic WAV, position, completion, loops and concurrent effects before
integrating codecs. Verify real original local assets only when available;
do not fabricate missing art or publish game files.
