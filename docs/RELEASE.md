# Release requirements

A build is NOT release-ready until all gates are verified:
- Native audio: audible original BGM, BGS, ME and SE with loops, fades and transitions.
- RGSS3 tiles, panoramas, pictures, fonts and sprites: synthetic fixtures pass and
  a local installation renders the map with missing-asset diagnostics resolved.
- Input: tap once moves one menu selection; hold repeats deliberately; movement
  and confirm/cancel responsive, measured on actual New 3DS.
- Performance: target stable 30 FPS in representative maps where practical;
  use v10 frame timing report and hardware measurements, not emulator FPS alone.
- Saves: create, load and move between maps; verify on disposable local copies.
- CIA: review title ID for collisions and homebrew RSF permissions, memory mode,
  icon/banner (original or generic), and launch directly from HOME on New 3DS.
  Runtime must resolve the user-supplied game directory on SD.
  No proprietary keys, ROMs, assets or saves in any CI artifact.

The packaging script accepts input from a locally built ELF and reviewed RSF,
icon and banner. It does not generate a guessed application ID or install
an unverified package. Validate the ELF and run on emulator and hardware
before packaging, check the CIA with a compatible inspector, then test install
on an authorized modded New 3DS. Back up existing saves first.

The upstream renderer targets RGSS1 first. A successful RGSS1 engine check is
not evidence that VX Ace's TilemapVX renderer works; the RGSS3 capability probe
uses a synthetic tile, not a game map.

Current baseline: combined native cross-build and synthetic Azahar RGSS3,
WAV/OGG/MP3 playback, input, save restart and performance regression gates
passed; see the dated cloud build log for exact run IDs and hashes. Actual
New 3DS performance and full user-local compatibility remain unverified.

A separate CI-only CIA smoke step creates disposable generic metadata and
uses the documented makerom app descriptor, checks archive structure, and
installs and launches in a new Azahar profile. The first CIA regression
passed installation, bitmap/sprite and B/D/A5 diagnostics; expanded
installed-title mixed map, save restart/hash and synthetic audio lifecycle
checks also passed. A new gate validates the TMD and installed NCCH
content hashes and drives real emulated controls. The package is
not a release artifact. A separate explicit New 3DS device-test profile
is under review on development/new3ds-device-test. It will be uploaded
only after exact-package synthetic emulator installation and regression
checks pass; see packaging/DEVICE-TEST.md. Hardware verification and
audio fidelity remain open. The production helper remains unchanged.
