#!/usr/bin/env python3
"""Weapon icon/sprites that were still labelled placeholder boxes (assets/sprites/weapons/).

Usage (from relic-keep/):  python3 tools/gen_weapon_sprites.py [ids...]
Then: godot --headless --path . --import

Same style as the W8 weapon pack: diagonal 16x16 silhouette, light from the upper-left, 1 px dark outline.
Sizes match the old files (rusty_sword/shield/hand_crossbow/throwing_knives 16x16, crossbow_bolt 16x8,
throwing_knife 8x8). Projectiles point RIGHT (the scenes rotate them to the flight direction).
Replace art: edit the drawing below or drop a hand-painted PNG at the same path and skip that id.
"""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "assets/sprites/weapons")


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


OUT = rgb("0c0a14")
STEEL_L, STEEL, STEEL_D = rgb("e6eaf2"), rgb("a8b0c0"), rgb("687088")
RUST, RUST_D = rgb("a0582c"), rgb("6a3a20")
WOOD_L, WOOD, WOOD_D = rgb("a8784a"), rgb("6e4a2c"), rgb("4a3020")
BRASS, BRASS_D = rgb("e0b050"), rgb("9a7030")
RED = rgb("c83a3a")


def finish(img):
    """Upper-left light, lower-right shade, then a closed 1 px outline."""
    src = img.copy()
    sp, px = src.load(), img.load()
    W, H = img.size
    op = lambda x, y: 0 <= x < W and 0 <= y < H and sp[x, y][3] > 0
    for y in range(H):
        for x in range(W):
            c = sp[x, y]
            if c[3] == 0:
                continue
            if not op(x, y - 1) or not op(x - 1, y):
                px[x, y] = tuple(min(255, v + 30) for v in c[:3]) + (255,)
            elif not op(x, y + 1) or not op(x + 1, y):
                px[x, y] = tuple(int(v * 0.75) for v in c[:3]) + (255,)
    src2 = img.copy().load()
    for y in range(H):
        for x in range(W):
            if src2[x, y][3] == 0 and any(op(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = OUT
    return img


def rusty_sword():
    img = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(img)
    d.line((5, 10, 13, 2), fill=STEEL, width=2)
    d.line((6, 8, 12, 2), fill=STEEL_L)  # edge highlight
    for x, y in ((9, 6), (11, 4), (7, 9), (12, 3)):
        img.putpixel((x, y), RUST if (x + y) % 2 else RUST_D)  # rust spots
    d.line((3, 8, 7, 12), fill=BRASS_D)  # guard
    d.line((3, 12, 5, 10), fill=WOOD, width=2)  # grip
    img.putpixel((2, 13), BRASS)  # pommel
    return finish(img)


def shield():
    img = Image.new("RGBA", (16, 16))
    px = img.load()
    for y in range(1, 15):
        half = 6 if y < 9 else max(1, 6 - (y - 8))  # heater shape
        for x in range(8 - half, 8 + half):
            px[x, y] = WOOD if (x // 3) % 2 else WOOD_L  # planks
            if x in (8 - half, 8 + half - 1) or y == 1:
                px[x, y] = STEEL_D  # iron rim
    for x, y in ((7, 6), (8, 6), (7, 7), (8, 7)):
        px[x, y] = STEEL  # boss
    px[7, 6] = STEEL_L
    return finish(img)


def hand_crossbow():
    """Playtest 2 redraw: top-down crossbow pointing right. Stock along the middle, one solid curved
    prod (bow) across the front, string pulled back to the latch, bolt loaded."""
    img = Image.new("RGBA", (16, 16))
    px = img.load()
    STRING = rgb("e8dcc0")
    # prod: solid C-curve bulging forward, 2 px thick, tips swept back
    prod = {1: (10, 10), 2: (10, 11), 3: (11, 12), 4: (11, 12), 5: (12, 13), 6: (12, 13), 7: (12, 13), 8: (12, 13),
            9: (12, 13), 10: (12, 13), 11: (11, 12), 12: (11, 12), 13: (10, 11), 14: (10, 10)}
    # string from the tips back to the latch (x 5)
    for (x0, y0, x1, y1) in ((9, 1, 5, 7), (9, 14, 5, 8)):
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n + 1):
            px[round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)] = STRING
    for y, (a, b) in prod.items():
        for x in range(a, b + 1):
            px[x, y] = STEEL if x == b else STEEL_D
    # stock (wood) + latch (brass) + loaded bolt
    for x in range(1, 12):
        px[x, 7] = WOOD_L if x > 2 else WOOD
        px[x, 8] = WOOD_D if x > 2 else WOOD
    px[1, 6] = px[2, 6] = WOOD  # wider butt
    px[1, 9] = px[2, 9] = WOOD_D
    px[5, 7] = px[5, 8] = BRASS
    px[14, 7] = STEEL_L  # bolt head sticking out in front
    px[14, 8] = STEEL
    return finish(img)


def throwing_knives():
    img = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(img)
    for (x0, y0, x1, y1) in ((3, 13, 7, 3), (6, 13, 11, 4), (9, 14, 14, 7)):
        mx, my = x0 + (x1 - x0) * 0.4, y0 + (y1 - y0) * 0.4
        d.line((x0, y0, mx, my), fill=RED if x0 == 6 else WOOD_D)  # wrapped handle
        d.line((mx, my, x1, y1), fill=STEEL)
        img.putpixel((x1, y1), STEEL_L)
    return finish(img)


def crossbow_bolt():
    img = Image.new("RGBA", (16, 8))
    d = ImageDraw.Draw(img)
    d.line((3, 4, 12, 4), fill=WOOD_L)
    d.polygon([(12, 2), (15, 4), (12, 6)], fill=STEEL)
    d.line((1, 3, 4, 3), fill=RED)
    d.line((1, 5, 4, 5), fill=RED)
    img.putpixel((13, 3), STEEL_L)
    return finish(img)


def throwing_knife():
    img = Image.new("RGBA", (8, 8))
    d = ImageDraw.Draw(img)
    d.line((1, 4, 2, 4), fill=WOOD_D)
    d.line((3, 4, 6, 4), fill=STEEL)
    img.putpixel((6, 3), STEEL_L)
    img.putpixel((3, 3), BRASS)
    return finish(img)


ALL = dict(rusty_sword=rusty_sword, shield=shield, hand_crossbow=hand_crossbow, throwing_knives=throwing_knives,
           crossbow_bolt=crossbow_bolt, throwing_knife=throwing_knife)

def worn(im):
    """Duller, browner copy for the 'Worn' starter variant."""
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a:
                grey = (r + g + b) // 3
                px[x, y] = (int(grey * 0.55 + r * 0.25 + 22), int(grey * 0.55 + g * 0.2 + 12), int(grey * 0.5 + b * 0.15), a)
    return out


def crossbow_extras(im):
    """Playtest 2: the same crossbow is also the inventory icon and the in-hand sprite (32x32, pointing up,
    grip/butt at (16,24)), so all crossbow images match. Worn variant = duller copy."""
    icons = os.path.join(ROOT, "assets/sprites/icons/weapons")
    held_dir = os.path.join(ROOT, "assets/sprites/weapons_held")
    im.save(os.path.join(icons, "hand_crossbow.png"))
    worn(im).save(os.path.join(icons, "worn_hand_crossbow.png"))
    for name, src in (("hand_crossbow", im), ("worn_hand_crossbow", worn(im)), ("kinds/crossbow", im)):
        held = Image.new("RGBA", (32, 32))
        held.alpha_composite(src.transpose(Image.Transpose.ROTATE_90), (8, 10))
        held.save(os.path.join(held_dir, name + ".png"))


if __name__ == "__main__":
    for k in (sys.argv[1:] or ALL):
        im = ALL[k]()
        im.save(os.path.join(DIR, k + ".png"))
        if k == "hand_crossbow":
            crossbow_extras(im)
        print("weapon %-16s %dx%d" % (k, *im.size))
