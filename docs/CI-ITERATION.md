# Cloud build checkpoint — 2026-12-31

The GitHub write blocker was resolved: development/runtime-compatibility was
created and the prior report committed as 1fa6fde. The recovered source
checkpoint is f37fe36. This iteration adds a four-way build matrix:
unmodified baseline, atlas, audio, combined. Each runs in a clean checkout.
Native feature gates are independent; the baseline records failures without
calling them release passes. All four run generic engine and rendered-pixel
tests; artifacts include an experimental binary when the build reaches that
stage, and logs/screenshots when available. No game files or saves are used.

Local checks: v10 validator, shell syntax, Python bytecode compilation, C++14
UBSan atlas geometry and PCM8/PCM16 tests passed. These are not ARM compilation
or audio audibility tests. The cloud jobs have not yet been verified.

## Cloud run and save regression follow-up

Remote source snapshot bfeef78adc9b15cfd8e5012efd36d8e4e4ddf234 triggered
https://github.com/snolbub/TLS-New-3DS/actions/runs/52995886444 .
At this checkpoint all static checks succeeded; atlas/baseline were running,
audio/combined queued. No ARM binary or native gameplay result verified yet.

A new synthetic save probe on the recovered baseline successfully serialized
and reloaded a 222-byte Ruby Marshal payload (RGSS3 Table, Color, Rect, basic
inventory/location). A second launch on the same isolated virtual SD verified
all values after restarting Azahar. The first restart pair failed because
Xorg's old display lock prevented the emulator from starting; a new display
fixed that test-infrastructure issue and both test cases passed. This does NOT
verify compatibility with original TLS saves or saving during gameplay.

Local runner: --only save_roundtrip.rb runs both launches. Cloud smoke adds
the same-process save roundtrip gate; the restart gate remains local because
upstream smoke starts a fresh virtual SD each time. Follow-up saved separately
without triggering a second cloud matrix while the initial one is running.
