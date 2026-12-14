#!/usr/bin/env python3
"""In-world props that were still labelled placeholders: skill objects, tutorial props, small enemy/boss parts.

Usage (from relic-keep/):  python3 tools/gen_world_props.py [ids...]
Then: godot --headless --path . --import

Same style as tools/gen_hazards.py (shared shade_outline: light upper-left, dark outline). Sizes are fixed:
    skills/bear_trap 16x16 (sits on the bottom rows)   skills/crossbow_bolt 8x4 (points right)
    skills/crossbow_turret 16x16 (faces right)         skills/fire_bomb 16x16
    tutorial/sign 16x16   tutorial/training_dummy 16x32 (feet on the bottom row)
    bosses/warden_shield 16x32   enemies/bone_pile 16x8   enemies/sludge_glob 8x8
Replace art: drop a PNG at the same path (same size) and leave that id out when re-running.
"""
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_hazards import (OUT, STEEL_L, STEEL, STEEL_D, IRON, IRON_D, BRASS, FIRE, TOX_L, TOX, TOX_D,  # noqa: E402
                         rgb, shade_outline)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPR = os.path.join(ROOT, "assets/sprites")
WOOD_L, WOOD, WOOD_D = rgb("a8784a"), rgb("6e4a2c"), rgb("4a3020")
STRAW, STRAW_D = rgb("d8b860"), rgb("a08040")
BONE, BONE_D = rgb("e6dcc0"), rgb("a89c80")
RED = rgb("b8302a")


def new(w, h):
    img = Image.new("RGBA", (w, h))
    return img, ImageDraw.Draw(img)


def bear_trap():
    img, d = new(16, 16)
    d.rectangle((2, 13, 13, 14), fill=IRON)  # base plate
    d.ellipse((6, 12, 9, 14), fill=STEEL_D)  # pressure plate
    for x0, x1 in ((1, 6), (9, 14)):  # open jaws
        d.line((x0, 12, x1, 12), fill=STEEL)
    for x in (1, 3, 5, 10, 12, 14):  # teeth
        d.line((x, 9, x, 11), fill=STEEL_L)
    return shade_outline(img)


def skill_bolt():
    img, d = new(8, 4)
    d.line((1, 2, 5, 2), fill=WOOD_L)
    img.putpixel((0, 1), RED)
    img.putpixel((0, 3), RED)
    img.putpixel((6, 1), STEEL)
    img.putpixel((6, 2), STEEL_L)
    img.putpixel((7, 2), STEEL_L)
    img.putpixel((6, 3), STEEL_D)
    return img


def crossbow_turret():
    img, d = new(16, 16)
    d.line((7, 9, 3, 14), fill=WOOD, width=2)  # tripod
    d.line((8, 9, 12, 14), fill=WOOD, width=2)
    d.line((7, 9, 7, 14), fill=WOOD_D)
    d.rectangle((3, 6, 12, 8), fill=WOOD_L)  # stock
    d.arc((9, 1, 15, 13), 300, 60, fill=STEEL, width=2)  # bow limbs
    d.line((12, 2, 10, 7), fill=STEEL_L)  # string
    d.line((10, 7, 12, 12), fill=STEEL_L)
    img.putpixel((13, 7), STEEL_L)
    return shade_outline(img)


def fire_bomb():
    img, d = new(16, 16)
    d.ellipse((3, 5, 12, 14), fill=IRON)
    d.rectangle((6, 3, 9, 5), fill=IRON_D)  # neck
    d.line((8, 3, 10, 1), fill=WOOD_L)  # fuse
    img = shade_outline(img)
    img.putpixel((5, 7), STEEL_L)  # glint
    img.putpixel((11, 0), FIRE[0])  # spark
    img.putpixel((10, 0), FIRE[1])
    img.putpixel((11, 1), FIRE[2])
    return img


def sign():
    img, d = new(16, 16)
    d.rectangle((7, 8, 8, 15), fill=WOOD_D)  # post
    d.rectangle((1, 2, 14, 8), fill=WOOD)  # board
    d.line((1, 5, 14, 5), fill=WOOD_D)  # plank gap
    for x in (3, 12):
        img.putpixel((x, 3), STEEL)  # nails
    d.line((4, 4, 10, 4), fill=WOOD_L)  # "writing" scratches
    d.line((4, 7, 9, 7), fill=WOOD_L)
    return shade_outline(img)


def training_dummy():
    img, d = new(16, 32)
    d.rectangle((7, 20, 8, 31), fill=WOOD_D)  # post
    d.rectangle((5, 29, 10, 31), fill=WOOD)  # foot
    d.rectangle((3, 13, 12, 22), fill=STRAW)  # sack body
    d.line((1, 15, 14, 15), fill=WOOD, width=2)  # arm bar
    d.ellipse((4, 4, 11, 12), fill=STRAW)  # head
    d.line((6, 8, 7, 8), fill=STRAW_D)  # stitched eyes
    d.line((9, 8, 10, 8), fill=STRAW_D)
    d.ellipse((5, 16, 10, 21), fill=RED)  # target
    d.ellipse((7, 18, 8, 19), fill=rgb("f0e0c0"))
    d.line((3, 22, 12, 22), fill=STRAW_D)  # rope
    return shade_outline(img)


def warden_shield():
    img, d = new(16, 32)
    d.rounded_rectangle((2, 2, 13, 29), radius=3, fill=IRON)
    d.rectangle((4, 4, 11, 27), fill=rgb("3a3e52"))  # inner panel
    d.line((7, 6, 7, 25), fill=RED, width=2)  # warden emblem: red bar + cross
    d.line((5, 11, 10, 11), fill=RED)
    for x, y in ((3, 3), (12, 3), (3, 28), (12, 28), (3, 15), (12, 15)):
        img.putpixel((x, y), STEEL_L)  # rivets
    return shade_outline(img)


def bone_pile():
    img, d = new(16, 8)
    d.line((1, 6, 9, 4), fill=BONE)
    d.line((5, 7, 14, 6), fill=BONE_D)
    d.line((3, 5, 7, 7), fill=BONE)
    d.ellipse((9, 1, 14, 6), fill=BONE)  # skull
    img.putpixel((11, 3), OUT)
    img.putpixel((13, 3), OUT)
    return shade_outline(img)


def sludge_glob():
    img, d = new(8, 8)
    d.ellipse((1, 2, 6, 7), fill=TOX)
    img.putpixel((3, 1), TOX)
    img.putpixel((4, 6), TOX_D)
    img.putpixel((5, 5), TOX_D)
    img = shade_outline(img)
    img.putpixel((2, 3), TOX_L)
    return img


ALL = {
    "skills/bear_trap": bear_trap, "skills/crossbow_bolt": skill_bolt, "skills/crossbow_turret": crossbow_turret,
    "skills/fire_bomb": fire_bomb, "tutorial/sign": sign, "tutorial/training_dummy": training_dummy,
    "bosses/warden_shield": warden_shield, "enemies/bone_pile": bone_pile, "enemies/sludge_glob": sludge_glob,
}

if __name__ == "__main__":
    for k in (sys.argv[1:] or ALL):
        path = os.path.join(SPR, k + ".png")
        old = Image.open(path).size if os.path.exists(path) else None
        im = ALL[k]()
        assert old is None or old == im.size, "%s: size changed %s -> %s" % (k, old, im.size)
        im.save(path)
        print("prop %-24s %dx%d" % (k, *im.size))
