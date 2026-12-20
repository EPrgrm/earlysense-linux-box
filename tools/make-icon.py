#!/usr/bin/env python3
"""Draws the Box Demo desktop icon (96x96 PNG) with Pillow. Usage: make-icon.py OUTPUT.png"""
import sys
from PIL import Image, ImageDraw

S = 96
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle((4, 4, S - 5, S - 5), radius=16, fill=(26, 34, 45, 255), outline=(47, 129, 247, 255), width=4)
# three dashboard bars
for x, h, col in ((20, 34, (46, 160, 67)), (40, 50, (47, 129, 247)), (60, 24, (187, 128, 9))):
    d.rounded_rectangle((x, 72 - h, x + 14, 72), radius=3, fill=col + (255,))
# a small "heartbeat" line on top
d.line([(16, 26), (30, 26), (36, 16), (44, 36), (50, 22), (56, 26), (80, 26)], fill=(232, 238, 245, 255), width=3)
img.save(sys.argv[1] if len(sys.argv) > 1 else "boxdemo.png")
