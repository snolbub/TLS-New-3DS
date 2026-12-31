# TLS New 3DS: experimental compatibility development

This repository contains compatibility adapters and tests for running a locally
supplied RPG Maker VX Ace installation on New Nintendo 3DS using the upstream
rmxp3ds / mkxp-z-3ds runtime. It is not the game itself or a stable port.
No game assets, save files, original game scripts or audio are distributed.
The source-only project is GPL-3.0-or-later; the upstream submodule preserves
its own GPL-3.0 license and the nested runtime's GPL-2.0-or-later license.

## Current state

The v9 compatibility patch was reported to boot the title and begin gameplay
on actual New 3DS hardware. v10 is included, with timing, font and map probes,
but awaits hardware verification. Native audio is a silent stub in the pinned baseline. The combined candidate
now passes synthetic mixed VX atlas, animation, alpha, save roundtrip and
WAV/OGG/MP3 playback-position gates in Azahar. A synthetic waveform was
captured for OGG and MP3; timing gaps remain. The v10 native input double-poll
fix is tested in Azahar; game-specific wrappers, full-game rendering, original
asset compatibility, physical hardware audio/performance and CIA installation
remain unverified.

## Reproduce the runtime baseline

On a Linux host with Docker:

```sh
git clone --recurse-submodules https://github.com/snolbub/TLS-New-3DS.git
cd TLS-New-3DS
bash tools/build-and-test.sh
```

If using the source-only ZIP rather than a Git clone, run the same script; it bootstraps the exact upstream source automatically.

The script builds the upstream pinned Docker environment, cross-compiles CRuby,
SDL dependencies and the runtime, runs upstream engine/render smoke tests and
a new RGSS3 map/audio probe in headless Azahar. The baseline records missing native capabilities without claiming release readiness.
Set TLS_EXPERIMENTAL_RUNTIME=atlas, audio, both, both-ogg, or both-mp3 to apply candidate patches
and gate the corresponding features. CI runs isolated variants on push;
artifacts are experimental even when their gates pass. Upstream smoke tests
alone are not evidence of game compatibility. No game data or copyrighted audio is required; the probe generates a
synthetic tone and a solid-color tile.

For Debian trixie without Docker, use the upstream
`tools/setup-workspace.sh` within the checked-out submodule, source its
environment file, then use the documented build commands in the upstream CI.
For Codex Cloud, select this repository, enable package manager domains and
only the additional upstream download hosts required by its pinned setup;
reuse the upstream environment rather than repeatedly installing dependencies.

## Apply the compatibility patch locally

```sh
python3 tools/install-patch.py /path/to/sd/rmxp3ds/games/TLS
```

The installer only copies source/config files from compat/v10 and generates a
case-insensitive inventory from locally present Audio and Graphics folders.
It never copies assets into the repository. Existing saves and original
archive files remain untouched. The original v10 inventory is deliberately
regenerated from the user's installation instead of published. Reinstall v9
via the previous personal download if necessary; to revert only experimental
render settings copy 3ds_safe_render_settings.json over mkxp.json.

## CIA packaging

`tools/package-cia.sh` wraps makerom for a native ARM ELF and explicitly
supplied homebrew RSF, icon and banner. See docs/RELEASE.md. It is a packaging
workflow, not a finished CIA; a proper title ID, New 3DS memory permissions,
and HOME Menu launch behavior must be verified before release. The game data
remains on SD and is never embedded into the package.

## Upstream and license

Pinned upstream: https://github.com/michvllni/rmxp3ds at
8781764632ff86f28c43ad6c41e83e03d91b2e2e; its nested mkxp-z-3ds submodule
is 73ada718ebbc347f6de2761261c06d672e881185. Neither repository is modified
or relicensed here. See the individual LICENSE files after checkout.
The upstream project targets RPG Maker XP first, so RGSS3-specific tests
are necessary.

Read docs/RELEASE.md and docs/NATIVE-AUDIO.md for acceptance criteria and
native audio work. Do not upload the game files, screenshots containing
original assets, audio, diagnostic logs containing private paths, or saves.

## Experimental native regression work (2026-12-31)

The supplied Azahar AppImage now runs isolated synthetic probes locally.
See [the development report](docs/2026-12-31-ITERATION.md) for measured
failures and candidate fixes. The original pinned runtime remains the default.
To apply and build the independent candidate patches in a clean, properly
configured devkitPro environment:

```sh
TLS_EXPERIMENTAL_RUNTIME=atlas bash tools/build-and-test.sh
# On a separate clean upstream checkout:
TLS_EXPERIMENTAL_RUNTIME=audio bash tools/build-and-test.sh
# Both together:
TLS_EXPERIMENTAL_RUNTIME=both bash tools/build-and-test.sh
```

The final combined capability gate intentionally fails until both features work.
Native patches have NOT been cross-compiled. They are reviewable development
candidates, not a release. The audio draft supports PCM8/PCM16 WAV only; compressed
formats and ME/BGM interaction and suspend/resume require implementation and
hardware verification. For an already built runtime and installed emulator:

```sh
xvfb-run -a python3 tools/run-local-probe.py --azahar /path/to/azahar \
  --runtime /path/to/mkxp-z.3dsx --out build/local-probes
```

Add `--require-native` to enforce native capability gates. This test runner
uses a fresh virtual SD card and synthetic content; it never needs real saves.

For local Azahar HLE tests, use the local probe runner with --hle-dsp-fixture.
This generates an empty DSP1 test container in a disposable virtual SD; it is
not actual hardware firmware. Never install this fixture on a physical console.
