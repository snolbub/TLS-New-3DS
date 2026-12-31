#!/usr/bin/env python3
"""Assess synthetic-tone playback from signed 16-bit little-endian stereo PCM.

A dominant expected frequency verifies signal presence, not uninterrupted
playback or hardware audio quality. Never commit game music or raw captures.
"""
import argparse
from array import array
import math
from pathlib import Path
import sys

RATE = 44100
WINDOW = RATE // 10

def assess(path, expected, timeline=None):
    hann = [0.5-0.5*math.cos(2*math.pi*i/(WINDOW-1)) for i in range(WINDOW)]
    # Window length is exactly 100 ms, so DFT bins are 10 Hz apart.
    # Include adjacent Hann bins and modest playback-timing variation.
    refs = {}
    for hz in expected:
        bins = range(max(10, round(hz/10)*10-30), round(hz/10)*10+31, 10)
        refs[hz] = [2*math.cos(2*math.pi*f/RATE) for f in bins]
    frames=nonzero=peak=active=gaps=gap=0
    counts={hz:0 for hz in expected}
    strongest={hz:0.0 for hz in expected}
    with path.open("rb") as capture:
        while raw:=capture.read(WINDOW*4):
            if len(raw)%4:
                raise ValueError("partial stereo frame")
            samples=array("h")
            samples.frombytes(raw)
            if sys.byteorder!="little":
                samples.byteswap()
            frames+=len(samples)//2
            nonzero+=sum(v!=0 for v in samples)
            peak=max(peak,max(map(abs,samples),default=0))
            if len(samples)!=WINDOW*2:
                break
            x=[(samples[i]+samples[i+1])/2 for i in range(0,len(samples),2)]
            if timeline is not None: timeline.append({hz:0.0 for hz in expected})
            if sum(v*v for v in x)/WINDOW<100:
                if active:gap+=1
                continue
            active+=1
            gaps=max(gaps,gap);gap=0
            x=[v*w for v,w in zip(x,hann)]
            total=sum(v*v for v in x)
            if not total:
                continue
            for hz,coeffs in refs.items():
                power=0
                for coeff in coeffs:
                    prev=prev2=0.0
                    for v in x:
                        prev,prev2=v+coeff*prev-prev2,prev
                    power+=max(0,prev*prev+prev2*prev2-coeff*prev*prev2)
                ratio=min(1.0,2*power/(WINDOW*total))
                if timeline is not None: timeline[-1][hz]=ratio
                strongest[hz]=max(strongest[hz],ratio)
                if ratio>0.5:
                    counts[hz]+=1
    return frames,nonzero,peak,active,counts,strongest,gaps*100

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("capture",type=Path)
    p.add_argument("--expected",type=int,nargs="+",default=[440])
    p.add_argument("--min-windows",type=int,default=3)
    a=p.parse_args()
    if not all(40<=f<=RATE//2-40 for f in a.expected) or a.min_windows<1:
        p.error("invalid tone frequency or minimum count")
    frames,nz,peak,active,counts,strongest,gap=assess(a.capture,a.expected)
    print(f"frames={frames} nonzero_samples={nz} peak={peak} active_100ms={active} max_interior_inactive_ms={gap}")
    for hz in a.expected:
        print(f"tone={hz}Hz dominant_windows={counts[hz]} strongest_band_ratio={strongest[hz]:.6f}")
    ok=all(n>=a.min_windows for n in counts.values())
    print("TLS_SYNTHETIC_WAVEFORM", "PASS" if ok else "FAIL")
    sys.exit(0 if ok else 1)
