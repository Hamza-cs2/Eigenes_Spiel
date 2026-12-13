#!/usr/bin/env python3
"""HUD frame + portrait + flask sprites (assets/sprites/ui/), drawn in code so they can be regenerated.

Usage (from relic-keep/):  python3 tools/gen_ui.py [frame_ornate slot_frame bar_frame portrait flask]
Then: godot --headless --path . --import

NinePatch frames keep their sizes and margins (the scenes rely on them):
    frame_ornate.png 32x32 margin 5   slot_frame.png 32x32 margin 4   bar_frame.png 16x16 margin 2
Visible border is 3 px (2 px for the bar): HUD content sits 3-4 px inside the frames. Edges are uniform along their length (they stretch), detail only lives in the corners.
    portrait.png 32x32 (hooded hero bust)   flask_full.png / flask_empty.png 8x16 (bottle in rows 2-13)
Replace art: change the colours below or drop a hand-painted PNG at the same path (same size + margins).
"""
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI = os.path.join(ROOT, "assets/sprites/ui")


def rgb(h, a=255):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


OUT = rgb("0c0a14")
GOLD_L = rgb("f2c66a")
GOLD = rgb("c08a3a")
GOLD_D = rgb("7a5224")
FILL = rgb("16121e", 235)
GEM = rgb("5ee0d0")
T = (0, 0, 0, 0)


def frame(size, m, gem=True, opaque=False):
    """Bevelled gold frame, 3 px visible border (the HUD insets its content by 3-4 px): outline,
    gold lit top-left / dark bottom-right, dark inner line, then fill. Corner studs stay inside margin m."""
    fill = FILL[:3] + (255,) if opaque else FILL
    img = Image.new("RGBA", (size, size), fill)
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = min(x, y, size - 1 - x, size - 1 - y)
            br = (size - 1 - x) == d or (size - 1 - y) == d  # bottom/right side
            if d == 0:
                px[x, y] = OUT
            elif d == 1:
                px[x, y] = GOLD_D if br else GOLD_L
            elif d == 2 and m >= 3:
                px[x, y] = OUT
    if m >= 4:  # corner studs (inside the margin, so they never stretch)
        for cx, cy in ((1, 1), (size - 3, 1), (1, size - 3), (size - 3, size - 3)):
            px[cx, cy], px[cx + 1, cy], px[cx, cy + 1], px[cx + 1, cy + 1] = GOLD_L, GOLD, GOLD, GOLD_D
            if gem and m >= 5:
                px[cx + 1, cy + 1] = GEM
    for cx, cy in ((0, 0), (size - 1, 0), (0, size - 1), (size - 1, size - 1)):
        px[cx, cy] = T  # rounded outer corners
    return img


def portrait():
    """Hooded hero bust on a dark backdrop (matches the player sprite: navy hood, amber eyes, cyan rim)."""
    img = Image.new("RGBA", (32, 32), rgb("1c1828"))
    px = img.load()
    hood, hood_d, hood_l = rgb("2a2e4c"), rgb("1a1c32"), rgb("4a527e")
    body, cape = rgb("343a5e"), rgb("a8382a")
    rim, eye, face = rgb("5ee0d0"), rgb("ffe6a0"), rgb("0c0a14")
    for y in range(32):
        for x in range(32):
            if ((x - 15.5) / 14) ** 2 + ((y - 31) / 9) ** 2 <= 1:  # shoulders
                px[x, y] = cape if abs(x - 15.5) > 10 else body
            if ((x - 15.5) / 9) ** 2 + ((y - 15) / 11) ** 2 <= 1 and y < 26:  # hood
                px[x, y] = hood_l if x < 12 and y < 14 else hood
                if x > 20:
                    px[x, y] = hood_d
            if ((x - 16) / 5.5) ** 2 + ((y - 17) / 5) ** 2 <= 1:  # shadowed face opening
                px[x, y] = face
    for x, y in ((13, 17), (14, 17), (18, 17), (19, 17)):  # glowing eyes
        px[x, y] = eye
    for x, y in ((13, 16), (18, 16)):
        px[x, y] = rgb("fff8e0")
    src = img.copy().load()
    for y in range(1, 31):  # cyan rim on the left edge of hood + shoulders
        for x in range(1, 31):
            if src[x, y] in (hood, hood_l, body, cape) and src[x - 1, y] == rgb("1c1828"):
                px[x, y] = rim
    for x, y, c in ((16, 3, rgb("ff8a2a")), (17, 2, rgb("ffb43c")), (16, 2, rgb("ff8a2a")), (17, 1, rgb("ffe6a0"))):
        px[x, y] = c
    return img


def flask(full):
    """8x16, bottle in rows 2-12: cork, neck, round body with liquid + glass shine."""
    img = Image.new("RGBA", (8, 16), T)
    px = img.load()
    rows = [
        "...cc...",
        "..occo..",
        "..onno..",
        "..onno..",
        ".oggggo.",
        "olllllgo",
        "olwlllgo",
        "ollllldo",
        "ollllddo",
        ".oddddo.",
        "..oooo..",
    ]
    liquid = (rgb("ff6a7a"), rgb("e83a50"), rgb("a0203a")) if full else (rgb("3a3848"), rgb("2a2836"), rgb("1e1c28"))
    pal = dict(o=OUT, c=rgb("8a5a30"), n=rgb("9aa2b8"), g=rgb("6a7088"), w=rgb("ffffff") if full else rgb("6a7088"),
               l=liquid[1], d=liquid[2])
    for j, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                px[x, 2 + j] = pal[ch]
    if full:
        px[2, 7] = liquid[0]
    return img


def build(which):
    os.makedirs(UI, exist_ok=True)
    jobs = {
        "frame_ornate": lambda: [("frame_ornate.png", frame(32, 5))],
        "slot_frame": lambda: [("slot_frame.png", frame(32, 4, gem=False))],
        "bar_frame": lambda: [("bar_frame.png", frame(16, 2, opaque=True))],
        "portrait": lambda: [("portrait.png", portrait())],
        "flask": lambda: [("flask_full.png", flask(True)), ("flask_empty.png", flask(False))],
    }
    for k in which or jobs:
        for name, img in jobs[k]():
            img.save(os.path.join(UI, name))
            print("ui %-16s %dx%d" % (name, *img.size))


if __name__ == "__main__":
    build(sys.argv[1:])
