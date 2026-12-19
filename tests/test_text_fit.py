#!/usr/bin/env python3
"""Every feat name and line fits the 136 px beside the feats grid, measured
with the real .fnt glyph widths (the Lua render stub only estimates them; the
simulator caught "Meadow Pitche" clipped, 2026-12-19).   python3 tests/test_text_fit.py"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import snap_render as R  # noqa: E402

W = 136


def width(path, s):
    widths, _, tracking = R.font(path)
    return sum(widths.get(c, 0) for c in s) + tracking * max(0, len(s) - 1)


src = open(os.path.join(HERE, "..", "source", "constants.lua"), encoding="utf-8").read()
feats = re.findall(r'id = "(\w+)", name = "([^"]+)", how = "([^"]+)"', src)
fails = 0
for fid, name, how in feats:
    if width("fonts/Roobert-11-Bold", name) > W:
        parts = name.split(" ", 1)
        if len(parts) < 2 or any(width("fonts/Roobert-11-Bold", p) > W for p in parts):
            print("FAIL name", fid, name); fails += 1
    if width("fonts/Roobert-10-Bold", how) > W:
        print("FAIL how", fid, how, width("fonts/Roobert-10-Bold", how)); fails += 1
print(f"{len(feats)} feats checked, {fails} failed")
sys.exit(1 if fails or not feats else 0)
