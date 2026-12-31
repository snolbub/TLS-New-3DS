#!/usr/bin/env python3
"""Check a capture of the WAV/OGG/MP3 synthetic continuity probe.

The ordered frequencies are labels for the three codec phases. This
measures missing signal windows and brief low-amplitude regions within
each phase, not audio device latency or hardware DSP fidelity.
"""
import argparse
from array import array
import sys
from pathlib import Path
import importlib.util

spec=importlib.util.spec_from_file_location("capture",Path(__file__).with_name("check-pcm-capture.py"))
capture=importlib.util.module_from_spec(spec)
spec.loader.exec_module(capture)
PHASES=(("WAV",440),("OGG",660),("MP3",220))
SHORT=capture.RATE//100

def longest_false(seq):
    longest=run=0
    for value in seq:
        run=0 if value else run+1
        longest=max(longest,run)
    return longest

def report(path, min_windows=30, max_gap_ms=100):
    timeline=[]
    frames,*_=capture.assess(path,[f for _,f in PHASES],timeline=timeline)
    # Signed-16 stereo samples: use both channels instead of summing them.
    samples=array("h")
    samples.frombytes(path.read_bytes())
    if sys.byteorder!="little":samples.byteswap()
    previous=-1
    metrics=[]
    for name,hz in PHASES:
        seen=[i for i,w in enumerate(timeline) if w[hz]>0.5]
        if not seen:
            metrics.append((name,False,0,0,0,None,None))
            continue
        first,last=seen[0],seen[-1]
        band_gap=100*longest_false(w[hz]>0.5 for w in timeline[first:last+1])
        # Skip the two boundary windows to avoid intentional stop/start
        # edges. Within the sustained phase, report low-power 10ms gaps.
        a=(first+1)*capture.WINDOW*2
        b=last*capture.WINDOW*2
        amp_gap=10*longest_false(
            sum(v*v for v in samples[i:i+SHORT*2])>=100*(SHORT*2)
            for i in range(a,b,SHORT*2))
        ok=len(seen)>=min_windows and first>previous and max(band_gap,amp_gap)<=max_gap_ms
        previous=last
        metrics.append((name,ok,len(seen),band_gap,amp_gap,first,last))
    return frames,metrics

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("pcm",type=Path)
    p.add_argument("--min-windows",type=int,default=30)
    p.add_argument("--max-gap-ms",type=int,default=100)
    a=p.parse_args()
    if a.min_windows<3 or a.max_gap_ms<0:
        p.error("invalid continuity thresholds")
    frames,metrics=report(a.pcm,a.min_windows,a.max_gap_ms)
    print("frames="+str(frames))
    for name,ok,n,band,amp,first,last in metrics:
        print(f"TLS_PCM_CONTINUITY_{name} {'PASS' if ok else 'FAIL'} dominant_100ms={n} max_missing_band_ms={band} max_low_power_ms={amp} first_window={first} last_window={last}")
    sys.exit(0 if all(row[1] for row in metrics) else 1)
