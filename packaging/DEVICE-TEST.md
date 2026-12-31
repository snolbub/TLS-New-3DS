# RGSS3 New 3DS device-test candidate — NOT a release

This CIA contains only the generic experimental runtime. No original game assets, music, game fonts,
saves, Nintendo firmware, synthetic DSP fixture, or proprietary keys
are included. It is built from the exact source commit listed in
SOURCE-COMMIT.txt in https://github.com/snolbub/TLS-New-3DS, using the pinned
upstream submodules, patches and devkitPro toolchain. The corresponding
source repository includes license notices and reproducible build scripts.

This candidate is uploaded only if its exact CIA passes structural and
content-hash checks, fresh-profile installation, mixed tile, audio API,
save restart and navigation tests in Azahar. The original game is not tested
by those synthetic checks. This revision contains the larger NDSP streaming
queue; the source build passed rendering, input, save, and audio API tests.
The separate PCM capture step timed out on the CI host, so smooth output
is not yet established. Hardware installation, HOME Menu launch, DSP
playback fidelity, suspend/resume, and actual New 3DS performance remain
unverified. Local PCM captures have shown intermittent distortion.
Do not treat this as a polished game or a stable release.

## Before any hardware test

- Use only a modded New Nintendo 3DS; back up your SD card and any saves.
- The test application's title ID is 000400000FF2A200. Check in FBI's
  Titles list that this ID is not already used. If present, stop rather
  than overwrite or delete anything.
- Verify SHA256SUMS.txt against the CIA. Do not install unrelated files.
- If you already have the runtime's working game SD layout, keep it.
  The generic runtime looks for sdmc:/rmxp3ds/games/<name>/ or
  sdmc:/rmxp3ds/game/. Use your own locally supplied installation, with
  its existing Game.ini, Data, Graphics, Audio and fonts.
- The native audio runtime requires the genuine console-local DSP firmware
  file from your own hardware at /3ds/dspfirm.cdc when using NDSP. Do NOT
  use the synthetic emulator fixture on physical hardware.
- Source-only compatibility updates can be applied locally using
  tools/install-patch.py in the repository. That installer does not
  replace game data or save files. Back up existing runtime config first.
- Install the CIA through your existing FBI homebrew setup and launch the
  generic runtime icon. If it fails to boot, stop and retain logs at
  /rmxp3ds/mkxp-stderr.txt and /3ds/SDL_Log.txt if present.
- Do not publish private logs with game data or paths. The CIA has no
  internal savedata allocation; game saves remain in the selected SD folder.

This is an optional development test, not a requirement to participate.

## Optional larger text experiment

The default v10 compatibility configuration is unchanged. For a local
test only, the repository's newer `compat/v10/3ds_large_text_settings.json`
sets fontScale to 1.22 instead of 1.08. Both profiles passed synthetic
font rendering on the exact installed emulator CIA; the larger profile
improved the smallest test line but may clip or reflow real game text.
Back up your existing mkxp.json first; to try the option copy the larger
profile over mkxp.json in your game folder, and restore the backup if
anything is cut off. Do not replace game assets or saves.
