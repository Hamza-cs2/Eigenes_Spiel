#!/usr/bin/env python3
"""Legacy root sprites that were still flat placeholders (assets/sprites/*.png): arrow, pedestal, slash.

Usage (from relic-keep/):  python3 tools/gen_misc_sprites.py [ids...]
Then: godot --headless --path . --import

    arrow.png    8x4   enemy arrow, points RIGHT (rotated to the flight direction)
    pedestal.png 32x8  stone relic pedestal (top surface on row 0)
    slash.png    32x16 enemy melee arc, WHITE on purpose: scenes tint it with modulate. Faces right.
Sizes are fixed (the script refuses changes). Replace art: drop a PNG at the same path and skip that id.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPR = os.path.join(ROOT, "assets/sprites")


def rgb(h, a=255):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


OUT = rgb("0c0a14")


def arrow():
    img = Image.new("RGBA", (8, 4))
    px = img.load()
    for x in range(1, 6):
        px[x, 2] = rgb("a8784a")  # shaft
    px[0, 1], px[0, 3], px[1, 1], px[1, 3] = (rgb("e6e0d0"),) * 4  # fletching
    px[6, 1], px[6, 2], px[6, 3], px[7, 2] = rgb("a0a8b8"), rgb("e6eaf2"), rgb("5a6278"), rgb("e6eaf2")  # head
    return img


def pedestal():
    img = Image.new("RGBA", (32, 8))
    d = ImageDraw.Draw(img)
    st_l, st, st_d = rgb("9a96a8"), rgb("6a6678"), rgb("44404e")
    d.rectangle((2, 0, 29, 2), fill=st)  # top slab
    d.line((2, 0, 29, 0), fill=st_l)
    d.rectangle((6, 3, 25, 5), fill=st_d)  # neck
    d.rectangle((3, 6, 28, 7), fill=st)  # foot
    d.line((3, 6, 28, 6), fill=st_l)
    for x in (10, 16, 21):  # carved glyphs glowing faintly
        img.putpixel((x, 4), rgb("5ee0d0"))
    d.line((1, 0, 1, 2), fill=OUT)
    d.line((30, 0, 30, 2), fill=OUT)
    d.line((5, 3, 5, 5), fill=OUT)
    d.line((26, 3, 26, 5), fill=OUT)
    d.line((2, 6, 2, 7), fill=OUT)
    d.line((29, 6, 29, 7), fill=OUT)
    return img


def slash():
    """Tapered crescent: solid bright leading edge, fading trail inside."""
    img = Image.new("RGBA", (32, 16))
    px = img.load()
    cx, cy = 12.0, 7.5
    for y in range(16):
        for x in range(32):
            dx, dy = (x + 0.5 - cx) / 15.0, (y + 0.5 - cy) / 7.8
            r = math.hypot(dx, dy)
            if dx <= 0 or r > 1.0:
                continue
            thick = 0.38 * (1 - abs(dy) ** 1.5)  # thick in the middle, pointed tips
            inner = 1.0 - thick
            if r < inner:
                continue
            t = (r - inner) / max(thick, 0.01)  # 0 inner .. 1 outer edge
            a = int(255 * min(1.0, 0.25 + t * 0.9))
            px[x, y] = (255, 255, 255, a)
    return img


ALL = dict(arrow=arrow, pedestal=pedestal, slash=slash)

if __name__ == "__main__":
    for k in (sys.argv[1:] or ALL):
        path = os.path.join(SPR, k + ".png")
        old = Image.open(path).size if os.path.exists(path) else None
        im = ALL[k]()
        assert old is None or old == im.size, "%s: size changed %s -> %s" % (k, old, im.size)
        im.save(path)
        print("sprite %-10s %dx%d" % (k, *im.size))
