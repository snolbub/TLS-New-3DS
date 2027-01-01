#!/usr/bin/env python3
"""Check input events captured by the isolated Azahar navigation probe."""
import argparse
from collections import Counter
from pathlib import Path
import re
import sys

EXPECTED = ["DOWN", "UP", "LEFT", "RIGHT"] * 2 + ["C", "B", "L", "R"]
DIR4 = {"DOWN": "2", "UP": "8", "LEFT": "4", "RIGHT": "6"}

def evaluate(text, require_down_repeat=False, require_single_taps=False):
    errors = []
    if "COMPLETE" not in text.splitlines():
        errors.append("probe did not complete")
    if "CURSOR FAIL" in text:
        errors.append("v10 cursor repeat was not consumed exactly once")
    triggers, presses, repeats = [], [], Counter()
    released = True
    down_holds, down_repeats = [], 0
    tap_repeats = Counter()
    tap_key = None
    for line in text.splitlines():
        m = re.fullmatch(r"(\d+) press=([^ ]*) trigger=([^ ]*) repeat=([^ ]*) dir4=(\d+)", line)
        if not m:
            continue
        _, press, trigger, repeat, direction = m.groups()
        if trigger:
            triggers.append(trigger)
        if repeat:
            repeats[repeat] += 1
            for key in repeat.split(","):
                if require_single_taps and key in DIR4 and key != press:
                    errors.append("direction repeated without corresponding press: "+line)
            if repeat == "DOWN":
                down_repeats += 1
        if press and released:
            presses.append(press)
            tap_key = press
            tap_repeats.clear()
            released = False
        if press and tap_key != press:
            errors.append("key changed without release: "+line)
        if repeat and tap_key is not None:
            tap_repeats.update(repeat.split(","))
        if not press:
            if not released and require_single_taps and tap_key in DIR4:
                if tap_repeats[tap_key] != 1:
                    errors.append(f"short tap {len(presses)} ({tap_key}) produced {tap_repeats[tap_key]} repeat events, expected 1")
            tap_key = None
            if not released and presses and presses[-1] == "DOWN":
                down_holds.append(down_repeats)
                down_repeats = 0
            released = True
        if direction != DIR4.get(press, "0"):
            errors.append("incorrect dir4: "+line)
    if triggers != EXPECTED:
        errors.append(f"trigger sequence {triggers!r}, expected {EXPECTED!r}")
    if require_down_repeat and (len(down_holds) != 2 or min(down_holds) < 2):
        errors.append("two long DOWN holds did not each produce a held repeat")
    if presses != EXPECTED or not released:
        errors.append(f"press/release sequence {presses!r}; released={released}")
    print(f"Triggers {len(triggers)}/{len(EXPECTED)}; repeat counts {dict(repeats)}")
    for error in errors:
        print("FAIL:", error)
    if not errors:
        print("PASS: D-pad, Circle Pad, confirm/cancel, shoulder mapping and release")
    return not errors

if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("events",type=Path)
    g = p.add_mutually_exclusive_group()
    g.add_argument("--require-down-repeat", action="store_true")
    g.add_argument("--require-single-taps", action="store_true")
    args=p.parse_args()
    sys.exit(0 if evaluate(args.events.read_text(), args.require_down_repeat, args.require_single_taps) else 1)
