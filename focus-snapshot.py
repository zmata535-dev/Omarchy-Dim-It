#!/usr/bin/env python3
"""Capture the focused Hyprland window and a pointer point inside it."""

import json
import re
import subprocess


window = json.loads(subprocess.check_output(["hyprctl", "-j", "activewindow"], text=True))
cursor = subprocess.check_output(["hyprctl", "cursorpos"], text=True).strip()
match = re.fullmatch(r"(-?\d+),\s*(-?\d+)", cursor)
if not match or not re.fullmatch(r"0x[0-9a-f]+", str(window.get("address", "")), re.I):
    raise SystemExit("could not read the focused window and pointer position")

x, y = map(int, match.groups())
at, size = window.get("at"), window.get("size")
if isinstance(at, list) and len(at) == 2 and isinstance(size, list) and len(size) == 2:
    left, top = map(int, at)
    width, height = map(int, size)
    if width > 0 and height > 0 and not (left <= x < left + width and top <= y < top + height):
        x, y = left + width // 2, top + height // 2

print(json.dumps({"address": window["address"], "x": x, "y": y}))
