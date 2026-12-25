#!/usr/bin/env python3
"""Sharp region screenshots.

At a fractional scale like 1.25, `grim -g` gives blurry crops. So take the whole
screen and cut the region out of it.

usage: crop.py "X,Y WxH" out.png     (geometry in slurp's global coordinates)
"""
import io
import json
import re
import subprocess
import sys

from PIL import Image


def main():
    geom, out = sys.argv[1:3]
    x, y, w, h = map(int, re.fullmatch(r"(-?\d+),(-?\d+) (\d+)x(\d+)", geom).groups())
    monitors = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"]))
    for m in monitors:
        mw, mh = m["width"] / m["scale"], m["height"] / m["scale"]
        if m["transform"] % 2:
            mw, mh = mh, mw
        rx, ry = x - m["x"], y - m["y"]
        # half a pixel of slack: logical sizes are rounded
        if rx < 0 or ry < 0 or rx + w > mw + 0.5 or ry + h > mh + 0.5:
            continue
        ppm = subprocess.check_output(["grim", "-t", "ppm", "-o", m["name"], "-"])
        img = Image.open(io.BytesIO(ppm))
        sx, sy = img.width / mw, img.height / mh
        box = (round(rx * sx), round(ry * sy),
               min(img.width, round((rx + w) * sx)), min(img.height, round((ry + h) * sy)))
        img.crop(box).save(out)
        return
    # the region spans several outputs, so there is no single native grid
    subprocess.check_call(["grim", "-g", geom, out])


if __name__ == "__main__":
    main()
