#!/usr/bin/env python3
"""R7 region tilesets + parallax backgrounds generator.

Usage (from relic-keep/):
    python3 tools/gen_tilesets.py                 # all 9 regions
    python3 tools/gen_tilesets.py ossuary ...     # only these region ids
    python3 tools/gen_tilesets.py hub tutorial    # R12: hub + tutorial look (EXTRA, no region file)
Then: godot --headless --path . --import

Per region id (see docs/ASSETS.md "R7"):
    assets/sprites/tiles/<id>.png                128x64 tile sheet (8x4 tiles of 16x16), SAME layout for all
    assets/tiles/regions/<id>.tres               render-only TileSet (no physics) -> RegionData.tileset
    assets/sprites/backgrounds/<id>_far.png      512x256 far silhouettes (fades to transparent at the top)
    assets/sprites/backgrounds/<id>_mid.png      512x256 mid structures (tiles in x AND y)
    assets/sprites/backgrounds/<id>_fog.png      512x256 god rays + ground fog (alpha)
    scenes/backgrounds/<id>.tscn                 3x Parallax2D -> RegionData.background_scene
    data/regions/<id>.tres                       gets `tileset` + `background_scene` (only if missing)

Sheet layout (x, y) in tiles:
    rows 0-1  solid tile by open-side mask m = y*8 + x, bits N=1 E=2 S=4 W=8 (bit set = air on that side)
    row 2     0 inner NE, 1 inner SE, 2 inner SW, 3 inner NW (diagonal air), 4-6 fill variants, 7 deep fill
    row 3     0 platform left, 1 mid, 2 right, 3 single, 4 ledge, 5 ground deco A, 6 ground deco B, 7 hanging deco
Collision never lives here: the room's logical TileMapLayer (assets/tiles/tileset.tres) keeps it.
Hand-painted sheet: same path + layout, then stop re-generating that id.
"""
import math
import os
import random
import re
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_sprites import PAL, rgb, mix, darker, lighter  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = 16
BG_W, BG_H = 512, 256
TRANSP = (0, 0, 0, 0)

# fill: brick|rock|bone|ice  top: decoration on exposed top edges  plat: platform material
# deco: (ground A, ground B, hanging)  far: skyline kind  mid: structure kind
REGIONS = {
    "prison_depths": dict(pal="prison", fill="brick", top="moss", plat="wood", deco=("tuft", "grass", "chain"),
                          far="towers", mid="bars", dc=("2e4a2c", "4a6e38", "7a9c52")),
    "ossuary": dict(pal="ossuary", fill="bone", top="bones", plat="bone", deco=("skull", "bones", "web"),
                    far="domes", mid="skullwall", dc=("6a6050", "a89c80", "ddd2b4"), dark=0.35),
    "sunken_catacombs": dict(pal="catacombs", fill="rock", top="algae", plat="stone", deco=("mushroom", "grass", "roots"),
                             far="arches", mid="columns", dc=("1e3c34", "34604c", "5ab08a")),
    "cursed_cathedral": dict(pal="cathedral", fill="brick", top="trim", plat="stone", deco=("candle", "cross", "banner"),
                             far="spires", mid="windows", dc=("4a1020", "7a2038", "b4a078")),
    "toxic_sewers": dict(pal="sewers", fill="brick", top="slime", plat="wood", deco=("puddle", "grass", "drips"),
                         far="pipes", mid="pipes", dc=("3a5a1c", "6a9a28", "b4e646")),
    "collapsing_mine": dict(pal="mine", fill="rock", top="rubble", plat="wood", deco=("rocks", "crystal", "roots"),
                            far="crags", mid="timbers", dc=("3a2a1c", "6e5038", "a07c58")),
    "frozen_ramparts": dict(pal="frost", fill="ice", top="frost", plat="ice", deco=("drift", "crystal", "icicles"),
                            far="mountains", mid="ramparts", dc=("7896be", "b4d2f0", "eef8ff"), dark=0.2),
    "throne_of_ash": dict(pal="ash", fill="rock", top="ash", plat="iron", deco=("embers", "twig", "drips"),
                          far="volcano", mid="ruins", dc=("3a3034", "6a6068", "ff7828")),
    "clock_tower": dict(pal="clock", fill="brick", top="brass", plat="brass", deco=("cog", "bolts", "chain"),
                        far="clockface", mid="gears", dc=("5a3c1c", "a0742e", "e6c078"), dark=0.4),
}

# R12: non-region scenes (hub, tutorial). Same sheet layout; no data/regions file, so the clear colour
# (= the scene's `background` export) lives here. Used via Hub/Tutorial `tileset` + `background_scene` exports.
EXTRA = {
    "hub": dict(pal="hub", fill="brick", top="moss", plat="wood", deco=("candle", "grass", "banner"),
                far="towers", mid="windows", dc=("4a3a2a", "7a6040", "ffc878"), clear="120f19"),
    "tutorial": dict(pal="hub", fill="rock", top="rubble", plat="wood", deco=("rocks", "tuft", "roots"),
                     far="crags", mid="timbers", dc=("3a2e22", "6a5640", "a08068"), clear="120f19", dark=0.15),
}
STYLES = {**REGIONS, **EXTRA}

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def dith(x, y, t):
    """Ordered dither: True if this pixel takes the second colour at blend t (0..1)."""
    return (BAYER[y % 4][x % 4] + 0.5) / 16.0 < t


def clear_color(rid):
    if rid in EXTRA:
        return rgb(EXTRA[rid]["clear"])[:3] + (255,)
    path = os.path.join(ROOT, "data/regions/%s.tres" % rid)
    m = re.search(r"clear_color = Color\(([^)]*)\)", open(path).read())
    r, g, b = [float(v) for v in m.group(1).split(",")[:3]]
    return (int(r * 255), int(g * 255), int(b * 255), 255)


class Mat:
    """Terrain colours of one region (darker than the characters so enemies stay readable)."""

    def __init__(self, rid):
        st = STYLES[rid]
        p = PAL[st["pal"]]
        dk = st.get("dark", 0.0)  # extra darkening for bright palettes
        p = {k: mix(v, p["out"], dk) if k in ("base", "shade", "light", "wood") else v for k, v in p.items()}
        self.p = p
        self.st = st
        self.out = p["out"]
        self.fill = mix(p["shade"], p["out"], 0.5)
        self.fill_d = mix(p["shade"], p["out"], 0.72)
        self.fill_l = mix(p["base"], p["out"], 0.5)
        self.face = mix(p["base"], p["out"], 0.3)
        self.hi = mix(p["light"], p["base"], 0.45)
        self.rim = mix(p["rim"], self.hi, 0.35)
        self.deep = mix(p["shade"], p["out"], 0.82)
        self.dc = [rgb(c) for c in st["dc"]]


# ------------------------------------------------------------------ tiles

def fill_pattern(m, kind, rng, variant):
    """16x16 grid of colours for the solid interior."""
    g = [[m.fill] * T for _ in range(T)]
    if kind in ("brick", "ice"):
        bh = 4 if kind == "brick" else 8
        bw = 8
        for y in range(T):
            row = y // bh
            off = (bw // 2) if row % 2 else 0
            for x in range(T):
                bx = (x + off) // bw
                tone = (row * 7 + bx * 3 + variant * 5) % 4
                c = [m.fill, mix(m.fill, m.fill_l, 0.35), mix(m.fill, m.fill_d, 0.3), m.fill][tone]
                if y % bh == bh - 1 or (x + off) % bw == bw - 1:
                    c = m.fill_d
                elif y % bh == 0 and kind == "brick":
                    c = mix(c, m.fill_l, 0.4)
                elif (x + off) % bw == 0:  # polish: bevel, lit left face of each brick
                    c = mix(c, m.fill_l, 0.25)
                elif y % bh == bh - 2 or (x + off) % bw == bw - 2:  # polish: shadow above/left of the mortar
                    c = mix(c, m.fill_d, 0.3)
                elif kind == "brick" and BAYER[y % 4][x % 4] == (row * 5 + bx * 3) % 16:  # polish: grit speckle
                    c = mix(c, m.fill_d if (x + y) % 2 else m.fill_l, 0.45)
                g[y][x] = c
        if kind == "brick" and variant in (1, 3):  # polish: one chipped brick corner
            cy = (rng.randrange(T // bh)) * bh
            cx = rng.randrange(0, T - 2)
            for dx, dy in ((0, 0), (1, 0), (0, 1)):
                g[cy + dy][cx + dx] = m.fill_d
        if kind == "ice":
            for i in range(3):
                sx = rng.randrange(T)
                for k in range(5):
                    xx, yy = (sx + k) % T, (2 + i * 5 + k) % T
                    g[yy][xx] = mix(g[yy][xx], m.hi, 0.35)
    else:  # rock / bone: polish: smooth tileable value noise in 3 dithered tones (was white noise)
        L = 4  # lattice cells per tile (wraps, so tiles stay seamless)
        lat = [[rng.random() for _ in range(L)] for _ in range(L)]
        cs = T // L
        for y in range(T):
            for x in range(T):
                gx, gy = x / cs, y / cs
                x0, y0 = int(gx) % L, int(gy) % L
                x1, y1 = (x0 + 1) % L, (y0 + 1) % L
                fx, fy = gx - int(gx), gy - int(gy)
                fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
                v = (lat[y0][x0] * (1 - fx) + lat[y0][x1] * fx) * (1 - fy) + (lat[y1][x0] * (1 - fx) + lat[y1][x1] * fx) * fy
                if v > 0.62:
                    c = mix(m.fill, m.fill_l, 0.35 if dith(x, y, (v - 0.62) * 4) else 0.2)
                elif v < 0.38:
                    c = mix(m.fill, m.fill_d, 0.45 if dith(x, y, (0.38 - v) * 4) else 0.2)
                else:
                    c = m.fill
                g[y][x] = c
        for _ in range(4):  # pebbles
            cx, cy = rng.randrange(1, T - 2), rng.randrange(1, T - 2)
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                g[cy + dy][cx + dx] = mix(m.fill, m.fill_l, 0.5)
            g[cy + 2][cx] = m.fill_d
            g[cy + 2][cx + 1] = m.fill_d
        if kind == "bone":
            for _ in range(2):
                cx, cy = rng.randrange(2, T - 6), rng.randrange(2, T - 3)
                bone = mix(m.dc[1], m.fill, 0.45)
                for k in range(4):
                    g[cy][cx + k] = bone
                for dx in (-1, 4):
                    g[cy - 1][cx + dx] = bone
                    g[cy + 1][cx + dx] = bone
    if variant == 2:  # cracked
        x, y = rng.randrange(3, 12), 0
        while y < T:
            g[y][x] = m.fill_d
            y += 1
            x = max(0, min(T - 1, x + rng.choice((-1, 0, 0, 1))))
    if variant == 3:  # embedded detail (glyph / rivet / fossil)
        cx, cy = rng.randrange(4, 10), rng.randrange(4, 10)
        acc = mix(m.p["rim"], m.fill, 0.65)
        for dx, dy in ((0, 0), (1, 1), (2, 0), (1, -1), (1, 0)):
            g[cy + dy][cx + dx] = acc
    return g


def draw_solid(m, mask, rng, variant=0, inner=None, deep=False):
    """One solid tile. mask bits N1 E2 S4 W8 = that side borders air. inner = 'NE'|'SE'|'SW'|'NW'."""
    img = Image.new("RGBA", (T, T), TRANSP)
    g = fill_pattern(m, m.st["fill"], rng, variant)
    n, e, s, w = bool(mask & 1), bool(mask & 2), bool(mask & 4), bool(mask & 8)
    for y in range(T):
        for x in range(T):
            c = g[y][x]
            if deep:
                c = mix(c, m.deep, 0.6)
            dn = y if n else 99
            ds = T - 1 - y if s else 99
            dw = x if w else 99
            de = T - 1 - x if e else 99
            d = min(dn, ds, dw, de)
            # rounded outer corners
            corner = None
            if n and w and x + y < 3:
                corner = x + y
            if n and e and (T - 1 - x) + y < 3:
                corner = (T - 1 - x) + y
            if s and w and x + (T - 1 - y) < 3:
                corner = x + (T - 1 - y)
            if s and e and (T - 1 - x) + (T - 1 - y) < 3:
                corner = (T - 1 - x) + (T - 1 - y)
            if corner is not None and corner < 2:
                continue
            if d == 0 or corner == 2:
                c = m.out
            elif d == 1:
                if d == dn:
                    c = m.rim if (x + y) % 5 else m.hi
                elif d == ds:
                    c = mix(m.out, m.fill_d, 0.5)
                else:
                    c = m.face
            elif d == 2:
                c = mix(c, m.hi if d == dn else (m.out if d == ds else m.face), 0.45)
            elif d <= 4:
                c = mix(c, m.face if d != ds else m.out, 0.18)
            img.putpixel((x, y), c)
    if inner:
        cx = T - 1 if "E" in inner else 0
        cy = 0 if "N" in inner else T - 1
        for y in range(T):
            for x in range(T):
                dd = abs(x - cx) + abs(y - cy)
                if dd == 0:
                    img.putpixel((x, y), m.out)
                elif dd == 1:
                    img.putpixel((x, y), m.rim if "N" in inner else m.face)
                elif dd == 2:
                    img.putpixel((x, y), mix(img.getpixel((x, y)), m.face, 0.5))
    if n:
        top_deco(img, m, mask, rng)
    return img


def top_deco(img, m, mask, rng):
    """Region decoration on an exposed top edge (inside the tile, rows 0-4)."""
    kind = m.st["top"]
    d0, d1, d2 = m.dc
    x0 = 2 if mask & 8 else 0
    x1 = T - 2 if mask & 2 else T
    px = img.putpixel
    for x in range(x0, x1):
        r = rng.random()
        if kind in ("moss", "algae", "slime"):
            h = 1 + (r > 0.35) + (r > 0.8)
            for y in range(h + 1):
                px((x, y), d1 if y < h - 1 else (d0 if y == h else d1))
            px((x, 0), d2 if r > 0.5 else d1)
            if kind != "moss" and r > 0.88 and x1 - x0 > 4:  # drip
                for y in range(h, h + 3):
                    px((x, y), d1 if y < h + 2 else d2)
        elif kind == "frost":
            h = 2 + (r > 0.5)
            for y in range(h):
                px((x, y), d2 if y == 0 else d1)
            px((x, h), d0)
            if r > 0.85:
                px((x, h + 1), d1)
                px((x, h + 2), d2)
        elif kind == "ash":
            h = 1 + (r > 0.6)
            for y in range(h):
                px((x, y), d1 if y == 0 else d0)
            if r > 0.9:
                px((x, 0), d2)
                px((x, 1), mix(d2, d0, 0.5))
        elif kind == "brass":
            px((x, 0), m.out)
            px((x, 1), d2)
            px((x, 2), d1)
            px((x, 3), d0)
            if x % 6 == 3:
                px((x, 2), lighter(d2, 0.4))
        elif kind == "trim":
            px((x, 1), d1)
            px((x, 2), d0)
            if x % 4 == 1:
                px((x, 1), d2)
        elif kind in ("bones", "rubble"):
            if r > 0.6:
                px((x, 0), d2 if kind == "bones" else d1)
                px((x, 1), d1 if kind == "bones" else d0)


def draw_platform(m, part):
    """part: 0 left, 1 mid, 2 right, 3 single. Plank in rows 0-4 (collision is the top 6 px)."""
    img = Image.new("RGBA", (T, T), TRANSP)
    p = m.p
    kind = m.st["plat"]
    base = {"wood": p["wood"], "bone": m.dc[2], "stone": m.face, "ice": m.dc[1], "iron": p["metal_d"],
            "brass": m.dc[1]}[kind]
    base = mix(base, m.out, 0.25)
    lt, dk = mix(base, p["light"], 0.3), mix(base, m.out, 0.45)
    xa = 1 if part in (0, 3) else 0
    xb = T - 2 if part in (2, 3) else T - 1
    for x in range(xa, xb + 1):
        for y in range(5):
            c = base
            if y == 0 or y == 4 or x == xa and part in (0, 3) or x == xb and part in (2, 3):
                c = m.out
            elif y == 1:
                c = lt
            elif y == 3:
                c = dk
            elif kind == "wood" and (x * 7) % 11 == 0:
                c = dk
            elif kind == "wood" and y == 2 and dith(x, y, 0.3):  # polish: grain streak
                c = mix(base, dk, 0.5)
            if kind == "wood" and x % 8 == 7 and 1 <= y <= 3 and x != xb:  # polish: plank seam
                c = dk
            if kind == "wood" and x % 8 == 1 and y == 2 and x != xa:  # polish: nail
                c = mix(p["metal"], m.out, 0.2)
            if kind == "stone" and 1 <= y <= 3 and x % 8 == 7 and x != xb:  # polish: slab joint
                c = dk
            img.putpixel((x, y), c)
        if kind in ("iron", "brass") and x % 5 == 2:
            img.putpixel((x, 2), lighter(base, 0.4))
    for side, sx in ((0, 3), (2, T - 4)):  # brackets under the ends
        if part == side or part == 3:
            if part == 3:
                sx = 3 if side == 0 else T - 4
            for y in range(5, 9):
                img.putpixel((sx, y), dk if y < 8 else m.out)
    return img


def draw_ledge(m):
    img = Image.new("RGBA", (T, T), TRANSP)
    met = mix(m.p["metal_d"], m.out, 0.2)
    for x in range(T):
        img.putpixel((x, 0), m.out)
        img.putpixel((x, 1), mix(met, m.p["metal"], 0.4))
        img.putpixel((x, 4), met)
        img.putpixel((x, 5), m.out)
        if x % 4 == 1:
            for y in (2, 3):
                img.putpixel((x, y), met)
    return img


def draw_deco(m, kind, rng):
    """Decoration tile drawn into an AIR cell (ground deco sits on the bottom, hanging deco on the top)."""
    img = Image.new("RGBA", (T, T), TRANSP)
    d = ImageDraw.Draw(img)
    d0, d1, d2 = m.dc
    out, glow, rim = m.out, m.p["glow"], m.p["rim"]
    B = T - 1
    if kind in ("tuft", "grass"):
        n = 4 if kind == "tuft" else 7
        for i in range(n):
            x = 2 + i * (11 // max(1, n - 1)) + rng.randrange(0, 2)
            h = rng.randrange(2, 5 if kind == "tuft" else 8)
            lean = rng.choice((-1, 0, 1))
            for k in range(h):
                xx = min(B, max(0, x + (lean if k > h // 2 else 0)))
                img.putpixel((xx, B - k), d2 if k == h - 1 else (d1 if k > 0 else d0))
    elif kind == "skull":
        d.rectangle((5, 10, 10, 14), fill=d1, outline=out)
        d.rectangle((6, 9, 9, 9), fill=d2)
        img.putpixel((6, 12), out)
        img.putpixel((9, 12), out)
        img.putpixel((7, 11), glow)
    elif kind == "bones":
        for (x0, y0, x1, y1) in ((2, 14, 9, 11), (6, 15, 13, 13), (4, 13, 12, 15)):
            d.line((x0, y0, x1, y1), fill=d2)
        d.point([(2, 14), (13, 13), (9, 11)], fill=d1)
    elif kind == "mushroom":
        for x in (4, 10):
            d.line((x + 1, 11, x + 1, B), fill=d2)
            d.rectangle((x - 1, 9, x + 3, 11), fill=d1, outline=out)
            img.putpixel((x + 1, 9), glow)
    elif kind == "candle":
        d.rectangle((7, 10, 9, B), fill=d2, outline=out)
        d.line((8, 7, 8, 9), fill=glow)
        img.putpixel((8, 6), (255, 240, 200, 255))
    elif kind == "cross":
        d.rectangle((7, 6, 8, B), fill=d1, outline=out)
        d.rectangle((4, 8, 11, 9), fill=d1, outline=out)
        d.rectangle((3, 14, 12, B), fill=mix(d0, out, 0.3))
    elif kind == "puddle":
        d.rectangle((2, 14, 13, B), fill=d1)
        d.line((3, 14, 12, 14), fill=d2)
        d.rectangle((6, 12, 7, 13), outline=d2)
        img.putpixel((11, 12), d2)
    elif kind == "rocks":
        d.rectangle((2, 12, 7, B), fill=d1, outline=out)
        d.rectangle((8, 13, 13, B), fill=d0, outline=out)
        d.rectangle((5, 10, 9, 13), fill=d2, outline=out)
    elif kind == "crystal":
        for (x, h) in ((5, 7), (9, 10), (12, 5)):
            d.polygon([(x - 1, B), (x, B - h), (x + 1, B)], fill=rim if m.st["pal"] != "frost" else d2, outline=out)
            img.putpixel((x, B - h + 2), glow)
    elif kind == "drift":
        d.ellipse((1, 11, 14, 20), fill=d2, outline=d1)
    elif kind == "embers":
        d.rectangle((2, 13, 13, B), fill=d0)
        for x in range(3, 13, 3):
            img.putpixel((x, 13 + x % 2), d2)
            img.putpixel((x + 1, 12), glow)
    elif kind == "twig":
        d.line((7, B, 7, 6), fill=d1)
        d.line((7, 9, 11, 5), fill=d1)
        d.line((7, 11, 3, 8), fill=d1)
    elif kind == "cog":
        d.ellipse((4, 8, 11, B), fill=d1, outline=out)
        d.ellipse((6, 10, 9, 13), fill=d0)
        for (x, y) in ((7, 7), (3, 11), (12, 11)):
            img.putpixel((x, y), d1)
    elif kind == "bolts":
        for x in (3, 8, 12):
            d.rectangle((x, 13, x + 1, B), fill=d2, outline=out)
    elif kind == "chain":
        for y in range(0, 13, 3):
            d.rectangle((7, y, 8, y + 2), outline=mix(m.p["metal_d"], out, 0.35))
    elif kind == "web":
        d.line((0, 0, 9, 9), fill=mix(d2, out, 0.5))
        d.line((0, 0, 15, 4), fill=mix(d2, out, 0.6))
        d.line((0, 0, 3, 14), fill=mix(d2, out, 0.6))
        d.line((7, 2, 2, 8), fill=mix(d2, out, 0.55))
    elif kind == "roots":
        for x0 in (3, 9, 12):
            x, y = x0, 0
            for _ in range(rng.randrange(6, 13)):
                img.putpixel((x, y), d1 if y < 6 else d0)
                y += 1
                x = max(0, min(B, x + rng.choice((-1, 0, 0, 0, 1))))
    elif kind == "banner":
        d.rectangle((4, 0, 11, 10), fill=d1, outline=out)
        d.polygon([(4, 10), (7, 13), (11, 10)], fill=d1)
        d.line((5, 1, 10, 1), fill=d2)
        img.putpixel((7, 5), d2)
    elif kind == "drips":
        for x in (3, 8, 12):
            h = rng.randrange(3, 8)
            d.line((x, 0, x, h), fill=d1)
            img.putpixel((x, h + 1), d2)
    elif kind == "icicles":
        for x in (2, 6, 10, 13):
            h = rng.randrange(4, 10)
            d.polygon([(x - 1, 0), (x + 1, 0), (x, h)], fill=d1)
            img.putpixel((x, 1), d2)
    return img


DECO_SOLID = {"skull", "bones", "mushroom", "candle", "cross", "rocks", "crystal", "cog", "bolts", "twig", "drift"}


def polish_deco(img, m, kind):
    """Polish: solid deco props get light from the upper-left, a shadow side and a closed dark outline,
    so they read like the characters. Thin/soft decos (grass, chains, webs, drips, roots) stay as drawn."""
    if kind not in DECO_SOLID:
        return img
    src = img.copy()
    sp, px = src.load(), img.load()
    op = lambda x, y: 0 <= x < T and 0 <= y < T and sp[x, y][3] > 0
    for y in range(T):
        for x in range(T):
            c = sp[x, y]
            if c[3] == 0:
                if any(op(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) and y < T - 1:
                    px[x, y] = m.out
                continue
            if c[:3] == m.out[:3] or c[:3] == m.p["glow"][:3]:
                continue
            if not op(x - 1, y) or not op(x, y - 1):
                px[x, y] = mix(c, (255, 255, 255, 255), 0.18)
            elif not op(x + 1, y) or not op(x, y + 1):
                px[x, y] = darker(c, 0.25)
    return img


def make_sheet(rid):
    m = Mat(rid)
    rng = random.Random(rid)
    sheet = Image.new("RGBA", (T * 8, T * 4), TRANSP)
    for mask in range(16):
        sheet.paste(draw_solid(m, mask, random.Random("%s%d" % (rid, mask))), ((mask % 8) * T, (mask // 8) * T))
    for i, inner in enumerate(("NE", "SE", "SW", "NW")):
        sheet.paste(draw_solid(m, 0, random.Random(rid), inner=inner), (i * T, 2 * T))
    for v in range(3):
        sheet.paste(draw_solid(m, 0, random.Random("%sv%d" % (rid, v)), variant=v + 1), ((4 + v) * T, 2 * T))
    sheet.paste(draw_solid(m, 0, random.Random(rid), deep=True), (7 * T, 2 * T))
    for part in range(4):
        sheet.paste(draw_platform(m, part), (part * T, 3 * T))
    sheet.paste(draw_ledge(m), (4 * T, 3 * T))
    for i, kind in enumerate(m.st["deco"]):
        sheet.paste(polish_deco(draw_deco(m, kind, rng), m, kind), ((5 + i) * T, 3 * T))
    return sheet


TILESET_TRES = """[gd_resource type="TileSet" format=3]

[ext_resource type="Texture2D" path="res://assets/sprites/tiles/{rid}.png" id="1_tex"]

[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_r7"]
texture = ExtResource("1_tex")
{tiles}

[resource]
sources/0 = SubResource("TileSetAtlasSource_r7")
"""


# ------------------------------------------------------------------ backgrounds

class Canvas:
    """512x256 RGBA image; shapes drawn with wrap so the texture tiles seamlessly."""

    def __init__(self, wrap_y=False):
        self.img = Image.new("RGBA", (BG_W, BG_H), TRANSP)
        self.d = ImageDraw.Draw(self.img)
        self.wrap_y = wrap_y

    def offs(self):
        for dx in (-BG_W, 0, BG_W):
            for dy in ((-BG_H, 0, BG_H) if self.wrap_y else (0,)):
                yield dx, dy

    def rect(self, x0, y0, x1, y1, c):
        for dx, dy in self.offs():
            self.d.rectangle((x0 + dx, y0 + dy, x1 + dx, y1 + dy), fill=c)

    def poly(self, pts, c):
        for dx, dy in self.offs():
            self.d.polygon([(x + dx, y + dy) for x, y in pts], fill=c)

    def ellipse(self, x0, y0, x1, y1, c, outline=None, width=1):
        for dx, dy in self.offs():
            self.d.ellipse((x0 + dx, y0 + dy, x1 + dx, y1 + dy), fill=c, outline=outline, width=width)

    def line(self, pts, c, width=1):
        for dx, dy in self.offs():
            self.d.line([(x + dx, y + dy) for x, y in pts], fill=c, width=width)

    def put(self, x, y, c):
        self.img.putpixel((x % BG_W, y % BG_H), c)


def skyline(cv, rng, kind, col, win, base_y, hmin, hmax, step):
    """Row of silhouettes along the bottom (from base_y down to the bottom edge)."""
    x = 0
    while x < BG_W:
        w = rng.randrange(step // 2, step)
        h = rng.randrange(hmin, hmax)
        top = base_y - h
        if kind == "towers":
            cv.rect(x, top, x + w, BG_H, col)
            for k in range(0, w - 2, 4):  # battlements
                cv.rect(x + k, top - 3, x + k + 1, top, col)
            if win and rng.random() < 0.6:
                cv.rect(x + w // 2, top + 8, x + w // 2 + 1, top + 11, win)
        elif kind == "spires":
            cv.rect(x + 2, top, x + w - 2, BG_H, col)
            cv.poly([(x, top), (x + w // 2, top - h // 2 - 10), (x + w, top)], col)
            if win and rng.random() < 0.5:
                cv.ellipse(x + w // 2 - 3, top + 6, x + w // 2 + 3, top + 12, None, outline=win)
        elif kind == "domes":
            cv.rect(x, top, x + w, BG_H, col)
            cv.ellipse(x - 2, top - w // 2, x + w + 2, top + w // 2, col)
            cv.rect(x + w // 2, top - w // 2 - 6, x + w // 2 + 1, top - w // 2, col)
        elif kind in ("mountains", "crags", "volcano"):
            peak = x + w // 2
            jag = 6 if kind == "crags" else 2
            pts = [(x - w // 2, BG_H), (x - w // 4, top + h // 2 + rng.randrange(-jag, jag + 1))]
            if kind == "volcano":
                pts += [(peak - 6, top), (peak + 6, top)]
            else:
                pts += [(peak, top)]
            pts += [(x + w + w // 4, top + h // 2 + rng.randrange(-jag, jag + 1)), (x + w + w // 2, BG_H)]
            cv.poly(pts, col)
            if kind == "volcano" and win:
                cv.rect(peak - 5, top, peak + 5, top, win)
        elif kind == "arches":
            cv.rect(x, top, x + w, BG_H, col)
            cv.ellipse(x + 4, top + 10, x + w - 4, top + 10 + (w - 8), TRANSP)
            cv.rect(x + 4, top + 10 + (w - 8) // 2, x + w - 4, base_y + 12, TRANSP)
        elif kind == "pipes":
            cv.rect(x, top, x + w, BG_H, col)
            cv.rect(x + w // 2 - 4, top - 30, x + w // 2 + 4, top, col)
            cv.rect(x + w // 2 - 6, top - 32, x + w // 2 + 6, top - 28, col)
        elif kind == "clockface":
            cv.rect(x, top, x + w, BG_H, col)
            cv.poly([(x - 2, top), (x + w // 2, top - 16), (x + w + 2, top)], col)
        x += w + rng.randrange(0, step // 3)


def make_far(rid):
    m = Mat(rid)
    p = m.p
    clear = clear_color(rid)
    rng = random.Random(rid + "far")
    cv = Canvas()
    haze = mix(clear, p["rim"], 0.10)
    haze = mix(haze, p["shade"], 0.25)
    # dithered sky glow: transparent at the top (clear colour shows), haze near the horizon
    for y in range(BG_H):
        t = max(0.0, (y - 40) / 150.0)
        for x in range(BG_W):
            if t >= 1.0 or dith(x, y, t):
                cv.img.putpixel((x, y), mix(clear, haze, min(1.0, t)))
    kind = m.st["far"]
    back = mix(clear, haze, 0.55)
    back = mix(back, p["shade"], 0.12)
    front = mix(clear, p["out"], 0.4)
    win = mix(p["glow"], back, 0.55)
    if kind == "clockface":
        cx, cy, r = 300, 86, 46
        cv.ellipse(cx - r, cy - r, cx + r, cy + r, back)
        cv.ellipse(cx - r + 6, cy - r + 6, cx + r - 6, cy + r - 6, mix(back, win, 0.25), outline=win)
        cv.line([(cx, cy), (cx, cy - 30)], win, 2)
        cv.line([(cx, cy), (cx + 22, cy + 8)], win, 2)
    if kind == "volcano":
        sk = "volcano"
    elif kind in ("pipes", "clockface"):
        sk = "towers"
    else:
        sk = kind
    skyline(cv, rng, sk, back, win, 170, 40, 100, 90)
    front_kind = {"domes": "towers", "arches": "arches", "spires": "spires", "mountains": "towers",
                  "volcano": "crags", "clockface": "clockface", "pipes": "pipes"}.get(kind, sk)
    skyline(cv, rng, front_kind, front, mix(win, front, 0.4) if kind in ("spires", "volcano", "towers") else None,
            215, 20, 60, 70)
    # rim light on the top edge of the front silhouettes
    px = cv.img.load()
    rimc = mix(p["rim"], front, 0.7)
    for x in range(BG_W):
        for y in range(1, BG_H):
            if px[x, y] == front and px[x, y - 1] != front:
                px[x, y] = rimc
                break
    cv.rect(0, 236, BG_W, BG_H, mix(front, p["out"], 0.4))
    return cv.img


def make_mid(rid):
    """Tiles in both directions (scrolls with the camera vertically too)."""
    m = Mat(rid)
    p = m.p
    clear = clear_color(rid)
    rng = random.Random(rid + "mid")
    cv = Canvas(wrap_y=True)
    col = mix(mix(clear, p["shade"], 0.3), p["out"], 0.2)
    dk = mix(col, p["out"], 0.4)
    rimc = mix(p["rim"], col, 0.8)
    kind = m.st["mid"]

    def pillar(x, w, rimmed=True):
        cv.rect(x, 0, x + w, BG_H, col)
        cv.rect(x + w - 2, 0, x + w, BG_H, dk)
        if rimmed:
            cv.rect(x, 0, x, BG_H, rimc)
        for y in range(0, BG_H, 64):
            cv.rect(x - 3, y, x + w + 3, y + 5, col)
            cv.rect(x - 3, y + 5, x + w + 3, y + 5, dk)

    if kind in ("columns", "ruins", "ramparts", "windows", "skullwall", "bars"):
        xs = [30, 190, 330, 450]
        for i, x in enumerate(xs):
            w = rng.randrange(14, 26)
            if kind == "ruins" and i % 2:
                cv.rect(x, 120, x + w, BG_H - 1, col)  # broken pillar (still tiles: base continues)
                cv.poly([(x, 120), (x + w // 2, 108), (x + w, 124)], col)
                continue
            pillar(x, w)
        if kind in ("columns", "windows", "ramparts"):  # arches between pillars
            for a, b in ((30, 190), (330, 450)):
                cv.ellipse(a, 30, b + 20, 130, None, outline=col, width=6)
        if kind == "windows":
            for x in (95, 385):
                cv.rect(x, 140, x + 24, 200, dk)
                cv.ellipse(x, 128, x + 24, 152, dk)
                cv.rect(x + 11, 136, x + 13, 200, mix(p["glow"], dk, 0.6))
                cv.rect(x + 2, 168, x + 22, 169, mix(p["rim"], dk, 0.6))
        if kind == "bars":
            for x0 in (90, 255):
                cv.rect(x0, 60, x0 + 48, 124, dk)
                for k in range(0, 49, 8):
                    cv.rect(x0 + k, 56, x0 + k + 2, 128, col)
                cv.rect(x0 - 2, 56, x0 + 50, 59, col)
                cv.rect(x0 - 2, 124, x0 + 50, 127, col)
        if kind == "skullwall":
            for _ in range(30):
                x, y = rng.randrange(BG_W), rng.randrange(BG_H)
                if 60 < x % 160 < 150:
                    cv.ellipse(x, y, x + 7, y + 6, col)
                    cv.put(x + 2, y + 3, dk)
                    cv.put(x + 5, y + 3, dk)
        if kind == "ramparts":
            for x in range(0, BG_W, 12):
                cv.rect(x, 176, x + 7, 184, col)
            cv.rect(0, 184, BG_W, 196, col)
    elif kind in ("pipes",):
        for x in (60, 250, 400):
            w = rng.randrange(10, 18)
            cv.rect(x, 0, x + w, BG_H, col)
            cv.rect(x + w - 3, 0, x + w, BG_H, dk)
            cv.rect(x, 0, x, BG_H, rimc)
            for y in range(20, BG_H, 80):
                cv.rect(x - 3, y, x + w + 3, y + 4, dk)
        for y in (90, 200):
            cv.rect(0, y, BG_W, y + 9, col)
            cv.rect(0, y + 7, BG_W, y + 9, dk)
            cv.rect(0, y, BG_W, y, rimc)
        # FIX6: outlet stubs under the horizontal pipe with a short, dim trickle attached to them
        # (the old bright 2x22 px slime lines read as green bars floating in mid-air).
        for x in (140, 330):
            cv.rect(x - 2, 99, x + 3, 104, col)
            cv.rect(x + 2, 99, x + 3, 104, dk)
            cv.rect(x - 3, 104, x + 4, 106, dk)
            cv.line([(x, 107), (x, 111)], mix(p["rim"], col, 0.8), 1)
    elif kind == "timbers":
        for x in (40, 210, 380):
            cv.rect(x, 0, x + 10, BG_H, mix(p["wood"], col, 0.6))
            cv.rect(x + 8, 0, x + 10, BG_H, dk)
            cv.rect(x - 30, 60, x + 40, 68, mix(p["wood"], col, 0.6))
            cv.line([(x - 26, 68), (x, 100)], mix(p["wood"], col, 0.6), 3)
            cv.line([(x + 36, 68), (x + 10, 100)], mix(p["wood"], col, 0.6), 3)
        for _ in range(4):
            x = rng.randrange(BG_W)
            cv.line([(x, 0), (x, BG_H)], dk, 1)
    elif kind == "gears":
        for (x, y, r) in ((80, 60, 40), (250, 170, 56), (420, 80, 30), (150, 220, 22)):
            for k in range(12):
                a = k * math.pi / 6
                tx, ty = x + math.cos(a) * (r + 3), y + math.sin(a) * (r + 3)
                cv.rect(int(tx) - 3, int(ty) - 3, int(tx) + 3, int(ty) + 3, col)
            cv.ellipse(x - r, y - r, x + r, y + r, col, outline=rimc)
            cv.ellipse(x - r // 2, y - r // 2, x + r // 2, y + r // 2, dk)
            cv.ellipse(x - 4, y - 4, x + 4, y + 4, col)
        cv.line([(330, 0), (330, BG_H)], dk, 2)  # chain/rod
    # hanging chains everywhere except gears (tile vertically)
    if kind in ("bars", "columns", "ruins", "skullwall", "windows"):
        for x in (130, 300):
            for y in range(0, BG_H, 6):
                cv.rect(x, y, x + 2, y + 3, dk)
    return cv.img


def make_fog(rid):
    m = Mat(rid)
    p = m.p
    rng = random.Random(rid + "fog")
    img = Image.new("RGBA", (BG_W, BG_H), TRANSP)
    px = img.load()
    ray = mix(p["glow"], p["light"], 0.5)
    fog = mix(p["light"], p["shade"], 0.6)
    rays = [(rng.randrange(BG_W), rng.randrange(14, 34)) for _ in range(4)]
    for y in range(BG_H):
        for x in range(BG_W):
            a = 0.0
            for (rx, rw) in rays:  # diagonal god rays, fading downwards
                dx = ((x - rx - y * 0.45) + BG_W * 2) % BG_W
                dx = min(dx, BG_W - dx)
                if dx < rw:
                    a = max(a, (1.0 - dx / rw) * 22 * max(0.0, 1.0 - y / 210.0))
            f = max(0.0, (y - 150) / 106.0)
            fa = f * f * 80 * (0.75 + 0.25 * math.sin(x * 0.05 + math.sin(x * 0.013) * 3))
            if fa > a:
                px[x, y] = fog[:3] + (int(fa),)
            elif a > 0:
                px[x, y] = ray[:3] + (int(a),)
    return img


BG_TSCN = """[gd_scene format=3]

[ext_resource type="Texture2D" path="res://assets/sprites/backgrounds/{rid}_far.png" id="1_far"]
[ext_resource type="Texture2D" path="res://assets/sprites/backgrounds/{rid}_mid.png" id="2_mid"]
[ext_resource type="Texture2D" path="res://assets/sprites/backgrounds/{rid}_fog.png" id="3_fog"]

[node name="Background" type="Node2D"]
z_index = -100
z_as_relative = false

[node name="Far" type="Parallax2D" parent="."]
scroll_scale = Vector2(0.1, 0)
repeat_size = Vector2(512, 0)
repeat_times = 2

[node name="Sprite" type="Sprite2D" parent="Far"]
position = Vector2(0, 104)
texture = ExtResource("1_far")
centered = false

[node name="Mid" type="Parallax2D" parent="."]
scroll_scale = Vector2(0.3, 0.3)
repeat_size = Vector2(512, 256)
repeat_times = 2

[node name="Sprite" type="Sprite2D" parent="Mid"]
texture = ExtResource("2_mid")
centered = false

[node name="Fog" type="Parallax2D" parent="."]
scroll_scale = Vector2(0.5, 0)
repeat_size = Vector2(512, 0)
repeat_times = 2
autoscroll = Vector2(-4, 0)

[node name="Sprite" type="Sprite2D" parent="Fog"]
position = Vector2(0, 104)
texture = ExtResource("3_fog")
centered = false
"""


def patch_region(rid):
    path = os.path.join(ROOT, "data/regions/%s.tres" % rid)
    s = open(path).read()
    if "\ntileset = " in s and "\nbackground_scene = " in s:
        return
    ext = ('[ext_resource type="TileSet" path="res://assets/tiles/regions/%s.tres" id="r7_tiles"]\n'
           '[ext_resource type="PackedScene" path="res://scenes/backgrounds/%s.tscn" id="r7_bg"]\n') % (rid, rid)
    i = s.index("\n[resource]")
    s = s[:i].rstrip("\n") + "\n" + ext + s[i:]
    s = s.replace("\n[resource]\n", "\n[resource]\n", 1)
    s = re.sub(r"(\nid = \"%s\"\n)" % rid,
               r'\ntileset = ExtResource("r7_tiles")\nbackground_scene = ExtResource("r7_bg")\1', s, count=1)
    open(path, "w").write(s)


def main(ids):
    for d in ("assets/sprites/tiles", "assets/tiles/regions", "assets/sprites/backgrounds", "scenes/backgrounds"):
        os.makedirs(os.path.join(ROOT, d), exist_ok=True)
    tiles = "\n".join("%d:%d/0 = 0" % (x, y) for y in range(4) for x in range(8))
    for rid in ids:
        make_sheet(rid).save(os.path.join(ROOT, "assets/sprites/tiles/%s.png" % rid))
        with open(os.path.join(ROOT, "assets/tiles/regions/%s.tres" % rid), "w") as f:
            f.write(TILESET_TRES.format(rid=rid, tiles=tiles))
        make_far(rid).save(os.path.join(ROOT, "assets/sprites/backgrounds/%s_far.png" % rid))
        make_mid(rid).save(os.path.join(ROOT, "assets/sprites/backgrounds/%s_mid.png" % rid))
        make_fog(rid).save(os.path.join(ROOT, "assets/sprites/backgrounds/%s_fog.png" % rid))
        with open(os.path.join(ROOT, "scenes/backgrounds/%s.tscn" % rid), "w") as f:
            f.write(BG_TSCN.format(rid=rid))
        if rid in REGIONS:
            patch_region(rid)
        print("R7", rid)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    bad = [a for a in args if a not in STYLES]
    if bad:
        sys.exit("unknown region ids: %s" % bad)
    main(args or list(STYLES))
