#!/usr/bin/env python3
"""Hazard sprites (assets/sprites/hazards/), drawn in code so they can be regenerated or replaced.

Usage (from relic-keep/):  python3 tools/gen_hazards.py [ids...]
Then: godot --headless --path . --import

Sizes match the old placeholders exactly (scenes scale/tile them):
    ice_floor 16x8 and gear_platform 16x8 tile horizontally (texture_repeat) -> left/right edges match.
    fire_vent_column 16x32 and pendulum_rod 4x32 are stretched vertically -> no detail that would smear.
    pendulum_blade 16x16 is shown rotated 45 deg -> round saw blade (looks right at any angle).
Not generated here (already fine): fire_pillar, ice_spike.
Replace art: drop a hand-painted PNG at the same path (same size) and leave that id out when re-running.
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "assets/sprites/hazards")


def rgb(h, a=255):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


OUT = rgb("0c0a14")
ICE_L, ICE, ICE_D = rgb("eefaff"), rgb("9cd6f0"), rgb("5a8ab4")
STONE_L, STONE, STONE_D = rgb("8a8478"), rgb("5e5a52"), rgb("3a3732")
STEEL_L, STEEL, STEEL_D = rgb("e6eaf2"), rgb("a0a8b8"), rgb("5a6278")
IRON, IRON_D = rgb("4a4c5a"), rgb("2c2d38")
BRASS_L, BRASS, BRASS_D = rgb("f2d27a"), rgb("c0903a"), rgb("7a5424")
FIRE = [rgb("fff2b0"), rgb("ffc850"), rgb("ff7a28"), rgb("c8321e")]
TOX_L, TOX, TOX_D = rgb("d2ff5a"), rgb("78c832"), rgb("3a6a1c")


def shade_outline(img, outline=True, light=28, dark=0.75):
    """Upper-left light, lower-right shade, closed 1 px outline (on transparent pixels only)."""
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
                px[x, y] = tuple(min(255, v + light) for v in c[:3]) + (c[3],)
            elif not op(x, y + 1) or not op(x + 1, y):
                px[x, y] = tuple(int(v * dark) for v in c[:3]) + (c[3],)
    if outline:
        s2 = img.copy().load()
        for y in range(H):
            for x in range(W):
                if s2[x, y][3] == 0 and any(op(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    px[x, y] = OUT
    return img


def icicle(w=8, h=16):
    """Hangs from the top row, tip at the bottom."""
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h - 1):
        half = (w / 2 - 1) * (1 - y / (h - 1)) + 0.5
        for x in range(w):
            dx = x + 0.5 - w / 2
            if abs(dx) <= half:
                px[x, y] = ICE_L if dx < -half + 1.2 else (ICE_D if dx > half - 1.2 else ICE)
    return shade_outline(img)


def crumbling_platform():
    img = Image.new("RGBA", (16, 8))
    d = ImageDraw.Draw(img)
    d.rectangle((1, 1, 14, 5), fill=STONE)
    d.line((1, 1, 14, 1), fill=STONE_L)
    d.line((1, 5, 14, 5), fill=STONE_D)
    for (x0, y0, x1, y1) in ((5, 1, 6, 4), (6, 4, 8, 5), (11, 2, 10, 5)):  # cracks
        d.line((x0, y0, x1, y1), fill=STONE_D)
    img.putpixel((3, 6), STONE_D)  # falling grit
    img.putpixel((12, 6), STONE_D)
    return shade_outline(img)


def falling_rock():
    img = Image.new("RGBA", (8, 8))
    d = ImageDraw.Draw(img)
    d.polygon([(1, 3), (3, 1), (6, 2), (6, 5), (4, 6), (1, 5)], fill=STONE)
    img.putpixel((3, 3), STONE_D)
    img.putpixel((4, 4), STONE_D)
    return shade_outline(img)


def fire_vent():
    img = Image.new("RGBA", (16, 4))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 15, 3), fill=IRON)
    d.line((0, 0, 15, 0), fill=OUT)
    for x in range(2, 15, 3):
        d.line((x, 1, x, 2), fill=FIRE[2])  # glowing slots
        img.putpixel((x, 1), FIRE[1])
    d.line((0, 3, 15, 3), fill=IRON_D)
    return img


def flame_column(w, h, wavy=False, seed=1):
    """Vertical flame: white-hot core, orange body, red ragged edges. Stretch-safe (bands run vertically)."""
    img = Image.new("RGBA", (w, h))
    px = img.load()
    rnd = random.Random(seed)
    for y in range(h):
        wob = math.sin(y * 0.6) * (1.5 if wavy else 0.8)
        half = (w / 2 - 1) * (0.75 + 0.25 * math.sin(y * 0.35 + 1)) + (rnd.random() - 0.5)
        if wavy:
            half *= 0.55 + 0.45 * (y / h)  # wave: thin top, wide base
        half *= min(1.0, (y + 1) / 7.0)  # pointed tip
        for x in range(w):
            dx = abs(x + 0.5 - w / 2 - wob)
            if dx > half:
                continue
            t = dx / max(half, 0.1)
            c = FIRE[0] if t < 0.25 else FIRE[1] if t < 0.55 else FIRE[2] if t < 0.85 else FIRE[3]
            a = 255 if t < 0.85 else 200
            px[x, y] = c[:3] + (a,)
    return img


def frost_nova_ring():
    img = Image.new("RGBA", (64, 64))
    px = img.load()
    for y in range(64):
        for x in range(64):
            r = math.hypot(x - 31.5, y - 31.5)
            if r > 31:
                continue
            if r > 28.5:
                px[x, y] = ICE_L
            elif r > 26.5:
                px[x, y] = ICE[:3] + (220,)
            else:  # faint inner fill with radial frost streaks
                ang = math.atan2(y - 31.5, x - 31.5)
                streak = abs(math.sin(ang * 4 + r * 0.15)) > 0.97 and r > 16
                px[x, y] = (ICE_L[:3] + (110,)) if streak else (ICE[:3] + (int(15 + r * 1.6),))
    return img


def gear_cog():
    img = Image.new("RGBA", (16, 16))
    px = img.load()
    for y in range(16):
        for x in range(16):
            r = math.hypot(x - 7.5, y - 7.5)
            ang = math.atan2(y - 7.5, x - 7.5)
            tooth = math.cos(ang * 8) > 0.3
            if r <= 5.2 or (r <= 7 and tooth):
                px[x, y] = BRASS if r > 2.2 else (0, 0, 0, 0)
                if 2.2 < r <= 3.2:
                    px[x, y] = BRASS_D
    return shade_outline(img)


def gear_platform():
    """Tiles in x: identical left/right columns."""
    img = Image.new("RGBA", (16, 8))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 15, 5), fill=BRASS)
    d.line((0, 0, 15, 0), fill=OUT)
    d.line((0, 1, 15, 1), fill=BRASS_L)
    d.line((0, 4, 15, 4), fill=BRASS_D)
    d.line((0, 5, 15, 5), fill=OUT)
    for x in (3, 11):  # rivets
        img.putpixel((x, 2), BRASS_L)
        img.putpixel((x, 3), BRASS_D)
    for x in range(0, 16, 2):  # teeth under the plate
        img.putpixel((x, 6), BRASS_D)
    return img


def ice_floor():
    """Tiles in x (3 copies): sheet of ice with diagonal glints."""
    img = Image.new("RGBA", (16, 8))
    px = img.load()
    for y in range(8):
        for x in range(16):
            if y == 0:
                px[x, y] = ICE_L
            elif y >= 6:
                px[x, y] = ICE_D
            else:
                px[x, y] = ICE if (x + y) % 8 not in (0, 1) else ICE_L
    px[0, 7], px[15, 7] = ICE_D, ICE_D
    return img


def ice_patch():
    img = Image.new("RGBA", (32, 8))
    d = ImageDraw.Draw(img)
    d.ellipse((1, 3, 30, 10), fill=ICE[:3] + (230,))
    d.line((5, 4, 26, 4), fill=ICE_L)
    for x in (8, 17, 24):
        d.line((x, 5, x + 2, 6), fill=ICE_L)
    return img


def pendulum_blade():
    """Round saw blade: reads the same at any rotation."""
    img = Image.new("RGBA", (16, 16))
    px = img.load()
    for y in range(16):
        for x in range(16):
            r = math.hypot(x - 7.5, y - 7.5)
            ang = math.atan2(y - 7.5, x - 7.5)
            saw = (ang * 10 / (2 * math.pi)) % 1.0
            if r <= 6.0 + (1.2 if saw < 0.5 else 0):
                px[x, y] = STEEL_L if r > 5.5 else (STEEL if r > 2.0 else IRON)
                if 3.5 < r < 4.5:
                    px[x, y] = STEEL_D
    return shade_outline(img)


def pendulum_mount():
    img = Image.new("RGBA", (16, 8))
    d = ImageDraw.Draw(img)
    d.rectangle((2, 0, 13, 3), fill=IRON)
    d.polygon([(5, 3), (10, 3), (8, 6), (7, 6)], fill=IRON)
    img.putpixel((7, 5), STEEL)  # pivot bolt
    img.putpixel((4, 1), STEEL)
    img.putpixel((11, 1), STEEL)
    return shade_outline(img)


def pendulum_rod():
    img = Image.new("RGBA", (4, 32))
    for y in range(32):
        img.putpixel((0, y), OUT)
        img.putpixel((1, y), STEEL)
        img.putpixel((2, y), IRON)
        img.putpixel((3, y), OUT)
    return img


def poison_pool():
    img = Image.new("RGBA", (32, 8))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 2, 31, 12), fill=TOX_D)
    d.ellipse((2, 3, 29, 10), fill=TOX)
    d.line((6, 3, 24, 3), fill=TOX_L)
    for (x, y) in ((8, 5), (19, 4), (25, 6)):  # bubbles
        d.ellipse((x, y, x + 2, y + 2), outline=TOX_L)
    return img


def sapper_bomb():
    img = Image.new("RGBA", (8, 8))
    d = ImageDraw.Draw(img)
    d.ellipse((1, 2, 6, 7), fill=IRON)
    img.putpixel((2, 3), STEEL)
    img.putpixel((5, 1), BRASS)  # fuse
    img.putpixel((6, 0), FIRE[1])
    img = shade_outline(img)
    img.putpixel((6, 0), FIRE[0])  # spark stays bright
    return img


def spike_slot():
    img = Image.new("RGBA", (16, 4))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 15, 3), fill=IRON_D)
    d.line((0, 0, 15, 0), fill=IRON)
    for x in (2, 6, 10, 14):
        d.line((x - 1, 1, x, 1), fill=OUT)  # holes the spikes come out of
    return img


def spike_trap():
    img = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(img)
    for x in (2, 6, 10, 14):
        d.polygon([(x - 2, 15), (x, 4), (x + 1, 15)], fill=STEEL)
        d.line((x - 1, 14, x, 5), fill=STEEL_L)
        img.putpixel((x, 4), STEEL_L)
    return shade_outline(img)


ALL = {
    "ceiling_icicle": lambda: icicle(), "icicle": lambda: icicle(), "crumbling_platform": crumbling_platform,
    "falling_rock": falling_rock, "fire_vent": fire_vent, "fire_vent_column": lambda: flame_column(16, 32, seed=3),
    "fire_wave": lambda: flame_column(16, 32, wavy=True, seed=7), "frost_nova_ring": frost_nova_ring,
    "gear_cog": gear_cog, "gear_platform": gear_platform, "ice_floor": ice_floor, "ice_patch": ice_patch,
    "pendulum_blade": pendulum_blade, "pendulum_mount": pendulum_mount, "pendulum_rod": pendulum_rod,
    "poison_pool": poison_pool, "sapper_bomb": sapper_bomb, "spike_slot": spike_slot, "spike_trap": spike_trap,
}

if __name__ == "__main__":
    for k in (sys.argv[1:] or ALL):
        path = os.path.join(DIR, k + ".png")
        old = Image.open(path).size if os.path.exists(path) else None
        im = ALL[k]()
        assert old is None or old == im.size, "%s: size changed %s -> %s" % (k, old, im.size)
        im.save(path)
        print("hazard %-20s %dx%d" % (k, *im.size))
