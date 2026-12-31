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

## Audio cloud failure follow-up: actual sample capture

First matrix completed: audio-only and combined compiled and emitted .3dsx
artifacts, but failed TLS_AUDIO position (0 -> 0); the combined variant still
passed the isolated native tile test. Downloaded audio-only artifact
18343656639, CRC validated, SHA-256 of binary matches cloud:
d4da1cf0f520e9173f7241d7ef6979d79abd38fce60ec323d22f71af3ed75731.

Local execution of this exact .3dsx logged "TLS audio: NDSP init failed".
The pinned libctru NDSP initialization needs a DSP component. Azahar HLE
does not execute the program component, but the service validates DSP1
container structure and segment hashes. We generated a minimal valid custom
container with two zero data bytes solely in a disposable emulated SD.
It contains no Nintendo firmware or executable DSP program. With that fixture
the same cloud-built .3dsx logged TLS_AUDIO PASS 0 -> 1.627891 seconds.
No real console may use the test container.

The local environment initially lacked a usable audio sink. A loopback-only
PulseAudio null sink via TCP and its monitor captured the actual emulator
output while a second run played the generated 440 Hz test tone. Position
advanced 0 -> 1.622993 s. The capture contained 329658 nonzero sample values
(1003587 stereo frames including silence), peak magnitude 5149. Of 41 active
100-ms windows, 16 had dominant energy in the 400-480 Hz expected band, and
21 had strong energy in that band; the best window peaked at 430 Hz (10 Hz
FFT resolution). There were dropouts/low-frequency distortion, so this is
proof of emitted audio, NOT polished playback or hardware certification.

A second cloud run (52997975022, development/atlas-vorbis) is testing the
mixed-map and Vorbis patch without the HLE fixture. The following branch
adds the validated fixture for automated HLE position tests and targets
combined and combined-OGG variants, allowing the previous mixed-map run to
finish. The fixture and private game data are not distributed with artifacts.

### Confirmed isolated combined build

Downloaded first matrix combined artifact 18342712867. ZIP CRC validated and
binary SHA-256 matches cloud: 1c56468af81fab81a35dde6e2922f735b16b837f6c42fcdeb27fda1dec885dcf.
The first local attempt failed because of a stale Xorg display lock; retry on
a fresh display with the HLE DSP fixture passed **both** original capability
gates: TLS_TILE PASS RGB [255,20,20] and TLS_AUDIO PASS 0 -> 1.622993 s.
This validates the isolated simultaneous tile and PCM position tests, not
mixed animated maps, soundtrack playback, or physical hardware.

Latest source on development/hle-validation, commit
1241d935bbf27658fdcc0bce9a1ca97b449c6c08. Cloud run:
https://github.com/snolbub/TLS-New-3DS/actions/runs/52998614532 .
Static validation passed; combined and combined-OGG builds in progress.

## Verified animated mixed-map correction

Second matrix, run 52997975022, atlas job 164096794128 completed successfully.
All nine tileset sheets, overlay, native shadow ([12,107,25]), and the
mixed-map animation stability test passed in headless Azahar. Save roundtrip
also passed. Downloaded artifact 18342554721 and validated ZIP CRC; generated
3DSX checksum matches the cloud report:
da84a9d0224bc313705648815c65f8df72b02fa8a2b370618b813e4f40f76a8f.
Visually inspected its synthetic screenshot: all nine distinct tiles,
overlay and darkened shadow are present; the screenshot shows 100% emulator
speed and 54 app FPS for that small synthetic scene, not a hardware benchmark.

New animation regression on the exact downloaded atlas build, local Azahar:
- Four A1 water phases: red, green, blue, green, all passed.
- Four waterfall phases: yellow, cyan, magenta, yellow, all passed.
- Unanimated A1 in the later atlas page remains brown throughout.
- Above-player tile occludes a z=100 sprite, while the adjacent below-player
  tile is occluded by that sprite; both passed.
- Semi-transparent E overlay over A2 ground blends to expected [120,100,60].
The seven markers passed. Cloud gate has been added for future atlas builds,
but is not in already-running jobs. This is synthetic verification only;
the original missing assets, gameplay, full-map performance, and device
compatibility remain outstanding. Audio-only and combined OGG tasks still
pending at this checkpoint.

## Combined native WAV/Vorbis build: verified milestone

Run https://github.com/snolbub/TLS-New-3DS/actions/runs/52998614532
(source 1241d935bbf27658fdcc0bce9a1ca97b449c6c08) completed successfully:
static, both, and both-ogg. The earlier no-fixture audio and combined
failures reproduced the known NDSP initialization issue; no active jobs
from those runs remain. The HLE-fixture build passed mixed A1–A5/B–E,
overlay, shadow, save roundtrip, WAV position 0 -> 1.627891, OGG BGM
0 -> 1.486122 and OGG BGS position 1.114558. The combined WAV-only
artifact is 18344301157; the more capable combined Vorbis artifact is
18344151588, ZIP 24,455,127 bytes. Downloaded and verified ZIP CRC,
and binary length 10,745,428 bytes, SHA256 (matches the cloud report):
770356d8264417cd3db4403de5b815f415ea74d4535fca8171fa1f4b4b254f94.

On local Azahar 2127.1.1 the exact downloaded Vorbis candidate passed
OGG BGM and BGS position tests using the isolated HLE fixture. A loopback
PulseAudio monitor captured the synthetic tone: 845616 stereo frames
including silence, 490498 nonzero sample values, peak magnitude 4901.
Of 61 active 100ms windows, 21 had dominant spectral energy at 400–480 Hz
and 31 strong energy in the expected band; best window peaked at 440 Hz.
Azahar recorded Cubeb Audio Stream Started. This confirms actual emulator
Vorbis output, but the capture includes timing gaps and is not proof of
clean hardware audio or the original soundtrack. No firmware, user music
or raw capture is committed.

## MP3 decoder iteration

Patch 0005 adds optional native mpg123 streaming through the existing
Source seek/read callbacks, choosing signed 16-bit mono/stereo, scanning
compressed frames for exact lengths and limiting the seek index to 512
entries. No full PCM preload. Full compressed scan at open trades latency
for exact looping; physical SD access still needs profiling. Missing
3ds-mpg123 portlib is reported and must fail the MP3 gate rather than
counting as support.

Host C++14 UBSan test: generated PCM WAV, mono/stereo OGG, CBR mono MP3
and VBR stereo MP3 all passed read/seek/EOF/loop with nonzero samples.
Local scan of 53 supplied MP3s: 53 accepted and 53 read/seek/EOF/loop
verified; 51 showed nonzero sample windows, 2 did not in the sampled
windows (not conclusive that the entire file is silent). Host scan wall
time about 0.196s, NOT a device benchmark. Applied all five patches to
the reconstructed pinned source subset; static shell/Python, v10, native
host atlas geometry and PCM8/PCM16 tests passed. The new targeted both-mp3
cloud build includes original WAV/Vorbis gates, mixed-map/animation,
save roundtrip, and MP3 initial seek/BGM/BGS position tests. Native compiled
MP3 playback is pending. Do not claim CIA or hardware support yet.

## Combined MP3 candidate and input navigation fix

Cloud run https://github.com/snolbub/TLS-New-3DS/actions/runs/53002348554
on commit 4c8c6708bc331f598640cca692cb1fd960064fb8 completed static and
both-mp3 successfully. All prior mixed A1–A5/B–E, shadow, overlay, four
animation phases, priority, alpha, WAV, OGG and synthetic save gates
passed (gates_exit=0). MP3 initial seek and BGM progression
0.5097052154195011 -> 1.7612244897959184; BGS 1.178140589569161.
Artifact 18345652980: ZIP 24,730,434 bytes, CRC valid, ZIP SHA256
31eef829149fff01d83d5caa24d565f98c6b437e1bc5f6f8a5be492b868aa109.
Extracted mkxp-z.3dsx 10,987,028 bytes, SHA256 matches build record:
912e49b9a412d675d96d3918b9706e1caf335ad465eb828e3d475ecf2d58d078.

Local Azahar 2127.1.1 with this exact MP3 binary and isolated synthetic
DSP1 HLE fixture: position 0.5146031746031746 -> 1.7612244897959184,
BGS 1.1732426303854875. Captured synthetic PCM from a loopback audio
monitor: 593949 stereo frames including silence, 337930 nonzero sample
values, peak magnitude 4573. 27 of 42 active 100ms windows had dominant
energy (over 50%) around 400–480 Hz; 35 exceeded 20%, best peaked at
440 Hz. Emulator logged Cubeb Audio Stream Started. This demonstrates
actual MP3 output in Azahar, not smooth device audio or original-game
soundtrack playback. Waveform/capture and fake DSP container not committed.

Input regression on isolated Azahar with no game data: emulated D-pad
and Circle Pad plus confirm/cancel/shoulder, all 12 raw triggers passed,
but irregular raw repeats (18 DOWN events across two short holds on one
run). Unmodified v10 adapter completed with only 9/12 trigger events
(C, B and L missed); one earlier attempt aborted with ENOTSOCK during
repeated file opens in the *test harness*, then an append-only log fixed
that flake. Root cause for native Input.update: the adapter pre-polled
native Input.update and called it again via super, swallowing some
single-frame edges. Fixed by comparing the captured native update method
before installing the adapter; pre-poll remains for separate Win32
compatibility update wrappers. This change is deliberately narrow;
game-specific overrides have not been verified.

Fixed v10 first passed all 12 triggers on the Vorbis build. Repeated
using the exact combined MP3 build with the repository's new
tools/run-input-probe.py and tests/rgss3/input_navigation.rb:
12/12 triggers, all corresponding press/release and dir4 codes correct,
two long DOWN holds each repeated (six DOWN events total), zero
duplicate cursor repeats after a second query in the same frame, 450
frames completed. Host checker, Python compile, shell syntax, v10
installer validation passed. Native Ruby executed the updated source
in Azahar; standalone host Ruby unavailable this turn. Added targeted
both-mp3 CI input gate with Xvfb, pending cloud verification.
Reproduce on a Linux machine with Azahar, Xvfb and libXtst:
```sh
xvfb-run -a bash -c 'python3 tools/run-input-probe.py --azahar /path/to/AppRun --runtime /path/to/mkxp-z.3dsx --out build/input-v10 --display "$DISPLAY" --v10'
```
Do not point this tool at a shared desktop. Next: inspect new input CI,
test audio fades/loop boundaries and underruns, save across restart,
profile mixed maps, and validate real hardware before CIA release.
No game assets or saves included; no hardware FPS or installation claims.

## Audio lifecycle, map transitions and save-restart regression

Tested exact combined MP3 build from run 53002348554 (SHA256
912e49b9a412d675d96d3918b9706e1caf335ad465eb828e3d475ecf2d58d078)
in local Azahar 2127.1.1. The new input CI run 53003946336 static job
passed and runtime was in progress at the start of this session.
No concurrent job was cancelled or duplicated.

New generic probe audio_lifecycle.rb: WAV, OGG and MP3 each looped
from 3.45 s across the 4 s fixture boundary (zero invalid zero-valued
position samples before wrap). All three BGM fades and the BGS fade
ended at a stopped position. Pitch position advance at 50% vs 150%
was 0.6135 s vs 1.8405 s (ratio 3.000). BGM restarted after exercising
ME and nine SE channels followed by stop; individual ME/SE audibility,
musical interruption/resumption and device suspend remain unverified.
Actual synthetic stereo capture: 1,477,683 frames, 1,150,598 nonzero
sample values, peak 4891, 141 active 100ms windows. The new bounded
check-pcm-capture.py measured dominant expected spectral windows:
220 Hz 12, 440 Hz 101, 660 Hz 13, strongest band ratio near 1.0 for
each. Confirms output and pitch, not a dropout-free soundtrack.

New atlas_stress.rb: 24/24 synthetic map allocations, scrolls, color
pixel checks and disposals passed, 1,200 frames. Alternating A2 ground
and B/E overlay colors verified no stale texture across these cycles.
MP3 position active at 24/24 map boundaries, changed at 23/23 intervals.
Guest clock 24.667 seconds, guest-reported 48.65 FPS; Ruby live slots
10177 before, 10316 after GC (not a native-memory-leak measurement).
Host audio monitor captured 2,782,122 frames (63.087 host seconds),
4,068,238 nonzero sample values, peak 4007; all 495 interior 100ms
windows active, 186 dominated by expected 440 Hz, no complete inactive
100ms interior window. This does not exclude shorter gaps or distortion;
no physical-console FPS, latency or stability claim.

Synthetic save roundtrip and second Azahar launch passed; 222 bytes.
Host SHA256 unchanged across restart and read:
d618f4a7f872a2b0780bee516a2457536e93132deb908001163b81fe1ce28118.
Updated local runner removes stale logs and verifies the exact save bytes,
without exposing or preserving the save in artifacts.

Added lifecycle, stress and two-launch save gates for the combined
variant, and bounded synthetic-waveform checker with positive tone and
silence-rejection static controls. Local Python compilation, bash syntax,
installer, waveform controls and all new emulator probes passed. Reviewed
mixed atlas screenshot from successful artifact (all nine colored tiles,
overlay and shadow visible). Only synthetic fixtures and source included.
No new native binary generated by these test-only changes locally.
Next: cloud gate verification, test ME interruption/resume and audio
underruns, profile on physical New 3DS, then review CIA RSF and packaging.

### Input CI failure and offline profile fix

Run https://github.com/snolbub/TLS-New-3DS/actions/runs/53003946336
finished: static success, native compile and all prior graphics/audio/save
gates passed; runtime job failed in the new input harness because pinned
cloud Azahar 2126.2 showed an "Update Available" window. The trace says
"window not found"; no key injection took place, not a runtime input failure.
Artifact 18345864661 downloaded, ZIP CRC valid and SHA256
83d43a099829bfc36763f7d7e4efef6d8cae012fe38fad7e7d48728a01cc8b6e.
Its 10,987,028-byte .3dsx SHA256 is identical to the verified prior build
912e49b9a412d675d96d3918b9706e1caf335ad465eb828e3d475ecf2d58d078.
Confirmed the exact 2126.2 source reads check_for_update_on_start in
Miscellaneous. New shared azahar_test_config.py seeds that option false
(and default=false) on isolated test profiles only, never user settings.
Input harness also recognizes a sole version-title main window and fails
explicitly if an update modal still appears. Local Azahar 2127.1.1 retest
confirmed setting false, all 12 triggers, six DOWN repeat events, zero
cursor duplicate failures, no update-check error. Cloud version retest
pending. Next targeted combined run includes the new lifecycle, transition
and restart gates above. This is a test infrastructure fix, not a new
native binary.

## Musical-effect interruption repro and candidate

The verified combined artifact 18345652980 (.3dsx SHA256
912e49b9a412d675d96d3918b9706e1caf335ad465eb828e3d475ecf2d58d078)
was tested with new synthetic BGM 440 Hz, ambient 330 Hz and short ME 880 Hz.
The old implementation failed four of six new gates: BGM advanced
1.0648 -> 1.4804 during ME instead of holding, natural resume gate
(required prior pause) failed, explicit stop/resume failed, replacement
BGM drifted from 1.2195 to 1.3955 during ME. Ambient advancement and
no-resurrection-after-stop passed. Signal capture: 890339 stereo frames;
86 active 100ms windows, 14 windows with ME over 10% band energy,
12 of those also contained BGM over 10%, 12 ambient over 5%.
This demonstrates real overlapping output on the old build; not a claim
about game audio or hardware. No raw capture is committed.

Reviewed upstream pinned src/audio/audio.cpp (ME watcher pauses BGM and
resumes after ME) and libctru ndspChnSetPaused interface. New patch 0006
adds immediate channel pause/resume with a last measured position cache;
successful replacements pause, failed opens leave old state alone, ME
natural end/stop/fade resumes, explicit BGM stop/fade cannot resurrect
it. Immediate pause rather than desktop fade is a deliberate first step.
C++14/UBSan deterministic mock-NDSP test compiles actual candidate using
PCM fixtures and verifies pause/resume, queue position, ambient progress,
replacement/failed ME, replacement BGM, fade, natural end and stop.
Passed; mock does not execute DSP or demonstrate audible output.
Patch applies cleanly to reconstructed exact 0005 combined source.
Python compilation, shell syntax and v10/waveform static checks passed.
Added the new six-gate actual Azahar probe to the targeted combined
variant. No native compiler available in this local environment, so
real cross-compile, HLE and device validation are pending the new run.
Additional host checks: ASan/UBSan mock passed with leak detection disabled
because LeakSanitizer cannot run under the executor's tracing restriction.
Malformed tiny RIFF rejection also passed without disturbing active or paused
BGM. The final ME probe checks that resumption advances within 0.25 s of
the held source position, with no rewind (apart from non-playing zero
position), not merely eventual progress.

### Expanded cloud gates: green

Run https://github.com/snolbub/TLS-New-3DS/actions/runs/53005771064
commit bb2df1b5f87214fa21757f2adc49b70b300645a8: static and complete
both-mp3 jobs succeeded (gates_exit=0). Cloud Azahar 2126.2 passed
12/12 input triggers, six DOWN repeat events, no duplicate cursor events;
the disposable profile fix resolved the earlier "Update Available" blocker.
All prior graphics/audio gates plus every lifecycle test, 24/24 map
cycles, 1200 frames, 24/24 active MP3 positions, save restart and unchanged
222-byte SHA256 passed. Cloud guest clock 24.597 s, 48.79 guest FPS;
hardware FPS unverified. Artifact 18347616796 ZIP 24,876,719 bytes,
CRC valid, ZIP SHA256 02d77ecbaabd1baaa8e98a9d0e0961d89b9dd8abbde865bd8dee59cfb1fb42a3,
same verified 10,987,028-byte .3dsx SHA256
912e49b9a412d675d96d3918b9706e1caf335ad465eb828e3d475ecf2d58d078.
This is the known-green runtime to preserve before attempting patch 0006.

Reviewed stress screenshot: the upstream smoke runner still showed its
update modal, despite accurate in-game pixel comparisons and successful
direct input/save runners. Added create-only temporary seed for the
upstream smoke harness's documented config path, removed on exit and
never overwrites existing local configuration. This protects screenshot
visibility; direct runner profiles were already fixed. Stress probe retains
the actual last framebuffer for the screenshot after map disposal.
Local replay with the screenshot-retention change passed all 24 maps and
24 audio positions again (1200 frames, 24.654 guest seconds, 48.67
guest FPS). Standalone screenshot grab could not access the local virtual
display; actual new cloud screenshot quality remains pending. Static
config positive and overwrite-rejection checks passed. No real console
or CIA installation claimed.

## ME patch: compiled, emulator-tested and independently captured

Cloud run https://github.com/snolbub/TLS-New-3DS/actions/runs/53007866575
commit c877b78fd9c6fc5ae9147eff39b719185fb7ba87 completed static and
combined native runtime jobs successfully, with gates_exit=0. All six
actual ME gates passed: BGM 1.0453 -> 1.1235 s during interruption,
BGS 0.567 -> 0.9777 s, natural resumption 2.1208 s, explicit stop
resumption 1.739 s, replacement held at 1.2 s, no stopped BGM resurrection.
Stress screenshot unobstructed, with visible blue ground and magenta/yellow
overlays; 24 map cycles at 48.79 guest FPS, save restart/hash and 12/12
input triggers passed. Not a real console measurement.

Artifact 18348126784, downloaded and CRC checked: ZIP 24,793,949 bytes,
SHA256 8d4cceee917de7418882339c68da5c4f6f5f165ba599a929d2bd4446fff09fa7.
Native 3dsx 10,986,888 bytes,
SHA256 96c6e2a43fb31f4677dd292788a549f9bab6d88270516253d37f88ac2f06247a.
Preserve this verified development binary.

Independent local Azahar replay of exactly this artifact with real
emulated audio output captured through PulseAudio: all six interruption
gates passed. BGM held 1.0648 -> 1.1528 s while BGS advanced
0.567 -> 0.9875 s. Natural resume 2.155 s, stop resume 1.7244 s,
replacement held 1.2 s, later advanced 1.8844 s. 992105 captured stereo
frames, 77 active 100ms windows; 22 windows contained significant 880 Hz
ME (over 10% band energy). ZERO of those contained significant 440 Hz BGM
(over 10%); 19 contained 330 Hz ambient (over 5%). Prior build had BGM
overlap in 12 of 14 ME windows. This demonstrates real emulator signal
separation for synthetic samples, not physical hardware or original music.

## Added isolated CIA packaging smoke gate

New CI step after existing runtime gates creates original geometric icon
and banner, silent WAV, and a disposable test-homebrew RSF. makerom's
generic app descriptor is deliberately not a reviewed New 3DS release
access profile. CI checks CIA section boundaries, single unencrypted
NCCH program ID, then attempts a fresh-profile Azahar install and runs
the existing diagnostic script directly from the installed content.
The archive itself is NOT uploaded; only the build/install/probe logs
are retained. Neither the test ID nor profile is intended for real
hardware or public distribution. No game data, saves or keys are included.
Host source, metadata generation, three malformed structural negative
controls, shell syntax, and Python compile checks passed. Actual
makerom, Azahar install and diagnostic launch remain pending cloud run.
Next: inspect the package step's logs, fix any generation/installation
blockers, then review the actual New 3DS access profile and runtime SD
mount assumptions before considering a device-test CIA.

## First CIA installation and launch verified in Azahar

Run https://github.com/snolbub/TLS-New-3DS/actions/runs/53011016484,
commit 0a2d639ff297a6896628e3fbff68870473d8932b: static and combined runtime
jobs succeeded, including the disposable CIA step. Full baseline gates
passed (gates_exit=0, 24 mixed-map cycles, 48.74 guest FPS, 24/24 MP3
positions active, all six ME interruption gates, save restart/hash and
input). Inspected actual unobstructed map-stress screenshot, showing
blue terrain and overlays.

makerom generated a 7,061,440-byte test CIA, content 7,031,808 bytes,
title 000400000ff2a100, SHA256 reported by CI
eed784a3d4bdb6fe5951c1fa75a9d27b0e665883d38443e625037980c33b80dd.
CIA_STRUCTURE PASS, Azahar "Installed CIA successfully.", CIA_INSTALL PASS.
Installed content's emulator log confirms Program ID 000400000FF2A100.
Actual installed-title diagnostic: bitmap, sprite, B, D and A5 tiles PASS,
TLS_DIAGNOSTIC COMPLETE. Package bytes were intentionally not uploaded
so package SHA was not independently recalculated; this is emulator-only
verification, not a reviewed hardware install. The emulator explicitly
reports ConfigureNew3DSCPU as unimplemented, so no CPU clock or real
console memory-profile claim is justified.

Downloaded artifact 18350195230 (24,791,578 bytes), CRC verified,
ZIP SHA256 96b9485cc6f0380e15371ebd747f1339da79d233f6af9a0e4d6a15a0c18828ba.
The recompiled .3dsx SHA256 is identical to the previous verified binary:
96c6e2a43fb31f4677dd292788a549f9bab6d88270516253d37f88ac2f06247a.

Next step expands the installed-title regression across one isolated
emulator profile and one CIA installation: diagnostics, mixed A1–E,
overlay/shadow/animation, save write and real process restart/hash,
WAV/OGG/MP3 loop/fade/pitch/BGS/one-shot recovery, ME pause/resume and
replacement. The test DSP fixture exists only in the emulator's temporary
SD card, not the CIA or output artifacts. Multi-probe runner rejects
unspecified CIA selections before creating any output; it fails if any
selected script was not executed. The same suite order is used for native
3dsx controls. Real hardware audio/APT suspend/resume and New 3DS
memory/access profile still require validation.

Local control of the expanded runner with the exact downloaded .3dsx
exited 0. All six selected/paired scripts completed: five basic
diagnostic gates, all 12 mixed-tile markers, three save operation gates
plus the unchanged 222-byte SHA256
d618f4a7f872a2b0780bee516a2457536e93132deb908001163b81fe1ce28118,
nine audio lifecycle gates (pitch ratio 3.0), six ME gates (BGM held
1.0746 -> 1.1479 s, BGS progressed 0.567 -> 0.9728 s, natural resume
2.1403 s, explicit stop resume 1.7537 s, replacement held 1.2 s,
no resurrection). Static validation, Python compilation, diff checks
and CLI negative control also passed. The expanded installed CIA suite
is not yet verified; next cloud build runs it against the installed NCCH.

## Expanded installed CIA suite: green

Run https://github.com/snolbub/TLS-New-3DS/actions/runs/53014122038,
commit b1ebf68fb6cc7492a330322a7c85334251648046: static and full
runtime jobs succeeded; baseline gates_exit=0, 24 map cycles, 48.77
guest FPS, not hardware FPS. CIA test package 7,061,440 bytes,
content 7,031,808 bytes, test title 000400000ff2a100, reported CIA hash
0fdc2fdc24f73d89f16cfa31f41c6500ada8378aefe9075218bd8b15f99e81a3.
CIA_STRUCTURE PASS, CIA_INSTALL PASS, CIA_PROBES PASS on the six
selected scripts. Downloaded artifact 18351555030 (24,812,577 bytes),
CRC verified, ZIP SHA256
94aef3c33c9b71c6555c6b8e7febb7ba165c89cc9fa93047687a31e23f3db89a.
3dsx SHA256 independently matched prior green binary
96c6e2a43fb31f4677dd292788a549f9bab6d88270516253d37f88ac2f06247a.
CIA not distributed; its package hash is reported by CI, not independently
downloaded.

Installed-title five diagnostic markers and all 12 mixed-map markers
passed. Save table, 222-byte Marshal data, restart and host hash passed
(d618f4a7f872a2b0780bee516a2457536e93132deb908001163b81fe1ce28118).
All nine audio lifecycle gates passed, pitch ratio 2.988. All six ME
tests passed: BGM held 1.0599 -> 1.1479 s, BGS advanced
0.567 -> 0.9875 s, natural resume 2.1452 s, explicit stop resume
1.7537 s, replacement held 1.2 s, no resurrection. These are synthetic
Azahar HLE API/position tests, not a physical DSP or game audio test.

### Follow-up: verify content integrity and installed input

Added a shared install helper and strict single-content test CIA
integrity checks, based on pinned makerom-v0.19.0 tmd.h and tmd.c:
RSA2048-SHA256 test TMD layout, title ID, content count/index/size,
unencrypted flag, info record hash, chunk hash, and actual payload
digest. After installation require the emulator's installed APP bytes
and size to equal that verified NCCH. This checks integrity, NOT
authenticity/signature trust or console compatibility. Added synthetic
negative controls for truncated data, invalid content index/NCCH,
corrupt payload, info record and chunk table; mocked install success
with mutated output is rejected. All static tests, syntax checks and
Python compilation passed. Actual makerom archive and installed
payload matching still need the new cloud gate.

New separate installed-CIA v10 navigation test uses its own fresh
profile, validates the package before install, and performs real X11
D-pad, Circle Pad, face-button and shoulder injections. Local 3dsx
control with updated runner and verified binary passed 12/12 triggers,
seven DOWN repeat events, all releases and direction checks. Installed
CIA input/focus, integrity check and full suite remain pending the next
cloud run. Physical New 3DS profile, APT suspend/resume, actual hardware
DSP and performance remain unverified. No proprietary materials included.

## CIA content integrity and installed controls: green

Run https://github.com/snolbub/TLS-New-3DS/actions/runs/53016398154,
commit 27d8ea3c4743a9d1a28c132cc42af9276fc5c507: static and complete
native runtime jobs succeeded, gates_exit=0, map-stress 48.74 guest FPS.
CIA structure including TMD info/chunk/content digests passed. Package
7,061,440 bytes, NCCH 7,031,808 bytes, title 000400000ff2a100,
content ID 34eaaffa. Reported CIA SHA256
7ca3a89ed3fb68b44943c187ba2dc18b10656fe2354976b938db9f9329d43c64;
NCCH SHA256 f485ff438c6987b4f763bc983a8cb90442d0f9f54ffd085c5018ab009d63f494.
Two independent disposable installs matched the exact NCCH digest.
CIA_PROBES PASS all six map/save/audio scripts; installed CIA input
12/12 triggers, six DOWN repeats, correct direction and releases.
No hardware install or trust/signature verification claimed.

## Audio continuity regression: API passes but captured signal does not

New synthetic audio_continuity.rb plays each format for 300 frames,
starts near the loop boundary, distinguishes WAV 440 Hz, OGG 660 Hz
(150% pitch), MP3 220 Hz (50% pitch). Two local Azahar 2127.1.1 tests on
the previously verified 3dsx SHA256
96c6e2a43fb31f4677dd292788a549f9bab6d88270516253d37f88ac2f06247a
passed each guest loop/position gate: 297/297/298 advances, zero zero
positions, wraps all true. But separate PulseAudio PCM signal checks
failed. First capture 1,505,730 stereo frames:
WAV 54 dominant 100ms windows, longest missing-band 200ms / low-power
50ms; OGG 49, 300ms / 100ms; MP3 51, 200ms / 30ms.
Retry with PULSE_LATENCY_MSEC=150: 1,568,697 frames; WAV 60, 300ms /
0ms; OGG 56, 200ms / 0ms; MP3 55, 200ms / 50ms. Missing band is not
necessarily silence; FFT inspection of some missing windows shows
strong energy near DC/10–30 Hz rather than the expected tone. Host
emulator stderr reports pipe creation failure for timer ("scheduling
broken") and PulseAudio has restricted system bus access. These
observations demonstrate a reproducible local audible-output fidelity
gap; they do not isolate runtime vs HLE DSP vs host audio scheduling.
Do not certify smooth audio.

The continuity checker tests sustained tone dominance and 10ms
low-power gaps, with explicit ordered codec phases and positive,
intentional-gap, and silence controls. Source/static validation,
Python compile and shell syntax passed. CI now runs the test with a
separate PulseAudio null sink, private UNIX socket and pinned Azahar
2126.2 to compare against the local environment. Guest loop checks
remain hard gates. Actual signal checks are explicitly diagnostic
(nonblocking with warning on failure), pending isolation of the root
cause and calibration. Raw synthetic PCM is never uploaded, and no
game audio is used. Next inspect cloud signal metrics and compare
independent capture environments; if both show corruption, investigate
runtime NDSP queue/decoder scheduling and HLE resampling rather than
guessing a hardware fix. Real New 3DS audio still unverified.

Preserved latest green artifact 18352060810, 24,816,922-byte ZIP,
CRC verified and SHA256 independently checked:
04fe61b98511fd0547943950a7f9c8b764eea6b4f1f670bde21319a551db5875.
3dsx SHA256 matched previous green runtime
96c6e2a43fb31f4677dd292788a549f9bab6d88270516253d37f88ac2f06247a.

## Explicit New 3DS candidate profile (separate targeted branch)

The prior run 53018399447 is still active at the PCM continuity diagnostic.
Static checks, native runtime build/regression and disposable CIA tests had
completed successfully; the audio step has not finished, so no result
claimed. Do not cancel/duplicate it. A separate development branch
development/new3ds-device-test is prepared for the packaging-only test:
download verified artifact 18352060810 from completed run 53016398154
using the pinned official artifact download action, verify ELF SHA256
82cfa9e5b8f3d6da05c1806d7b33a79bc52349793b310cf129584075e75d4f72
and 3dsx SHA256
96c6e2a43fb31f4677dd292788a549f9bab6d88270516253d37f88ac2f06247a.
Only bootstrap the pinned makerom/Azahar tools; no duplicate cross-build.

Reviewed pinned makerom-v0.19.0 exheader.c/h: the generic -desc app:4
preset bypasses most RSF process settings, so the candidate uses an
explicit RSF without -desc, with 124MB New 3DS memory setting, 804MHz
and L2 requested, normal application memory type, dedicated provisional
homebrew title ID 000400000FF2A200 (collision check before installation),
direct SD access only, no NAND or system-save permissions, no privileged
debug/kernel backdoor calls. ELF strings and symbols independently
reviewed for APT, cfg, DSP, FS, GPU, HID, IR, MCU, PTM and socket support.
Profile fields follow the makerom implementation and public homebrew
interpreter examples, not a copied retail game. Runtime's own
osSetSpeedupEnable is also present; physical clock support not verified.

The inspector checks actual NCCH extended header flags for 804MHz/L2/
124MB, service list equality, SD-only filesystem and exact ARM9
permissions alongside prior TMD/content integrity. Synthetic fixtures
verified valid profile and rejection of rehashed malformed access or
memory flag changes. Source/fixture tests, Python compile, shell and YAML
syntax passed. This does not prove real makerom output until the cloud
candidate is built/tested. No physical install or polished game claim.

The new installed-title regression uses a single synthetic named game
directory under /rmxp3ds/games/Synthetic to exercise actual SD discovery,
rather than only the original /rmxp3ds/game harness. Upstream pinned
gamepicker.cpp confirms both layouts; automatically selects a single game.
Local 3dsx named-folder control exited 0: all five basic graphics markers,
save table/data, restart and unchanged 222-byte SHA256
d618f4a7f872a2b0780bee516a2457536e93132deb908001163b81fe1ce28118.
New targeted cloud test requires exact device CIA validation, install,
mixed-map, save restart/hash, WAV/OGG/MP3 lifecycle, ME interruption and
input tests before uploading a **device-test-only** candidate with
checksums, source refs, and documentation. No game content or synthetic
DSP firmware is packaged. Download remains conditional on that run.
Human physical validation is still necessary; actual audio fidelity is
an open issue. Next inspect makerom, device exheader and installed probe
logs; repair genuine failures, then consider limited device testing.

## Device-test CIA artifact: green and independently verified

Targeted run https://github.com/snolbub/TLS-New-3DS/actions/runs/53021929233,
packaging commit 32b518a2786eaa19463ce5f198c18ec5bf45f9e7, completed all
steps successfully. Exact verified prior ELF and 3dsx SHA checks passed.
The explicit profile generated a 7,061,440-byte CIA, title
000400000ff2a200, content ID b0ab18c6, NCCH SHA256
695da9a4a1dd5163bf0f010e5a293eed7c03baa06c58134658b51c52f6ad525a;
CIA SHA256 5ab86fc9df4af50b1555a6defada74936496cce213fb627d02553bdd36d37b4c.
Both CIA installs matched content hash, actual New3DS profile header
checks (124MB, 804MHz/L2 requested, exact SD-only/ARM9 and service flags)
passed; all six device probes in named test game folder passed, save
hash stable, installed-input 12/12 and six DOWN repeat events passed.
Artifact 18352683685 (5,602,463-byte archive) is a device-test-only
generic runtime, not a game or release; evidence artifact 18353208869.
Downloaded archive independently, ZIP CRC verified and ZIP SHA256
e19755ac9ff8399da981a00ad5aa4231a885d76f627b68a84cc08d97bcf674f6.
Actual CIA SHA256SUMS.txt and full structural/profile/TMD checks passed
locally. No physical hardware verification; optional download is
https://github.com/snolbub/TLS-New-3DS/actions/runs/53021929233/artifacts/18352683685.

## Exact CIA audio capture and direct host control

Local Azahar 2127.1.1 installed the exact above CIA, checked installed
NCCH digest, and executed continuity script via named game folder.
Guest WAV/OGG/MP3 loop/position tests all passed: advances 297/297/298,
zero zero positions. Paired control recorded direct synthetic host PCM
through the same PulseAudio null sink and capture method (150ms latency):
775549 frames; 50/51/51 dominant windows, ZERO missing-band and
low-power gaps in every phase. Actual installed CIA capture 1,591,941
frames: WAV 51 dominant windows, 100ms missing-band/0ms low-power (pass
diagnostic threshold); OGG 51, 200ms/0ms; MP3 60, 800ms/50ms (both fail).
Host control strongly suggests the defect is not the basic capture
pipeline, but cannot distinguish Azahar audio scheduling/HLE or actual
native runtime. No smooth audio certification. Earlier cloud run
53018399447 still active at its dedicated capture step; not cancelled or
duplicated, no final signal result yet.

## Text readability and optional larger font profile

New synthetic text test supplies a local freely licensed DejaVu Sans TTF
(no game font), draws 24/22/18-point ordinary text at 544x416, original
v10 0.577 framebuffer scale, tests font discovery and actual light glyph
pixels from snapshot. Both local installs of exact candidate succeeded.
v10 1.08 scale: title 1255 bright pixels (223x23 logical bounds), prompt
774 (176x19), menu 944 (213x16), small 573 (175x12). At 1.22 scale:
title 1392 (254x24), prompt 966 (204x23), menu 896 (244x17),
small 900 (194x14). All 10 font/text gates across both runs passed.
Inspected actual 314x240 displayed area screenshots: larger profile
makes synthetic menu and small text easier to read. Capture during slow
snapshot scan is not a frame-rate benchmark. No actual game dialogue or
font tested; longer real text may clip/reflow. Preserve the default and
offer only optional source config 3ds_large_text_settings.json, changing
fontScale alone. Added screenshot/scale options to local harness and
dedicated text-only CI workflow with exact same CIA artifact. It does
not duplicate the running full/audio workflow or repackage the verified
candidate. Static tests, Python compilation and YAML parsing passed.
Next inspect cloud screenshots, compare near-capacity text and actual
hardware rendering when available, and investigate the outstanding
audio distortion.

## Private installation regression and asset diagnostic (follow-up)

Cloud readability run 53032544767 completed successfully. Full runtime
run 53018399447: static checks, native build and installed-title probes
passed; PCM continuity diagnostic was cancelled by the runner, so no
new smooth audio result. Do not interpret cancellation as audio success.

Installed exact already-built device-test CIA locally in Azahar 2127.1.1
and checked installed NCCH SHA256 against the packaged content. Used a
fresh emulator profile, supplied local data/graphics/audio/fonts/system,
v10 compatibility code, no saves or generated substitute art. Original
script data hash matched the provided archive. Runtime initialized RGSS3,
loaded 1,108 asset inventory filenames, completed the five direction
timing self-checks and reached title-scene background loading. Actual
game launch failed before the title menu: missing original title graphic
(ENOENT, confirmed absent from both provided graphics archives). Captured
private emulator screenshots and logs; not published. No gameplay,
original soundtrack, actual directional navigation or in-game FPS verified.

A local read-only data audit parsed all 977 map records, referencing 157
tileset definitions. Of 1,338 nonempty tileset references, 885 referenced
missing loose files (252 distinct names); 31 distinct parallax references
also absent. These are counts of missing references, not rendering
failures; no inference that every map would actually use all its sheets.
A larger user-supplied archive is available by metadata but exceeds the
connected transfer limit. Need a complete authorized game installation
in accessible chunks, especially the custom graphics directory. No game
files or names from the audit are included in this commit.

Generic improvement: retain Errno::ENOENT and original backtrace while
identifying the logical asset path and attempted candidate count in the
fatal diagnostic. Added asset_resolution.rb synthetic probe to named
game-folder harness and targeted exact-CIA regression: case-insensitive
extensionless lookup, real native Bitmap missing-path error class and
message, cached lookup after failure. All three gates passed on local
Azahar with the exact verified CIA; source-only validation and Python
compilation passed. This changes compatibility scripts, not the CIA
binary; no new native build or physical installation claimed. Next run
the targeted workflow, re-test a complete private installation and
resume audio continuity investigation.

## NDSP queue headroom iteration

The follow-up asset and text workflow 53044570838 succeeded: exact
installed NCCH verified for all three launches, 3/3 synthetic resolver
gates and both 5/5 text profiles passed. No original art was used in CI.

Rechecked earlier private SD package: no additional original game archive
or missing title image. No asset bytes were fetched from the web. Local
ffprobe inspected all 701 supplied audio files successfully: 491 Vorbis
OGG, 1 Vorbis OGA, 53 MP3 and 156 PCM WAV, sample rates 6–48kHz, mono and
stereo. This is format identification, not proof of native playback.
The private file names, content and decoded audio are not published.

The current queue has three 2048-frame buffers. At the actual inventory's
maximum rate, 48kHz, and supported 150% speed, that covers 85.3ms. A
controlled host mock using a generated 48kHz stereo WAV failed the
new >7200 source-frame (100ms interruption) headroom assertion before
patch 0007. With 4096-frame buffers the queue covers 170.7ms, costing
288KiB additional linear RAM (total PCM buffers 576KiB). Preserves
last confirmed/requested source position when an active queue is
temporarily empty, never fabricates advancement, and still returns zero
after explicit stop. Logs rare empty loop queue observations (not proof
of audible underruns), avoiding log flooding. Host C++14 UBSan mock
passed existing ME behavior, 100ms simulated worker delay, forced
queue drain/refill, position retention, and reset. Patch dry-run and
static checks passed. No new native binary or PCM signal yet verified.

Previous full run 53018399447 logs showed the PCM step hung until job
timeout (about 107 minutes) with no emulator output. Bound the Docker
PCM capture to 240 seconds, PulseAudio connection checks and cleanup
to finite waits, and print the start marker. A timeout remains a failed
diagnostic; it must not take the entire job's remaining time. Local
shell syntax passed; Docker unavailable in this executor, so CI will
exercise actual capture. Next compare PCM continuity and empty-queue
counts on new binary against exact older CIA. Hardware needed to
distinguish actual native timing from emulator HLE scheduling.

## Native queue build and local signal verification

Run 53045284593 (runtime cf734c41103b9fb4baa5cb7b12991d6a3be42ca6):
static, host mock, devkitARM compilation, RGSS3 rendering, 24 map
cycles, WAV/OGG/MP3 loop/fade/position, ME, save restart/hash, installed
disposable CIA and 12/12 injected input triggers all passed. The separate
PCM capture Docker invocation timed out after 240s + 15s kill grace (137);
no signal was measured in that job. Downloaded its preserved artifact
18363079833 and verified ZIP SHA256
c431d3c243e35b286d10fd6554d409d23a6b88f061a617258896f5357d5fb049.
ELF SHA256 34ae8ba35cbc1b46daee87f5f47501f1b8a16b4268bed5837572b48b68bd30bb;
3DSX SHA256 65bd535f8ebd4c84593a54b7a56f57bc20b4abd89a19ef63de83d2435d286e57.

Re-ran exact 3DSX on local Azahar 2127.1.1 with a private PulseAudio
null sink (150ms requested host latency) and generated synthetic tones.
Guest positions advanced 297/297/298 times with zero zero positions.
Captured 1,190,827 stereo PCM frames; WAV/OGG/MP3 had 50/50/51 dominant
100ms windows, all three 0ms maximum missing-band and 0ms maximum
low-power gaps. All three PCM diagnostic thresholds passed; no empty
loop queue log observed. This is a single local 3DSX signal test, not
an exact CIA comparison or proof of hardware fidelity. Prior device
CIA had OGG/MP3 gaps; configuration/runtime differences prevent
attributing improvement solely to buffering.

Updated targeted device packaging workflow to download the verified
new runtime artifact and pin both binary hashes. Added exact installed
CIA resolver and audio-continuity API probes to the existing device
suite. No new CIA binary yet; preserve prior candidate. Next verify
new CIA install and actual output locally, repeat signal test, and
resume full-game testing with complete private graphics data.

Private real-asset audio probe on the exact new locally downloaded
3DSX, named installation, no original game scripts or assets in public
CI: one supplied PCM WAV (22.05kHz mono), one Vorbis OGG (48kHz stereo)
and one MP3 (48kHz mono). Each guest position advanced 2.977 seconds
with zero zero positions. A private PulseAudio sink was read in memory
and only per-phase aggregate RMS retained, no original audio recording
saved or published. After trimming startup and tail windows, WAV 23/23,
OGG 22/22 and MP3 14/21 100ms windows had RMS >=30; all three had
nonzero output. This verifies short real-asset decoder/output smoke
tests, not waveform fidelity, uninterrupted music, entire game
soundtrack, or playback on physical hardware. Natural source dynamics
and emulator/capture timing can affect energy counts. Game launch still
blocked by missing original artwork.

Device packaging commit 02e3ccfd68a747f90e4b7a2ccfeb9e1ee755fda2
triggered dedicated workflow 53047611546. The prior ELF/3DSX artifact
download succeeded and packaging is still running as of this log.
Do not cancel or duplicate it; next inspect its result and compare
actual installed CIA PCM versus the old CIA in a fresh local profile.


## Private complete archive recovery and installed CIA game test

Device workflow 53047611546 completed successfully; downloadable
artifact 18364875087 ZIP SHA256
8837f6ba10b39a1e2b783e915455ee64afebd5c7d06eeba6827fa76e8bb9b492.
Exact CIA SHA256 afc4bdbf075d0287e129dfd8b78382d2dd3c9b34ad4188b686a97febfc0ceaf6;
installed NCCH SHA256 bd124fcc6f58c44daf498537748462e579c245a202e446241841592bb431a408.
The original previously supplied archive was recovered privately and its
ZIP CRC checked. Read-only RGSS3 index audit found 5512 entries
(4520 graphics, 992 data). Across 977 map records and 157 used tilesets,
all 1338 nonempty tile references and all parallax references now resolve
against the combined supplied asset inventory. This supersedes the
previous missing-tileset/parallax blocker, not an exhaustive asset audit.

Fresh local Azahar 2127.1.1 installed exact CIA; original title and menu
visible by approximately 70 seconds. Injected Down, Up, confirm and
additional confirm presses. New Game entered Scene_Map and reported a
17x13 map with five populated tileset slots, including two loaded from
the archive rather than loose files. Screenshot at 100 and 150 seconds
showed black gameplay surface despite continuing map updates; FAIL
visual game regression. All five slot bitmaps reported allocated expected
dimensions; that is not proof of correct drawing. Several overlay lookups
unresolved; distinguish optional overlays from required resources.
Observed internal scene update rate approximately 43.7–50/s after
startup on emulator, Graphics.update average 2.0–2.5 ms; not physical
hardware FPS. Emulator host audio sink unavailable for this game run;
title and map BGM requests logged but no signal measured. No real-game
save/load or full playthrough verified. No original files, saves, game
screenshots, or source music added to repository.

Private full package assembled and CRC checked; 1340929764 bytes,
exceeds file delivery limit. Separate 477165052-byte SD/CIA package
excludes large intact archive, which the user can add from their own
previously supplied copy. No existing saves or synthetic DSP fixture
included. Next investigate black gameplay surface: compare scene
brightness/transition state, viewport compositing and native display
present path on exact installed CIA with generic synthetic map
reproduction; distinguish zero frame presentation from missing tiles.
Repeat with audio sink, then test gameplay save restart and physical
hardware. Not release-ready.


## Opening dialogue blackout: render-target allocation failure

Exact installed CIA from run 53047611546 (same NCCH hash as above).
Fresh synthetic map-transition probe 7/7 passed on both standard and
scaled v10 profiles, including title, freeze/transition, fade,
viewport tint, opaque dark world with independent sprite UI and
Window contents, and restoration. Source validation passed.
Local commit b6a28d2; remote transition probe/runner/workflow commits
c479763f22a7bb20f9d201d8e65270011cfc9df0,
219161a8d4aa0e26470cc3d008bbe3977e4b29e9,
ae82d24c254d59b991d11f62e2f670d72b358d2c.
Automated installed-CIA quality workflow 53054134745 and native
matrix 53054113330 were running; do not cancel.

Private actual-game safe graphics profile (no hires, no frame skip)
entered the opening map but remained black. Read-only diagnostics
established intentional world fade (viewport z=100, alpha=255);
the independent message window was visible, open=255, z=200,
contents=520x96, with pending messages. Confirm presses changed the
pending count. Game brightness=255. Logs explicitly reported
out of VRAM for render targets at 1024x512, 1024x128, 1024x256,
512x256. This establishes render-target memory exhaustion concurrent
with the black scene, not proof it is the only defect. Safe-profile
scene updates approximately 25/s, Graphics.update 20–21ms, input
8.6–8.7ms in Azahar, not physical hardware metrics. Other scaled
diagnostic attempt returned to emulator title list after New Game;
cause unverified. Previous scaled run completed map updates.
Actual title Down and Up screenshots changed cursor region and restored
it to the original pixels. No actual game audio signal or save/load
result in this session. No private game data, saves, or screenshots
committed.

New source patch 0008 budgets actual padded RGBA8 texture sizes
instead of nominal dimensions, caps default disposed-bitmap cache
on 3DS at 1 MiB rather than 4 MB, bypasses caching any object larger
than budget even when the cache is empty, and allows LRU VRAM
eviction to try alternative candidates if one cannot move to a
fragmented linear heap. This is a candidate remedy, not confirmed
fix. Local commits 1f6af40 and d8bdd4a; remote patch
a9d206c6a4b1cb09dd864ebc9639ceb9c6ac3500, host test
f62e0da2dd2192a7919783cb635f77d9748df235, patch wiring
cee4cd92716675ebed9e2db11ee1bc5f8ff49895, native test wiring
595a2ec6ebb64ab2ae8e1aa61c1e5d7c4e7abcf8.
Host C++14 UBSan padded size arithmetic passed six boundary cases,
patch reverse dry-run and shell syntax checks passed. No local
devkitARM, so no newly compiled CIA in this session. Trigger native
matrix on development/vram-budget. Next download verified 3DSX,
package new CIA after native tests, rerun actual private game at
both render profiles and check VRAM failures and visible opening
dialogue, then progression, audio and save/restart. Smaller cache
may increase allocations; benchmark after fix. Original assets
and save files unchanged. Current CIA is not release-ready.


## Distinguish authored darkness from render failures; baseline reproduction

Read-only private audit of all 977 supplied map records: 53 entirely
empty tile grids, 924 nonempty grids, 317942 of 917741 cells have
no tile in layers 0–2, zero parse failures. The actual opening map
is 17x13 with all 221 cells empty across all four table layers.
Consequently an empty/black world there is intentional; invisible
dialogue, not missing opening tiles, is the blocker. Do not replace
empty tiles, skip the original fade, or alter game events to hide it.
No game data, scripts, screenshots or saves committed.

Created generated-only vram_pressure.rb; local commit 00ddd43.
Exact prior installed CIA NCCH hash
bd124fcc6f58c44daf498537748462e579c245a202e446241841592bb431a408.
Light workload: six live scene-sized render targets, 12 cycles of
disposed temporary targets, independent window over dark world:
8/8 checks passed. Added 24 generated 512x512 RGBA8 live textures
(24 MiB), no audio assets or game data. Heavy workload: asset sample
and intended dark world passed, all six live render target samples
and dialogue sample failed (black; 2/9 passed). Native log reported
out of VRAM for render targets at 1024x512, 1024x128, 512x256,
out of linear memory for textures and VRAM readback. This reproduces
the actual missing-dialogue failure under bounded synthetic pressure.
The window background being black is not itself a failure criterion.
Baseline did not pass; do not report the new test as green.
Smoke test ran with no audio/DSP fixture; no audio result claimed.

New test/runner commits 1d5e56b2dad1542ecefa0e71552534bf01b2729a
and ceb8d2a0f6df56b533958087fbd6025732b0ee5d on
development/vram-pressure-regression. Kept separate from running
memory patch workflow 53054888215, which passed static checks but
native build still in progress; no restart or duplicate requested.
Run this exact probe against resulting native CIA, compare all
samples and allocation logs. If cached target repair is insufficient,
investigate linear heap budget: prior ELF shows weak
__ctru_linear_heap_size and __system_allocateHeaps symbols; upstream
libctru default allocator caps automatic linear heap at 32 MiB
when memory is otherwise abundant (verify actual linked version and
available application commit before changing). Consider an adaptive
New 3DS heap allocation policy that preserves normal Ruby heap
headroom and falls back on lower-memory launches. Original PC
comparison cannot run here because Wine/native Windows RGSS runtime
execution is unavailable; source grid audit is direct evidence of
intentional blank areas.


## Linear heap isolation experiment (not release artifacts)

The existing verified ELF's weak __system_allocateHeaps implementation
has ARM immediate compare/move instructions for 32 MiB and corresponding
normal-heap subtraction. This confirms the cap in the actual linked
binary, not just upstream documentation. The original verified 3DSX
reproduced the same 2/9 graphics-pressure result as its installed CIA.

Diagnostic only: made disposable local copies of the open-source
runtime 3DSX, changing the linked allocator cap and corresponding
normal-heap calculation. First incomplete 48 MiB trial entered startup
panic (2 changed constants, no matching adjustment to normal-heap split);
discarded and not delivered. Corrected 48 MiB cap-only diagnostic
SHA256 3a4a3cff91060708d31f0ae74da71e303290150b2ecc3509192a71bfe2c1fc51:
8/9 pressure checks pass, all six formerly black target samples correct,
dialogue remains black. Out-of-VRAM and linear allocation warnings
still present. Corrected 64 MiB cap-only diagnostic SHA256
c23578138bf788d3104cecb28c1c716c6b04847a2473d11c3e5c4b4d7754d13d:
9/9 pressure checks pass, no VRAM/linear allocation warnings in runtime log.
Both ran in New 3DS mode. No audio test was attempted in these graphics
fixtures. Private actual-game 64 MiB diagnostic failed during title
startup while loading an image (SDL out-of-memory); ordinary heap
headroom is insufficient, so this is NOT a viable release setting.
Private 48 MiB title/game run started next. No binary modifications
are release candidates; original verified artifacts unchanged.

Prepared source patch 0009 (local 4475c99, 4e161c3; staged remote
a7ca8b9b130f408fd189679f010ff7e328e59388, host test
4878cc4e6776324282ae3c387ded3622ca009fb3). Wraps libctru's existing
allocator, uses queried commit limits before allocation, preserves
explicit heap configurations and lower-memory defaults, logs actual
heap sizes and free GPU memory after startup. Default candidate 48 MiB
requires at least 104 MiB of uncommitted process memory (56 MiB normal
heap headroom); 64 MiB only explicit build setting and requires at least
112 MiB (48 MiB normal heap headroom), otherwise falls back to 48 or
default. Pure host UBSan policy checks and host linker-wrapper mocks
passed for both settings. No native compile of 0009; patch deliberately
not wired into active branch until cache-only candidate can be tested.
Build 53054888215 now reports native build-and-test and disposable CIA
installed-title probe passed; audio PCM step still running, artifact not
yet published. Do not cancel or duplicate. Download exact produced
runtime when available and compare pressure test before combining fixes.

Correction to earlier profile terminology: upstream main3ds.cpp forces
enableHires=true and replaces a 1.0 framebuffer factor with 0.5. Thus
the private "safe" JSON requested no hires but did not necessarily run
without scaled framebuffers; screenshots and scene/color measurements
remain valid, but config intention is not proof of effective mode.
