#!/usr/bin/env python3
"""G2 character sprite generator (enemies, bosses, NPCs, merchant stall).

Draws every character procedurally from parts (legs, torso, head, arms, weapon) in a
Dead-Cells-inspired pixel style: chunky silhouettes, dark outline, limited palette per region,
strong rim light on the back edge, glowing eyes / weak spots, exaggerated anticipation poses.

Usage (from relic-keep/):
    python3 tools/gen_sprites.py              # all characters
    python3 tools/gen_sprites.py walker brute # only these ids
    python3 tools/gen_sprites.py --check      # only print the idle-frame fit report
    python3 tools/gen_sprites.py player       # G1 player sheet (512x512, own layout: PLAYER_ANIMS)
Then: godot --headless --path . --import

Output per character id (see docs/ASSETS.md "G2"):
    assets/sprites/<cat>/<id>.png      sheet, 8 columns x 8 rows of FxF frames (pow2)
    assets/sprites/<cat>/<id>.tres     SpriteFrames (AtlasTextures into the sheet)
Row layout (identical for every character, unused cells transparent):
    0 idle(4)  1 walk|fly(6)  2 telegraph(4)  3 attack(4)  4 hurt(2)  5 death(6)  6 talk(4, NPCs)  7 spare
Feet of idle frame 0 sit on the bottom pixel row of the frame (flyers: centred in the frame).

Tweak a character: edit its entry in CHARS (palette, proportions, head, weapon, style).
Hand-painted sheets: keep the row layout and frame size, then don't re-run the generator for that id.
"""
import math
import os
import random
import sys
import zlib

from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
COLS = 8
ROWS = 8
# name, row, frames, fps, loop
ANIMS = [
    ("idle", 0, 4, 6.0, True),
    ("walk", 1, 6, 10.0, True),
    ("telegraph", 2, 4, 10.0, False),
    ("attack", 3, 4, 14.0, False),
    ("hurt", 4, 2, 10.0, False),
    ("death", 5, 6, 12.0, False),
    ("talk", 6, 4, 8.0, True),
]
ENEMY_ANIMS = ["idle", "walk", "telegraph", "attack", "hurt", "death"]
NPC_ANIMS = ["idle", "talk"]

# ------------------------------------------------------------------ palettes (one per region)

def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


PAL = {
    # out = outline, base/shade/light = main material, rim = back light accent, glow = eyes / weak spots
    "prison": dict(out="0e0c16", base="4a4e62", shade="2f3244", light="7c8098", rim="5ee0d0",
                   glow="ff5a3c", metal="8c8c98", metal_d="55556a", skin="8a8a7a", cloth="5a3a3a", wood="6a4a30"),
    "ossuary": dict(out="140e14", base="c8bea0", shade="8c8068", light="eee6cc", rim="be78ff",
                    glow="9cfff0", metal="7a7a86", metal_d="4a4a56", skin="c8bea0", cloth="4a3048", wood="5a4030"),
    "catacombs": dict(out="0a1012", base="4c6a64", shade="2e4440", light="86a89e", rim="7affc8",
                      glow="d2ff5a", metal="6a7a78", metal_d="3a4a48", skin="6e8a74", cloth="2c3a3a", wood="4a3a2a"),
    "cathedral": dict(out="12060e", base="5a2840", shade="3a1428", light="8c4c6a", rim="ff5a88",
                      glow="ffe6b4", metal="b4a078", metal_d="6a5a40", skin="d0b8a0", cloth="2a1420", wood="5a3a28"),
    "sewers": dict(out="0a120a", base="46603c", shade="2c3e26", light="78a060", rim="aaff50",
                   glow="e6ff5a", metal="707a60", metal_d="404a34", skin="6a8a50", cloth="3a3020", wood="4a3a24"),
    "mine": dict(out="140c08", base="6e5038", shade="463222", light="a07c58", rim="ffaa3c",
                 glow="ffdc78", metal="8a8478", metal_d="545048", skin="b08a68", cloth="3c2a1c", wood="7a5430"),
    "frost": dict(out="0a1020", base="6e8cb4", shade="465a82", light="c8e6ff", rim="78f0ff",
                  glow="b4faff", metal="a0b4c8", metal_d="5a6e8a", skin="b8c8d8", cloth="34406a", wood="5a4a40"),
    "ash": dict(out="100808", base="3c282c", shade="24181c", light="6a4448", rim="ff7828",
                glow="ffc850", metal="5a5058", metal_d="34303a", skin="5a3a34", cloth="5a1418", wood="3a2620"),
    "clock": dict(out="140c06", base="b0823c", shade="6e4c24", light="e6c078", rim="ffdc78",
                  glow="78e6ff", metal="8a8a8a", metal_d="4e4e56", skin="b0823c", cloth="3a2a40", wood="6a4a2a"),
    "hub": dict(out="140e0c", base="6a5040", shade="44322a", light="a08068", rim="ffc878",
                glow="ffe8a0", metal="9a9aa4", metal_d="5a5a66", skin="d2a888", cloth="4a3a5a", wood="7a5634"),
}
for k, v in PAL.items():
    PAL[k] = {n: rgb(c) for n, c in v.items()}


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3)) + (255,)


def darker(c, t=0.35):
    return mix(c, (0, 0, 0, 255), t)


def lighter(c, t=0.35):
    return mix(c, (255, 255, 255, 255), t)


# ------------------------------------------------------------------ geometry helpers

BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
SHADE_EDGE = 0.28  # polish: how dark the lower/right edge band of every body gets (0 = off)


def add(p, a, l):
    """Point p moved by length l in direction a (0 = down, +pi/2 = forward/+x, pi = up)."""
    return (p[0] + math.sin(a) * l, p[1] + math.cos(a) * l)


def R(p):
    return (int(round(p[0])), int(round(p[1])))


class Ctx:
    """One frame being drawn. Canvas is 2F x 2F; feet at (C, G); cropped later."""

    def __init__(self, F, pal):
        self.F = F
        self.pal = pal
        self.size = F * 2
        self.body = Image.new("RGBA", (self.size, self.size), (0, 0, 0, 0))
        self.fx = Image.new("RGBA", (self.size, self.size), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.body)
        self.f = ImageDraw.Draw(self.fx)
        self.C = F
        self.G = F + F // 2 - 2  # leaves 1 px for the outline below the feet
        self.glows = []  # (x, y, color, strength)

    def seg(self, p0, p1, w, col, draw=None):
        d = draw or self.d
        w = max(1, int(round(w)))
        d.line([R(p0), R(p1)], fill=col, width=w)
        if w >= 3:
            r = (w - 1) / 2.0
            for p in (p0, p1):
                d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=col)

    def ell(self, c, rx, ry, col, draw=None):
        d = draw or self.d
        d.ellipse([round(c[0] - rx), round(c[1] - ry), round(c[0] + rx), round(c[1] + ry)], fill=col)

    def poly(self, pts, col, draw=None):
        (draw or self.d).polygon([R(p) for p in pts], fill=col)

    def layer_begin(self):
        """Draw the next parts on their own layer (see layer_end)."""
        self._saved = (self.body, self.d)
        self.body = Image.new("RGBA", (self.size, self.size), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.body)

    def layer_end(self, shadow=0.35):
        """Polish: the layer casts a 1 px shadow (down-right, light from upper-left) onto what lies below it,
        so overlapping parts (front arm over torso, head over shoulders) stay readable. Then merge."""
        layer = self.body
        self.body, self.d = self._saved
        if shadow > 0:
            lp, bp = layer.load(), self.body.load()
            S = self.size
            for x in range(S - 1):
                for y in range(S - 1):
                    if lp[x, y][3] == 0:
                        continue
                    for qx, qy in ((x + 1, y), (x, y + 1), (x + 1, y + 1)):
                        if lp[qx, qy][3] == 0 and bp[qx, qy][3] > 0 and bp[qx, qy][:3] != self.pal["out"][:3]:
                            bp[qx, qy] = darker(bp[qx, qy], shadow)
        self.body.alpha_composite(layer)

    def glow(self, p, col=None, strength=1.0):
        self.glows.append((R(p), col or self.pal["glow"], strength))

    def form_shade(self, px, alpha):
        """Polish for big sprites (bosses): round the large flat areas. Per row, each opaque run is lit on
        its left quarter and shaded (ordered dither) on its right third, so torsos/robes read as volumes."""
        S = self.size
        out = self.pal["out"][:3]
        for y in range(S):
            x = 0
            while x < S:
                if not alpha[x][y]:
                    x += 1
                    continue
                x0 = x
                while x < S and alpha[x][y]:
                    x += 1
                n = x - x0
                if n < 8:
                    continue
                for i in range(n):
                    c = px[x0 + i, y]
                    if c[:3] == out:
                        continue
                    t = i / (n - 1)
                    b = BAYER4[y % 4][(x0 + i) % 4]
                    if t < 0.22:
                        px[x0 + i, y] = lighter(c, 0.12)
                    elif t > 0.62 and (t - 0.62) * 2.6 * 16 > b:
                        px[x0 + i, y] = darker(c, 0.22)

    def finish(self):
        """Rim light + outline on the body layer, then fx + glows on top."""
        img = self.body
        px = img.load()
        S = self.size
        pal = self.pal
        alpha = [[px[x, y][3] > 0 for y in range(S)] for x in range(S)]
        if self.F >= 64:
            self.form_shade(px, alpha)
        rim = pal["rim"]
        light_rim = mix(rim, (255, 255, 255, 255), 0.25)
        # rim light: back (left) edge gets the accent colour, top edge a lighter tone
        for x in range(1, S - 1):
            for y in range(1, S - 1):
                if not alpha[x][y]:
                    continue
                c = px[x, y]
                if c[:3] == pal["out"][:3]:
                    continue
                if not alpha[x - 1][y]:
                    px[x, y] = mix(c, rim, 0.75)
                elif not alpha[x][y - 1]:
                    px[x, y] = mix(c, light_rim, 0.35)
                elif not alpha[x + 1][y] or not alpha[x][y + 1]:
                    px[x, y] = darker(c, SHADE_EDGE)  # polish: shadow side (light comes from upper-left)
                elif not alpha[x + 2][y] if x + 2 < S else False:
                    px[x, y] = darker(c, SHADE_EDGE * 0.4)
        out = pal["out"]
        for x in range(S):
            for y in range(S):
                if alpha[x][y]:
                    continue
                if (x > 0 and alpha[x - 1][y]) or (x < S - 1 and alpha[x + 1][y]) or \
                        (y > 0 and alpha[x][y - 1]) or (y < S - 1 and alpha[x][y + 1]):
                    px[x, y] = out
        img.alpha_composite(self.fx)
        px = img.load()
        for (x, y), col, st in self.glows:
            if not (0 <= x < S and 0 <= y < S):
                continue
            px[x, y] = lighter(col, 0.35) if st > 1.2 else col
            halo = [(1, 0), (-1, 0), (0, 1), (0, -1)]
            if st > 1.2:
                halo += [(2, 0), (-2, 0), (0, 2), (0, -2), (1, 1), (-1, -1), (1, -1), (-1, 1)]
            for dx, dy in halo:
                hx, hy = x + dx, y + dy
                if 0 <= hx < S and 0 <= hy < S:
                    under = px[hx, hy]
                    if under[3] == 0:
                        px[hx, hy] = col[:3] + (110 if st > 1.2 else 70,)
                    else:
                        px[hx, hy] = mix(under, col, 0.45 if st > 1.2 else 0.25)
        return img


# ------------------------------------------------------------------ humanoid parts

def leg_ik(hip, foot, l1, l2):
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = max(0.01, min(math.hypot(dx, dy), l1 + l2 - 0.01))
    a = math.acos(max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
    base = math.atan2(dy, dx)
    k1 = (hip[0] + math.cos(base - a) * l1, hip[1] + math.sin(base - a) * l1)
    k2 = (hip[0] + math.cos(base + a) * l1, hip[1] + math.sin(base + a) * l1)
    return k1 if k1[0] > k2[0] else k2  # knees bend forward


def draw_weapon(c, s, kind, hand, a, p, back=False):
    pal = c.pal
    L = s.get("wlen", 10)
    u = s["u"]
    metal = pal["metal"]
    if kind is None:
        return
    if kind in ("sword", "greatsword"):
        w = 2 if kind == "sword" else 3
        w = max(1, round(w * u))
        hilt = add(hand, a + math.pi, 2 * u)
        tip = add(hand, a, L)
        c.seg(hilt, hand, max(1, w - 1), pal["wood"])
        c.seg(add(hand, a + math.pi / 2, 2 * u), add(hand, a - math.pi / 2, 2 * u), max(1, w - 1), pal["metal_d"])
        c.seg(add(hand, a, 1), tip, w, metal)
        if s.get("wglow"):
            c.seg(add(hand, a, L * 0.35), tip, max(1, w - 1), s["wglow"])
            c.glow(add(hand, a, L * 0.8), s["wglow"], 1.0 + p.get("glow", 0))
    elif kind in ("club", "hammer", "mace"):
        tip = add(hand, a, L)
        c.seg(add(hand, a + math.pi, 2 * u), tip, max(1, round(2 * u)), pal["wood"])
        if kind == "club":
            c.seg(add(hand, a, L * 0.45), tip, max(2, round(4 * u)), darker(pal["wood"], 0.1))
            for k in (0.6, 0.85):
                q = add(hand, a, L * k)
                c.seg(q, add(q, a + math.pi / 2, 2.5 * u), 1, pal["metal"])
        elif kind == "hammer":
            c.seg(add(tip, a + math.pi / 2, 4 * u), add(tip, a - math.pi / 2, 4 * u), max(3, round(5 * u)), pal["metal_d"])
        else:
            c.ell(tip, 2.5 * u, 2.5 * u, pal["metal_d"])
            c.glow(tip, None, 0.8)
    elif kind == "spear":
        tip = add(hand, a, L)
        c.seg(add(hand, a + math.pi, L * 0.45), tip, max(1, round(u)), pal["wood"])
        c.poly([add(tip, a, 4 * u), add(tip, a + math.pi / 2, 1.5 * u), add(tip, a - math.pi / 2, 1.5 * u)], metal)
    elif kind == "claws":
        for k in (-0.5, 0.0, 0.5):
            c.seg(hand, add(hand, a + k, 4 * u), 1, lighter(pal["light"], 0.2))
    elif kind == "bow":
        # bow is drawn perpendicular to the arm direction; string from tip to tip (or to the drawing hand)
        bend = L * 0.55
        top = add(hand, a - math.pi / 2, bend)
        bot = add(hand, a + math.pi / 2, bend)
        mid_out = add(hand, a, 2.5 * u)
        c.seg(top, mid_out, max(1, round(u)), pal["wood"])
        c.seg(mid_out, bot, max(1, round(u)), pal["wood"])
        pull = p.get("pull")
        sc = lighter(pal["light"], 0.3)
        if pull is not None:
            c.seg(top, pull, 1, sc, c.f)
            c.seg(pull, bot, 1, sc, c.f)
            if p.get("arrow"):
                head = add(pull, a, L * 0.9)
                c.seg(pull, head, 1, pal["light"], c.f)
                c.glow(head, s.get("wglow") or pal["glow"], 1.0 + p.get("glow", 0))
        else:
            c.seg(top, bot, 1, sc, c.f)
    elif kind == "bomb":
        if p.get("nobomb"):
            return
        b = add(hand, a, 2 * u)
        c.ell(b, 2.5 * u, 2.5 * u, pal["metal_d"])
        c.glow(add(b, math.pi - 0.4, 3 * u), rgb("ffd040"), 1.0 + p.get("glow", 0))
    elif kind == "chain":
        q = hand
        for i in range(int(L / (2 * u))):
            n = add(q, a + math.sin(i * 0.9 + p.get("t", 0)) * 0.25, 2 * u)
            c.seg(q, n, 1, metal if i % 2 else pal["metal_d"])
            q = n
        c.poly([add(q, a, 3 * u), add(q, a + 1.6, 2 * u), add(q, a - 1.6, 2 * u)], metal)
    elif kind == "lantern":
        q = add(hand, 0.0, 2 * u)
        c.seg(hand, q, 1, pal["metal_d"])
        c.d.rectangle([round(q[0] - 1.5 * u), round(q[1]), round(q[0] + 1.5 * u), round(q[1] + 3 * u)], fill=pal["metal_d"])
        c.glow((q[0], q[1] + 1.5 * u), rgb("ffd27a"), 1.3)
    elif kind == "staff":
        top = add(hand, a, L * 0.6)
        c.seg(add(hand, a + math.pi, L * 0.4), top, max(1, round(u)), pal["wood"])
        c.glow(top, s.get("wglow") or pal["glow"], 1.0 + p.get("glow", 0))
    elif kind == "shield":
        n = add(hand, a, 1)
        perp = a + math.pi / 2
        h = L * 0.5
        w = 2.5 * u
        pts = [add(add(n, perp, h), a, w), add(add(n, perp, -h), a, w), add(n, perp, -h), add(n, perp, h)]
        c.poly(pts, pal["metal_d"])
        c.seg(add(add(n, perp, h * 0.8), a, w), add(add(n, perp, -h * 0.8), a, w), 1, pal["metal"])
        c.glow(add(n, a, w * 0.5), None, 0.8 + p.get("glow", 0))
    elif kind == "hammer_tool":
        tip = add(hand, a, L)
        c.seg(hand, tip, 1, pal["wood"])
        c.seg(add(tip, a + math.pi / 2, 2 * u), add(tip, a - math.pi / 2, 2 * u), max(2, round(2 * u)), pal["metal_d"])


def draw_head(c, s, h, lean, p):
    pal = c.pal
    r = s["head_r"]
    u = s["u"]
    kind = s.get("head", "hood")
    hc = s.get("head_col", pal["base"])
    fwd = lean + math.pi / 2  # forward direction relative to body
    eye = add(add(h, fwd, r * 0.45), lean + math.pi, r * 0.1)
    glow = p.get("glow", 0.0)
    eyes = s.get("eyes", 1)
    ecol = s.get("eye_col")
    if kind == "hood":
        c.ell(h, r, r, hc)
        tip_a = lean + math.pi * s.get("hood_tip", 1.15)  # hood peak direction (1.0 = straight up, >1 = swept back)
        if s.get("hood_round"):  # playtest 4: symmetric pointed hood (the back drape read as a head tilted back)
            c.poly([add(h, tip_a, r * s.get("hood_len", 1.9)), add(h, lean + math.pi * 0.75, r * 0.9), add(h, lean + math.pi * 1.25, r * 0.9)], hc)
        else:
            c.poly([add(h, tip_a, r * s.get("hood_len", 1.9)), add(h, lean - math.pi / 2, r), add(h, lean + math.pi * 0.7, r)], hc)
        c.ell(add(h, fwd, r * 0.35), r * 0.6, r * 0.6, pal["out"])
    elif kind == "helm":
        c.d.rectangle([round(h[0] - r), round(h[1] - r), round(h[0] + r), round(h[1] + r * 0.9)], fill=pal["metal_d"])
        c.d.rectangle([round(h[0] - r), round(h[1] - r), round(h[0] + r * 0.2), round(h[1] - r * 0.4)], fill=pal["metal"])
        c.seg((h[0] - r * 0.1, eye[1]), (h[0] + r, eye[1]), 1, pal["out"])
    elif kind == "skull":
        c.ell(h, r, r * 0.95, pal["light"])
        c.d.rectangle([round(h[0]), round(h[1] + r * 0.4), round(h[0] + r * 0.9), round(h[1] + r * 1.1 + p.get("jaw", 0))], fill=pal["base"])
        c.ell(eye, max(1, r * 0.3), max(1, r * 0.3), pal["out"])
    elif kind == "zombie":
        c.ell(h, r, r, s.get("skin", pal["skin"]))
        c.seg(add(h, lean + math.pi, r), add(h, lean - math.pi * 0.6, r), 1, darker(pal["base"], 0.4))
        if p.get("jaw"):
            c.seg(add(h, fwd, r * 0.6), add(add(h, fwd, r * 0.6), lean, r * 0.8 + p["jaw"]), max(1, round(u)), pal["out"])
    elif kind == "capirote":
        c.ell(h, r, r, hc)
        c.poly([add(h, fwd, r * 0.9), add(h, fwd + math.pi, r * 0.9), add(h, lean + math.pi - 0.15, r * 3.4)], hc)
        c.seg(add(h, lean + math.pi - 0.1, r * 1.6), add(h, lean + math.pi - 0.15, r * 3.0), 1, lighter(hc, 0.25))
    elif kind == "beast":
        c.ell(h, r * 1.1, r * 0.85, hc)
        c.poly([add(h, fwd, r * 1.6), add(h, fwd + 0.6, r * 0.8), add(h, fwd - 0.6, r * 0.8)], hc)
        if p.get("jaw"):
            c.poly([add(h, fwd, r * 1.5), add(h, fwd + 0.5, r * 0.8), add(add(h, fwd, r * 1.4), lean, r * 0.9)], pal["out"])
    elif kind == "bare":
        c.ell(h, r, r, s.get("skin", pal["skin"]))
        c.ell(add(h, lean + math.pi * 1.1, r * 0.5), r * 0.8, r * 0.6, s.get("hair", darker(pal["base"], 0.3)))
    # add-ons
    if s.get("horns"):
        for side in (-1, 1):
            b = add(h, lean + math.pi + side * 0.6, r * 0.9)
            c.poly([b, add(b, lean + math.pi + side * 0.9, r * 1.4), add(b, lean + math.pi + side * 0.2, r * 0.5)], pal["light"])
    if s.get("crown"):
        cc = s["crown"]
        base = add(h, lean + math.pi, r * 0.9)
        for k in (-0.7, -0.25, 0.25, 0.7):
            q = add(base, lean + math.pi / 2, k * r * 1.4)
            c.poly([add(q, lean + math.pi / 2, -r * 0.2), add(q, lean + math.pi / 2, r * 0.2), add(q, lean + math.pi, r * 0.8)], cc)
        c.seg(add(base, lean + math.pi / 2, -r), add(base, lean + math.pi / 2, r), max(1, round(u)), cc)
        c.glow(add(base, lean + math.pi, r * 0.5), s.get("wglow") or pal["glow"], 0.9 + glow * 0.5)
    if s.get("hat"):
        brim = add(h, lean + math.pi, r * 0.6)
        c.seg(add(brim, fwd, r * 1.9), add(brim, fwd, -r * 1.7), max(1, round(u * 1.2)), s["hat"])
        top = add(brim, lean + math.pi, r * 1.0)
        c.poly([add(brim, fwd, r * 0.9), add(brim, fwd, -r * 0.9), add(top, fwd, -r * 0.7), add(top, fwd, r * 0.5)], s["hat"])
        c.seg(add(brim, fwd, -r * 0.85), add(brim, fwd, r * 0.85), 1, s.get("hat_band", pal["rim"]))
    if s.get("beard"):
        c.poly([add(h, fwd, r * 0.9), add(h, fwd - 0.6, r * 0.3), add(add(h, lean, r * 1.6), fwd, r * 0.3)], s["beard"])
    if s.get("flame"):  # G1 player: ember wisp rising from the hood tip (fx layer, no outline)
        fc = s["flame"]
        t = p.get("t", 0.0)
        ln = s.get("flame_len", 4.0) * (1.0 + glow * 0.35) * p.get("flame", 1.0)
        tip = add(h, lean + math.pi * (s.get("hood_tip", 1.15) + 0.05), r * min(1.7, s.get("hood_len", 1.9) - 0.2))
        n = 4
        for i in range(n):
            k = i / float(n - 1)
            q = add(tip, (math.pi if s.get("flame_upright") else lean + math.pi) - s.get("flame_sweep", 0.7) - (0.0 if s.get("flame_upright") else p.get("flame_bend", 0.0)) + math.sin(t * 2.1 + i * 1.3) * 0.3, ln * k)
            col = mix(fc, rgb("fff0b4"), 0.5 * (1 - k))
            rad = max(0.5, (1.0 - k * 0.75) * r * 0.42)
            c.ell(q, rad, rad, col[:3] + (int(255 * (1 - k * 0.45)),), c.f)
        c.glow(tip, fc, 1.0 + glow * 0.5)
    # eyes
    if eyes:
        squint = p.get("squint", False)
        st = 1.0 + glow
        if squint:
            c.seg(add(eye, fwd, -0.5), add(eye, fwd, 0.6), 1, ecol or pal["glow"], c.f)
        else:
            c.glow(eye, ecol, st)
            if eyes > 1:
                c.glow(add(eye, fwd, -max(2, r * 0.6)), ecol, st * 0.8)


def draw_humanoid(c, s, p):
    pal = c.pal
    u = s["u"]
    C, G = c.C + p.get("dx", 0), c.G
    leg, torso, arm = s["leg"], s["torso"], s["arm"]
    l1, l2 = leg * 0.5, leg * 0.5 + 0.01
    crouch = p.get("crouch", 0) * u
    bob = p.get("bob", 0)
    lean = s.get("hunch", 0.0) + p.get("lean", 0.0)
    hip = (C, G - leg + crouch + bob)
    neck = add(hip, lean + math.pi, torso)
    perp = lean + math.pi / 2
    head = add(add(neck, lean + math.pi, s["head_r"] * 0.85), perp, s.get("head_fwd", 0) * u)
    stride = s.get("stride", leg * 0.35)
    # feet targets
    ff = p.get("ff", (stride * 0.25, 0))
    fb = p.get("fb", (-stride * 0.25, 0))
    foot_f = (C + ff[0], G - ff[1])
    foot_b = (C + fb[0], G - fb[1])
    lw, aw = s["lw"], s["aw"]
    sw, hw = s["sw"], s["hw"]
    base, shade = s.get("body_col", pal["base"]), s.get("shade_col", pal["shade"])
    leg_col = s.get("leg_col", shade)
    sh_f = add(add(neck, perp, sw * 0.35), lean, 1 * u)
    sh_b = add(add(neck, perp, -sw * 0.35), lean, 1 * u)

    def arm_chain(sh, ua, fa, ln):
        el = add(sh, ua, ln * 0.5)
        hd = add(el, fa, ln * 0.5)
        return el, hd

    # back arm + its item
    el_b, hd_b = arm_chain(sh_b, p.get("ub", -0.2), p.get("fb_", 0.15), arm)
    if not s.get("no_back_arm"):  # playtest 3: the player has no empty waving back arm
        c.seg(sh_b, el_b, aw, darker(s.get("arm_col", base), 0.25))
        c.seg(el_b, hd_b, max(1, aw - 1 if aw > 2 else aw), darker(s.get("hand_col", s.get("arm_col", base)), 0.2))
    if s.get("weapon_b"):
        draw_weapon(c, dict(s, wlen=s.get("wlen_b", s.get("wlen", 10))), s["weapon_b"], hd_b, p.get("wb", 0.3), p, back=True)
    # cape behind body
    if s.get("cape"):
        sway = p.get("cape", 0.0)
        top_b = add(neck, perp, -sw * 0.45)
        hem = (hip[0] - sw * 0.6 - sway * u * 2, G - 2 * u)
        hem2 = (hip[0] - sw * 0.1 - sway * u, G - 1 * u)
        c.poly([add(neck, perp, sw * 0.2), top_b, hem, hem2], s["cape"])
        c.seg(top_b, hem, 1, darker(s["cape"], 0.3))
        # polish: one soft fold highlight down the middle of the cape
        mid_top = add(neck, perp, -sw * 0.12)
        mid_hem = ((hem[0] + hem2[0]) / 2, (hem[1] + hem2[1]) / 2 - 1)
        c.seg(mid_top, mid_hem, 1, lighter(s["cape"], 0.18))
    # legs
    if not s.get("robe"):
        kb = leg_ik(hip, foot_b, l1, l2)
        c.seg(add(hip, perp, -1), kb, lw, darker(leg_col, 0.25))
        c.seg(kb, foot_b, max(1, lw - (1 if lw > 2 else 0)), darker(leg_col, 0.25))
        c.seg(foot_b, (foot_b[0] + 2 * u, foot_b[1]), max(1, round(u)), darker(s.get("boot", pal["out"]), 0.0) if s.get("boot") else darker(leg_col, 0.45))
        kf = leg_ik(hip, foot_f, l1, l2)
        c.seg(add(hip, perp, 1), kf, lw, leg_col)
        c.seg(kf, foot_f, max(1, lw - (1 if lw > 2 else 0)), leg_col)
        c.seg(foot_f, (foot_f[0] + 2 * u, foot_f[1]), max(1, round(u)), s.get("boot", darker(leg_col, 0.3)))
    # torso
    tc = [add(hip, perp, -hw / 2), add(hip, perp, hw / 2), add(neck, perp, sw / 2), add(neck, perp, -sw / 2)]
    c.poly(tc, base)
    if s.get("belly"):
        c.ell(add(add(hip, lean + math.pi, torso * 0.35), perp, hw * 0.25), hw * 0.55, torso * 0.4, base)
    # shading: front half lighter strip, belt
    c.seg(add(add(hip, perp, hw * 0.25), lean + math.pi, 1), add(add(neck, perp, sw * 0.25), lean, 1), max(1, round(u)), lighter(base, 0.15))
    if s.get("belt", True):
        c.seg(add(add(hip, lean + math.pi, 1.5 * u), perp, -hw / 2), add(add(hip, lean + math.pi, 1.5 * u), perp, hw / 2), max(1, round(u)), s.get("belt_col", darker(base, 0.45)))
    if s.get("robe"):
        sway = p.get("hem", 0.0)
        top = add(hip, lean + math.pi, torso * 0.4)
        rc = s.get("robe_col", base)
        c.poly([add(top, perp, -hw * 0.55), add(top, perp, hw * 0.55),
                (C + s["robe"] * 0.5 + sway * u + p.get("lunge", 0) * u, G), (C - s["robe"] * 0.5 + sway * u, G)], rc)
        c.seg((C - s["robe"] * 0.5 + sway * u, G - u), (C + s["robe"] * 0.5 + sway * u, G - u), max(1, round(u)), darker(rc, 0.3))
        if s["robe"] >= 20:  # polish: cloth folds on big robes (bosses)
            for k in (-0.22, 0.08, 0.3):
                a = add(top, perp, hw * k)
                b = (C + s["robe"] * k * 0.9 + sway * u, G - 2 * u)
                c.seg(a, b, 1, darker(rc, 0.28))
                c.seg((a[0] - 1, a[1] + 2), (b[0] - 1, b[1]), 1, lighter(rc, 0.12))
    if s.get("apron"):
        c.poly([add(add(hip, lean + math.pi, torso * 0.8), perp, hw * 0.1), add(add(hip, lean + math.pi, torso * 0.8), perp, hw * 0.6),
                add(add(hip, lean, leg * 0.6), perp, hw * 0.7), add(add(hip, lean, leg * 0.6), perp, 0)], s["apron"])
    if s.get("pack"):
        pk = add(add(neck, perp, -sw * 0.75), lean, torso * 0.35)
        c.ell(pk, s["pack"][0] * u, s["pack"][1] * u, s.get("pack_col", pal["wood"]))
        for k in range(s.get("jars", 0)):
            q = add(add(pk, lean + math.pi, s["pack"][1] * u * 0.8), perp, (k - 1) * 2 * u)
            c.d.rectangle([round(q[0] - u), round(q[1] - 1.5 * u), round(q[0] + u), round(q[1] + 1.5 * u)], fill=pal["metal_d"])
            c.glow(q, s.get("jar_glow"), 0.8)
    if s.get("head") == "helm" and u >= 1.3:  # polish: armour plate seams on big armoured bosses
        for k in (0.33, 0.62):
            q = add(hip, lean + math.pi, torso * k)
            c.seg(add(q, perp, -hw * 0.45), add(q, perp, hw * 0.45), 1, darker(base, 0.45))
            q2 = add(q, lean + math.pi, 1)
            c.seg(add(q2, perp, -hw * 0.4), add(q2, perp, hw * 0.4), 1, lighter(base, 0.18))
    if s.get("ribs"):
        for k in range(3):
            q = add(neck, lean, (k + 1) * torso / 4.5)
            c.seg(add(q, perp, -sw * 0.35), add(q, perp, sw * 0.4), 1, pal["out"])
    if s.get("cracks"):  # molten / icy cracks across the torso
        rnd = random.Random(int(s["sw"] * 100 + s["torso"]))
        for _ in range(4):
            q = add(add(hip, lean + math.pi, rnd.uniform(0.15, 0.85) * torso), perp, rnd.uniform(-0.35, 0.35) * sw)
            q2 = add(q, lean + math.pi + rnd.uniform(-1.2, 1.2), rnd.uniform(2, 4) * u)
            c.seg(q, q2, 1, s["cracks"], c.f)
    if s.get("core"):  # glowing weak spot in the chest
        c.glow(add(add(neck, lean, torso * 0.4), perp, sw * 0.12), s["core"], 1.0 + p.get("glow", 0))
    if s.get("pads"):
        c.ell(sh_f, s["pads"] * u, s["pads"] * u * 0.8, s.get("pad_col", pal["metal"]))
        c.ell(sh_b, s["pads"] * u * 0.8, s["pads"] * u * 0.7, darker(s.get("pad_col", pal["metal"]), 0.25))
    if s.get("spikes"):
        for k in range(s["spikes"]):
            q = add(neck, lean, k * 2.5 * u)
            q = add(q, perp, -sw * 0.5)
            c.poly([q, add(q, lean + math.pi + 0.4, 3 * u), add(q, lean, 2 * u)], s.get("spike_col", pal["light"]))
    # head (own layer: casts a 1 px shadow onto the shoulders)
    c.layer_begin()
    draw_head(c, s, head, lean, p)
    c.layer_end(0.3)
    # front arm + weapon (own layer: shadow onto the torso keeps the arm readable)
    el_f, hd_f = arm_chain(sh_f, p.get("ua", 0.25), p.get("fa", 0.8), arm)
    ac = s.get("arm_col", base)
    c.layer_begin()
    c.seg(sh_f, el_f, aw, ac)
    c.seg(el_f, hd_f, max(1, aw - 1 if aw > 2 else aw), s.get("hand_col", ac))
    c.layer_end(0.4)
    if s.get("weapon"):
        draw_weapon(c, s, s["weapon"], hd_f, p.get("wa", 0.6), p)
    # smear (attack trail) – fx layer, no outline
    sm = p.get("smear")
    if sm:
        a0, a1, alpha = sm
        rad = min(arm + s.get("wlen", 8) * 0.9, c.F * 0.42)
        steps = 10
        col = s.get("smear_col", lighter(pal["rim"], 0.4))
        pts_o = [add(sh_f, a0 + (a1 - a0) * i / steps, rad) for i in range(steps + 1)]
        pts_i = [add(sh_f, a0 + (a1 - a0) * i / steps, rad * 0.72) for i in range(steps + 1)]
        poly = pts_o + pts_i[::-1]
        c.poly(poly, col[:3] + (int(alpha * 255),), c.f)
        c.seg(pts_o[-3], pts_o[-1], 1, (255, 255, 255, int(alpha * 255)), c.f)
    st = p.get("streak")
    if st:
        a, ln = st
        start = add(hd_f, a, s.get("wlen", 8))
        c.seg(start, add(start, a, ln * u), max(1, round(u)), lighter(pal["rim"], 0.4)[:3] + (200,), c.f)
    return hd_f


# ------------------------------------------------------------------ pose sets per style

def humanoid_poses(s, style):
    """Returns {anim: [pose dict, ...]} for a humanoid style."""
    sp = {}
    idle_arm = dict(ua=0.25, fa=0.85, wa=s.get("idle_wa", 0.55), ub=-0.15, fb_=0.1, wb=0.3)
    if style == "bow":
        idle_arm = dict(ua=0.1, fa=0.25, wa=1.45, ub=-0.1, fb_=0.2)
    if style == "bomb":
        idle_arm = dict(ua=0.2, fa=0.9, wa=1.0, ub=-0.2, fb_=0.2)
    if style == "claws":
        idle_arm = dict(ua=0.2, fa=0.55, wa=0.6, ub=0.1, fb_=0.4)
    if style == "talker":
        idle_arm = dict(ua=0.15, fa=0.5, wa=s.get("idle_wa", 0.3), ub=-0.1, fb_=0.1, wb=s.get("idle_wb", 0.2))
    if style == "shield":
        idle_arm = dict(ua=0.6, fa=1.4, wa=1.5, ub=-0.2, fb_=0.3, wb=0.4)
    for key in ("ua", "fa", "wa"):
        if "idle_" + key in s:
            idle_arm[key] = s["idle_" + key]
    sp["idle"] = []
    for f in range(4):
        b = [0, 0, 1, 1][f]
        q = dict(idle_arm)
        q.update(bob=b, cape=[0, 0.5, 1, 0.5][f], hem=[0, 0.3, 0, -0.3][f], t=f * 0.7)
        q["ua"] = q["ua"] + [0, 0.04, 0.08, 0.04][f]
        sp["idle"].append(q)
    sp["walk"] = []
    stride = s.get("stride", s["leg"] * 0.4)
    lift = s.get("lift", max(1.5, s["leg"] * 0.22))
    for f in range(6):
        ph = f / 6.0 * 2 * math.pi
        q = dict(idle_arm)
        fx_ = math.sin(ph) * stride * 0.5
        q.update(ff=(fx_, max(0.0, math.cos(ph)) * lift), fb=(-fx_, max(0.0, -math.cos(ph)) * lift),
                 bob=-1 if f % 3 == 1 else 0, cape=1.0 + math.sin(ph) * 0.5, hem=math.sin(ph) * 1.2, t=f)
        q["ua"] = q["ua"] - math.sin(ph) * 0.35
        q["ub"] = q["ub"] + math.sin(ph) * 0.35
        q["lean"] = 0.06
        sp["walk"].append(q)
    if style in ("melee", "heavy", "shield", "talker"):
        heavy = style == "heavy"
        tel = []
        for f in range(4):
            k = min(1.0, (f + 1) / 3.0)
            q = dict(ua=0.25 + (-2.7 - 0.25) * k, fa=0.85 + (-3.0 - 0.85) * k, wa=0.55 + (-2.4 - 0.55) * k,
                     ub=-0.15 + 0.9 * k, fb_=0.1 + 1.2 * k, wb=0.6, lean=-0.22 * k, crouch=2.0 * k * (1.5 if heavy else 1),
                     glow=0.8 * k, ff=(s["leg"] * 0.25, 0), fb=(-s["leg"] * 0.25, 0), cape=-1, t=f)
            if f == 3:
                q["dx"] = 1 if f % 2 else -1
                q["glow"] = 1.0
            tel.append(q)
        if style == "shield":  # bash: shield pulled back
            for q in tel:
                k = q["glow"]
                q.update(ua=0.6 - 1.1 * k, fa=1.4 - 0.6 * k, wa=1.5)
        sp["telegraph"] = tel
        lunge = (s["leg"] * 0.45, 0)
        swing = [
            dict(ua=1.5, fa=1.65, wa=1.75, lean=0.3, smear=(3.9, 1.9, 0.8), ff=lunge),
            dict(ua=1.0, fa=0.7, wa=0.7, lean=0.25, smear=(2.6, 0.9, 0.4), ff=lunge),
            dict(ua=0.75, fa=0.6, wa=0.45, lean=0.15, ff=lunge),
            dict(ua=0.4, fa=0.8, wa=0.5, lean=0.05),
        ]
        if style == "shield":
            swing = [dict(ua=1.55, fa=1.55, wa=1.55, lean=0.3, ff=lunge, streak=(1.57, 5)),
                     dict(ua=1.5, fa=1.5, wa=1.5, lean=0.25, ff=lunge, streak=(1.57, 3)),
                     dict(ua=1.0, fa=1.4, wa=1.5, lean=0.1, ff=lunge), dict(ua=0.7, fa=1.4, wa=1.5)]
        for q in swing:
            q.setdefault("ub", 0.4)
            q.setdefault("fb_", 0.6)
            q.setdefault("wb", 0.8)
            q["cape"] = -1.5
        sp["attack"] = swing
    elif style == "spear":
        sp["telegraph"] = [dict(ua=-0.6 * k, fa=1.2 - 0.4 * k, wa=1.57, lean=-0.2 * k, crouch=2 * k, glow=k,
                                dx=(1 if f == 3 else 0)) for f, k in enumerate([0.33, 0.66, 1, 1])]
        sp["attack"] = [dict(ua=1.5, fa=1.57, wa=1.57, lean=0.3, ff=(s["leg"] * 0.5, 0), streak=(1.57, 6)),
                        dict(ua=1.45, fa=1.57, wa=1.57, lean=0.25, ff=(s["leg"] * 0.5, 0), streak=(1.57, 3)),
                        dict(ua=1.0, fa=1.4, wa=1.5, lean=0.1), dict(ua=0.5, fa=1.2, wa=1.4)]
    elif style == "claws":
        sp["telegraph"] = [dict(ua=-1.8 * k, fa=-2.2 * k, wa=-2.0 * k, ub=-1.2 * k, fb_=-1.6 * k, lean=-0.25 * k,
                                crouch=2.5 * k, glow=k, jaw=1, dx=(1 if f == 3 else 0)) for f, k in enumerate([0.33, 0.66, 1, 1])]
        sp["attack"] = [dict(ua=1.7, fa=1.9, wa=2.0, ub=1.2, fb_=1.4, lean=0.4, ff=(s["leg"] * 0.5, 0), smear=(4.3, 2.0, 0.8), jaw=2),
                        dict(ua=1.2, fa=0.9, wa=0.9, ub=1.0, fb_=0.8, lean=0.3, ff=(s["leg"] * 0.5, 0), smear=(2.6, 1.0, 0.4), jaw=2),
                        dict(ua=0.9, fa=0.8, wa=0.9, ub=0.7, fb_=0.7, lean=0.2, jaw=1), dict(ua=0.6, fa=1.0, wa=1.1, ub=0.4, fb_=0.8)]
    elif style == "bow":
        tel = []
        for f in range(4):
            k = min(1.0, (f + 1) / 3.0)
            tel.append(dict(ua=1.45, fa=1.5, wa=1.57, ub=1.3 - 0.4 * k, fb_=1.6 + 1.2 * k, lean=-0.12 * k,
                            glow=k, arrow=True, dx=(1 if f == 3 else 0), crouch=k))
        sp["telegraph"] = tel
        sp["attack"] = [dict(ua=1.45, fa=1.5, wa=1.57, ub=-0.4, fb_=-0.6, lean=-0.15, streak=(1.57, 7)),
                        dict(ua=1.4, fa=1.45, wa=1.57, ub=-0.3, fb_=-0.4, lean=-0.1, streak=(1.57, 3)),
                        dict(ua=1.0, fa=1.0, wa=1.2, ub=-0.2, fb_=0.0), dict(ua=0.4, fa=0.5, wa=0.2)]
    elif style == "bomb":
        sp["telegraph"] = [dict(ua=-2.2 * k, fa=-2.6 * k, wa=-2.6 * k, lean=-0.2 * k, crouch=2 * k, glow=k * 1.2,
                                dx=(1 if f == 3 else 0)) for f, k in enumerate([0.33, 0.66, 1, 1])]
        sp["attack"] = [dict(ua=1.2, fa=1.0, wa=1.0, lean=0.35, crouch=2, nobomb=True, smear=(4.2, 1.0, 0.6)),
                        dict(ua=0.9, fa=0.6, wa=0.6, lean=0.3, crouch=2, nobomb=True),
                        dict(ua=0.6, fa=0.7, wa=0.7, lean=0.15, nobomb=True), dict(ua=0.5, fa=1.0, wa=1.0, nobomb=True)]
    elif style == "caster":  # penitent: arms raised in prayer, chest core flares
        sp["telegraph"] = [dict(ua=-2.4 * k, fa=-2.8 * k, ub=-2.2 * k, fb_=-2.6 * k, glow=1.5 * k, lean=-0.15 * k,
                                dx=(1 if f == 3 else 0)) for f, k in enumerate([0.33, 0.66, 1, 1])]
        sp["attack"] = [dict(ua=1.3, fa=1.4, ub=1.1, fb_=1.3, glow=2.0, lean=0.3, ff=(s["leg"] * 0.4, 0), smear=(3.0, 1.6, 0.6)),
                        dict(ua=1.0, fa=1.0, ub=0.9, fb_=0.9, glow=1.5, lean=0.2), dict(ua=0.6, fa=0.7, glow=0.8, lean=0.1),
                        dict(ua=0.3, fa=0.5, glow=0.3)]
    # hurt: recoil
    sp["hurt"] = [dict(ua=-0.8, fa=-0.3, wa=-0.2, ub=-1.0, fb_=-0.6, wb=-0.5, lean=-0.35, dx=-1, squint=True, crouch=1, cape=1.5),
                  dict(ua=-0.4, fa=0.2, wa=0.2, ub=-0.6, fb_=-0.2, wb=-0.2, lean=-0.2, dx=-1, squint=True, cape=1)]
    sp["talk"] = []
    for f in range(4):
        q = dict(idle_arm)
        q.update(ua=[0.9, 1.3, 1.0, 0.6][f], fa=[1.6, 2.2, 1.8, 1.2][f], bob=[0, 0, 1, 0][f], jaw=[0, 1, 0, 1][f],
                 hem=[0, 0.3, 0, -0.3][f])
        sp["talk"].append(q)
    for k in sp:
        for q in sp[k]:
            for key, val in idle_arm.items():
                q.setdefault(key, val)
    return sp


# ------------------------------------------------------------------ non-humanoid bodies

def draw_flyer(c, s, p):
    """Bat-like gaol wisp: round body, membrane wings, one big glowing eye."""
    pal = c.pal
    u = s["u"]
    C, Y = c.C + p.get("dx", 0), c.G - c.F // 2 + 1 + p.get("bob", 0)
    tilt = p.get("tilt", 0.0)
    flap = p.get("flap", 0.0)  # -1 wings down .. 1 wings up
    body = (C, Y)
    bc = s.get("body_col", pal["base"])
    for side, col in ((-1, darker(s.get("wing_col", bc), 0.25)), (1, s.get("wing_col", bc))):
        root = body
        ang = (math.pi / 2 if side > 0 else -math.pi / 2) + (flap * 0.9) * (1 if side > 0 else -1)
        ang += tilt
        wing_tip = add(root, ang, s["wing"] * u)
        mid = add(root, ang + (0.85 if side > 0 else -0.85), s["wing"] * u * 0.7)  # polish: fuller membrane
        c.poly([add(root, ang - (0.5 if side > 0 else -0.5), 2 * u), wing_tip, mid, add(root, math.pi + tilt, 2 * u)], col)
        c.seg(root, wing_tip, 1, s.get("bone_col", darker(pal["base"], 0.4)))
    c.ell(body, s["r"] * u, s["r"] * u * 0.9, bc)
    c.ell(add(body, math.pi / 2 + tilt, 1 * u), s["r"] * u * 0.55, s["r"] * u * 0.55, pal["shade"])
    # tail / spikes
    c.poly([add(body, -math.pi / 2 + tilt, s["r"] * u * 0.8), add(body, -math.pi / 2 + tilt + 0.3, s["r"] * u * 1.7), add(body, -math.pi / 2 + tilt + 0.6, s["r"] * u * 0.7)], pal["shade"])
    if p.get("jaw"):
        c.seg(add(body, math.pi / 2 + tilt - 0.4, s["r"] * u * 0.6), add(body, math.pi / 2 + tilt - 0.1, s["r"] * u), 1, pal["out"])
    eye = add(body, math.pi / 2 + tilt + 0.5, s["r"] * u * 0.4)
    if p.get("squint"):
        c.seg(add(eye, 0, 0), add(eye, math.pi / 2, 1.5), 1, pal["glow"], c.f)
    else:
        c.glow(eye, None, 1.0 + p.get("glow", 0))
    st = p.get("streak")
    if st:
        tail = add(body, -math.pi / 2 + tilt, s["r"] * u)
        c.seg(tail, add(tail, -math.pi / 2 + tilt, st * u), max(1, round(u)), lighter(pal["rim"], 0.3)[:3] + (180,), c.f)


def flyer_poses(s):
    sp = {}
    sp["idle"] = [dict(flap=[0.8, 0.2, -0.6, 0.2][f], bob=[0, 1, 1, 0][f]) for f in range(4)]
    sp["fly"] = [dict(flap=math.cos(f / 6 * 2 * math.pi), bob=round(math.sin(f / 6 * 2 * math.pi)), tilt=0.15) for f in range(6)]
    sp["telegraph"] = [dict(flap=1.0, tilt=-0.35 * k, glow=k * 1.2, bob=-k, jaw=1, dx=(1 if f == 3 else 0)) for f, k in enumerate([0.33, 0.66, 1, 1])]
    sp["attack"] = [dict(flap=-0.9, tilt=0.6, glow=1.0, streak=8, jaw=1), dict(flap=-0.9, tilt=0.6, glow=0.8, streak=5, jaw=1),
                    dict(flap=-0.3, tilt=0.4, streak=2), dict(flap=0.4, tilt=0.2)]
    sp["hurt"] = [dict(flap=0.9, tilt=-0.5, dx=-1, squint=True), dict(flap=0.4, tilt=-0.3, dx=-1, squint=True)]
    return sp


def draw_sludge(c, s, p):
    """Sewer spitter: slime blob with a toxic core and a gaping mouth."""
    pal = c.pal
    u = s["u"]
    C, G = c.C + p.get("dx", 0), c.G
    sq = p.get("squash", 0.0)  # + = flatter, - = taller
    w = s["w"] * u * (1 + sq * 0.25)
    h = s["h"] * u * (1 - sq * 0.25) * p.get("swell", 1.0)
    lift = p.get("lift", 0) * u
    cy = G - h / 2 - lift
    c.ell((C, cy), w / 2, h / 2, pal["base"])
    # polish: organic shape (was a rectangle): bottom puddle + lumps on top instead of straight sides
    c.ell((C, G - lift - h * 0.12), w * 0.5, h * 0.16, pal["base"])
    c.ell((C, cy + h * 0.2), w * 0.5, h * 0.32, pal["base"])
    c.ell((C - w * 0.22, cy - h * 0.42), w * 0.14, h * 0.12, pal["base"])
    c.ell((C + w * 0.1, cy - h * 0.46), w * 0.1, h * 0.09, pal["base"])
    c.ell((C - w * 0.12, cy + h * 0.12), w * 0.3, h * 0.28, pal["shade"])
    # drips
    for k in (-0.3, 0.15):
        c.seg((C + w * k, G - lift), (C + w * k, G - lift - 1), 1, pal["light"])
    c.ell((C - w * 0.2, cy - h * 0.25), max(1, w * 0.08), max(1, h * 0.06), lighter(pal["light"], 0.3))
    # mouth
    mo = p.get("mouth", 0.3)
    mx = C + w * 0.32
    c.ell((mx, cy + h * 0.1), w * 0.13, max(1, h * 0.12 * mo + 0.5), pal["out"])
    if p.get("glob"):
        g = (mx + w * 0.3 + p["glob"] * u, cy + h * 0.05)
        c.ell(g, 1.5 * u, 1.5 * u, pal["light"], c.f)
        c.glow(g, None, 1.0)
    c.glow((C - w * 0.05, cy + h * 0.15), None, 1.0 + p.get("glow", 0))  # toxic core (weak spot)
    c.glow((C + w * 0.18, cy - h * 0.18), rgb("fff6b0"), 0.9 + p.get("glow", 0) * 0.5)  # eye
    if p.get("squint"):
        c.glows.pop()


def sludge_poses(s):
    sp = {}
    sp["idle"] = [dict(squash=[0, 0.15, 0.3, 0.15][f]) for f in range(4)]
    sp["walk"] = [dict(squash=[0.4, 0.0, -0.3, -0.2, 0.0, 0.3][f], lift=[0, 1, 2, 2, 1, 0][f]) for f in range(6)]
    sp["telegraph"] = [dict(swell=1.0 + 0.12 * k, squash=-0.3 * k, mouth=0.3 + 0.7 * k, glow=1.2 * k, dx=(1 if f == 3 else 0))
                       for f, k in enumerate([0.33, 0.66, 1, 1])]
    sp["attack"] = [dict(squash=0.5, mouth=1.4, glob=1, glow=1.0), dict(squash=0.35, mouth=1.0, glob=4),
                    dict(squash=0.15, mouth=0.6), dict(squash=0.0, mouth=0.4)]
    sp["hurt"] = [dict(squash=0.6, dx=-1, mouth=0.8, squint=True), dict(squash=0.3, dx=-1, mouth=0.5, squint=True)]
    return sp


def draw_sentry(c, s, p):
    """Clockwork turret base: legs/tripod, gear, brass dome with an aiming eye (barrel is a separate sprite)."""
    pal = c.pal
    u = s["u"]
    C, G = c.C + p.get("dx", 0), c.G
    rec = p.get("recoil", 0)
    # tripod
    for k in (-1, 1):
        c.seg((C, G - 5 * u), (C + k * 6 * u, G), max(1, round(1.5 * u)), pal["metal_d"])
    c.d.rectangle([round(C - 6 * u), round(G - 2 * u), round(C + 6 * u), round(G)], fill=pal["shade"])
    # gear
    gc = (C - 2 * u, G - 7 * u)
    rot = p.get("spin", 0.0)
    for i in range(6):
        a = rot + i * math.pi / 3
        c.seg(gc, add(gc, a, 4.5 * u), max(1, round(1.5 * u)), pal["metal"])
    c.ell(gc, 3.2 * u, 3.2 * u, pal["metal_d"])
    # dome
    dc = (C - rec * u, G - 10 * u + p.get("bob", 0))
    c.ell(dc, 6 * u, 5 * u, pal["base"])
    c.d.rectangle([round(dc[0] - 6 * u), round(dc[1]), round(dc[0] + 6 * u), round(dc[1] + 3 * u)], fill=pal["base"])
    c.seg((dc[0] - 6 * u, dc[1] + 1 * u), (dc[0] + 6 * u, dc[1] + 1 * u), 1, pal["shade"])
    for k in (-3, 0, 3):
        c.d.point(R((dc[0] + k * u, dc[1] + 2 * u)), fill=pal["light"])
    eye = (dc[0] + 3 * u, dc[1] - 1 * u)
    c.ell(eye, 2 * u, 2 * u, pal["out"])
    if not p.get("squint"):
        c.glow(eye, None, 1.0 + p.get("glow", 0))


def sentry_poses(s):
    sp = {}
    sp["idle"] = [dict(spin=f * 0.26, bob=[0, 0, 1, 1][f]) for f in range(4)]
    sp["walk"] = [dict(spin=f * 0.5, bob=f % 2) for f in range(6)]
    sp["telegraph"] = [dict(spin=f * 0.9, glow=1.3 * k, dx=(1 if f == 3 else 0)) for f, k in enumerate([0.33, 0.66, 1, 1])]
    sp["attack"] = [dict(spin=0.3, recoil=2, glow=1.5), dict(spin=0.8, recoil=1, glow=1.0), dict(spin=1.3, recoil=1, glow=1.2), dict(spin=1.8, glow=0.6)]
    sp["hurt"] = [dict(spin=0, dx=-1, squint=True, bob=1), dict(spin=0.1, dx=-1, squint=True)]
    return sp


# ------------------------------------------------------------------ character specs

def humanoid(H, u=1.0, **kw):
    """Default proportions for a figure H px tall (feet to top of head)."""
    head_r = kw.pop("head_r", max(2.0, H * 0.12))
    leg = kw.pop("leg", H * 0.40)
    torso = kw.pop("torso", H - leg - head_r * 1.85)
    d = dict(kind="humanoid", u=u, head_r=head_r, leg=leg, torso=torso, arm=kw.pop("arm", H * 0.38),
             sw=kw.pop("sw", H * 0.42), hw=kw.pop("hw", H * 0.3), lw=kw.pop("lw", max(2, round(H * 0.11))),
             aw=kw.pop("aw", max(2, round(H * 0.09))))
    d.update(kw)
    return d


CHARS = {
    # ---------------- enemies (32x32 frames; brute 64x64) ----------------
    "walker": dict(cat="enemies", F=32, pal="prison", hurt=(14, 18), style="melee",
                   spec=humanoid(17, head="zombie", hunch=0.22, weapon="sword", wlen=8, eyes=1, body_col=rgb("5a3a3a"),
                                 leg_col=rgb("3a3448"), head_fwd=1.5)),
    "archer": dict(cat="enemies", F=32, pal="prison", hurt=(12, 18), style="bow",
                   spec=humanoid(18, head="hood", weapon="bow", wlen=11, eyes=2, cape=rgb("2a2e40"), sw=7, hw=6)),
    "brute": dict(cat="enemies", F=64, pal="prison", hurt=(22, 26), style="heavy",
                  spec=humanoid(25, u=1.3, head="helm", head_r=3.2, sw=15, hw=12, leg=8, lw=4, aw=4, arm=11, belly=True,
                                weapon="club", wlen=14, idle_wa=0.15, pads=3, eyes=1, hunch=0.25, head_fwd=3)),
    "flyer": dict(cat="enemies", F=32, pal="prison", hurt=(14, 14), style="flyer", flyer=True,
                  spec=dict(kind="flyer", u=1.0, r=4.5, wing=10,
                            # polish: lighter body + purple membrane so it reads on the dark prison walls
                            body_col=rgb("6a6e8a"), wing_col=rgb("5a3e6a"), bone_col=rgb("a8a0c0"))),
    "ghoul": dict(cat="enemies", F=32, pal="catacombs", hurt=(16, 32), style="claws",
                  spec=humanoid(28, head="beast", hunch=0.2, weapon="claws", eyes=2, sw=10, hw=8, spikes=3,
                                head_fwd=1, arm=11)),
    "lurker": dict(cat="enemies", F=32, pal="catacombs", hurt=(14, 18), style="claws",
                   spec=humanoid(17, head="hood", hunch=0.4, weapon="claws", eyes=2, body_col=rgb("1e2a2c"),
                                 head_col=rgb("1e2a2c"), cape=rgb("141c1e"), sw=8, hw=6, eye_col=rgb("ffe066"), arm=8)),
    "bone_revenant": dict(cat="enemies", F=32, pal="ossuary", hurt=(16, 32), style="melee",
                          spec=humanoid(29, head="skull", weapon="sword", wlen=10, idle_fa=0.3, idle_wa=0.1, ribs=True, sw=10, hw=6, lw=2, aw=2,
                                        core=rgb("be78ff"), belt=False, body_col=rgb("b4aa8c"))),
    "penitent": dict(cat="enemies", F=32, pal="cathedral", hurt=(16, 32), style="caster",
                     spec=humanoid(25, head="capirote", robe=13, eyes=2, core=rgb("ffb45a"), sw=10, hw=8,
                                   arm=9, head_r=3)),
    "sludge_spitter": dict(cat="enemies", F=32, pal="sewers", hurt=(12, 14), style="sludge",
                           spec=dict(kind="sludge", u=1.0, w=12, h=12)),
    "sapper": dict(cat="enemies", F=32, pal="mine", hurt=(12, 16), style="bomb",
                   spec=humanoid(15, head="helm", head_r=3, weapon="bomb", hunch=0.1, sw=7, hw=6, lw=2, aw=2,
                                 eyes=1, idle_fa=0.4, idle_wa=0.3, crown=rgb("e6c078"))),
    "frost_archer": dict(cat="enemies", F=32, pal="frost", hurt=(12, 18), style="bow",
                         spec=humanoid(18, head="hood", weapon="bow", wlen=11, eyes=2, cape=rgb("e6f0ff"), sw=7, hw=6,
                                       wglow=rgb("b4faff"))),
    "clockwork_sentry": dict(cat="enemies", F=32, pal="clock", hurt=(16, 16), style="sentry",
                             spec=dict(kind="sentry", u=1.0)),
    "ember_knight": dict(cat="enemies", F=32, pal="ash", hurt=(16, 32), style="melee",
                         spec=humanoid(29, head="helm", horns=True, weapon="sword", wlen=11, idle_wa=0.15, wglow=rgb("ff8a2a"), sw=11, hw=9,
                                       pads=2, eyes=1, core=rgb("ff7828"), cape=rgb("5a1418"))),
    # ---------------- bosses (64x64; final boss Ash King 128x128) ----------------
    "warden": dict(cat="bosses", F=64, pal="prison", hurt=(28, 34), style="shield",
                   spec=humanoid(34, u=1.3, head="helm", head_r=4, horns=True, weapon="shield", wlen=20, weapon_b="chain",
                                 wlen_b=12, sw=18, hw=13, lw=4, aw=4, arm=13, pads=3.5, eyes=1, cape=rgb("3a2028"),
                                 core=rgb("ff5a3c"))),
    "keeper": dict(cat="bosses", F=64, pal="cathedral", hurt=(40, 48), style="melee",
                   spec=humanoid(48, u=1.6, head="hood", head_r=5.5, robe=34, weapon="staff", wlen=30, wglow=rgb("ffe6b4"),
                                 sw=24, hw=18, aw=4, arm=17, eyes=2, crown=rgb("e6c078"), idle_wa=2.9, belt=True)),
    "frost_colossus": dict(cat="bosses", F=64, pal="frost", hurt=(56, 62), style="heavy",
                           spec=humanoid(54, u=1.8, head="helm", head_r=5, leg=18, sw=30, hw=22, lw=7, aw=7, arm=20,
                                         weapon="hammer", wlen=16, idle_wa=0.1, spikes=4, spike_col=rgb("c8f4ff"),
                                         core=rgb("78f0ff"), eyes=1, hunch=0.18, head_fwd=4, pads=4, cracks=rgb("b4faff"),
                                         pad_col=rgb("c8e6ff"))),
    "ash_king": dict(cat="bosses", F=128, pal="ash", hurt=(56, 62), style="melee",
                     spec=humanoid(70, u=2.0, head="helm", head_r=6.5, crown=rgb("ffb43c"), weapon="greatsword", wlen=40, cracks=rgb("ff9a3a"),
                                   wglow=rgb("ff8a2a"), sw=30, hw=20, lw=7, aw=6, arm=24, cape=rgb("6a1418"), pads=5,
                                   core=rgb("ffc850"), eyes=1, idle_wa=0.35, pad_col=rgb("5a5058"))),
    # ---------------- NPCs (32x32; merchant 64x64) ----------------
    "old_keeper": dict(cat="npcs", F=32, pal="hub", hurt=None, style="talker", npc=True,
                       spec=humanoid(22, head="hood", robe=12, weapon="staff", wlen=16, wglow=rgb("ffd27a"), weapon_b="lantern",
                                     eyes=1, eye_col=rgb("ffe8a0"), beard=rgb("d8d0c0"), hunch=0.15, body_col=rgb("4a3a5a"),
                                     head_col=rgb("4a3a5a"), idle_wa=2.95)),
    "blacksmith": dict(cat="npcs", F=32, pal="hub", hurt=None, style="talker", npc=True,
                       spec=humanoid(22, head="bare", weapon="hammer_tool", wlen=8, sw=12, hw=9, lw=3, aw=3, belly=True,
                                     apron=rgb("4a3424"), beard=rgb("8a4a2a"), skin=rgb("c8946c"), body_col=rgb("7a5a48"),
                                     eyes=1, eye_col=rgb("2a1a10"), hair=rgb("3a2418"))),
    "collector": dict(cat="npcs", F=32, pal="hub", hurt=None, style="talker", npc=True,
                      spec=humanoid(24, head="hood", hunch=0.3, pack=(4, 5), jars=3, jar_glow=rgb("7affc8"), sw=8, hw=7,
                                    body_col=rgb("3a3048"), head_col=rgb("3a3048"), eyes=2, eye_col=rgb("7affc8"),
                                    pack_col=rgb("6a4a30"), cape=rgb("2a2236"))),
    "merchant": dict(cat="npcs", F=64, pal="hub", hurt=None, style="talker", npc=True,
                     spec=humanoid(42, u=1.6, head="bare", head_r=5, hat=rgb("5a2a3a"), hat_band=rgb("ffc878"),
                                   beard=rgb("6a4a3a"), belly=True, sw=20, hw=17, lw=5, aw=4, arm=15,
                                   body_col=rgb("7a3a4a"), apron=rgb("b89a6a"), skin=rgb("d2a888"), weapon="lantern",
                                   weapon_b=None, eyes=1, eye_col=rgb("2a1a10"), cape=rgb("3a4a6a"))),
}


# ------------------------------------------------------------------ rendering

def render_pose(ch, pose):
    pal = PAL[ch["pal"]]
    s = ch["spec"]
    c = Ctx(ch["F"], pal)
    kind = s["kind"]
    if kind == "humanoid":
        draw_humanoid(c, s, pose)
    elif kind == "flyer":
        draw_flyer(c, s, pose)
    elif kind == "sludge":
        draw_sludge(c, s, pose)
    elif kind == "sentry":
        draw_sentry(c, s, pose)
    return c.finish()


def poses_for(ch):
    s = ch["spec"]
    st = ch["style"]
    if st == "flyer":
        return flyer_poses(s)
    if st == "sludge":
        return sludge_poses(s)
    if st == "sentry":
        return sentry_poses(s)
    return humanoid_poses(s, st)


def death_frames(ch, hurt_img, n=6):
    """Generic death: topple backwards around the feet, then crumble into ash/embers."""
    F = ch["F"]
    pal = PAL[ch["pal"]]
    C = F
    G = F + F // 2 - 2
    rnd = random.Random(zlib.crc32(ch["id"].encode()))
    out = []
    flyer = ch.get("flyer")
    angles = [12, 30, 55, 80, 88, 90]
    for k in range(n):
        if flyer:
            img = hurt_img.rotate(-angles[k] * 2, center=(C, G - F // 2), resample=Image.NEAREST)
            shifted = Image.new("RGBA", img.size, (0, 0, 0, 0))
            shifted.alpha_composite(img, (0, min(F // 2 - 4, k * k)))
            img = shifted
        else:
            img = hurt_img.rotate(angles[k], center=(C, G), resample=Image.NEAREST)
        if k >= 3:
            px = img.load()
            p_gone = [0, 0, 0, 0.3, 0.6, 0.85][k]
            S = img.size[0]
            ember = pal["rim"]
            for x in range(S):
                for y in range(S):
                    if px[x, y][3] == 0:
                        continue
                    r = rnd.random()
                    if r < p_gone:
                        px[x, y] = (0, 0, 0, 0)
                        if rnd.random() < 0.08:
                            ny = y - rnd.randint(1, 3 + k)
                            if 0 <= ny < S:
                                px[x, ny] = ember[:3] + (200,)
                    else:
                        px[x, y] = mix(px[x, y], pal["out"], 0.2 * (k - 2))[:3] + (px[x, y][3],)
        out.append(img)
    return out


def build(ch_id, check_only=False):
    ch = dict(CHARS[ch_id])
    ch["id"] = ch_id
    F = ch["F"]
    sp = poses_for(ch)
    walk_name = "fly" if ch.get("flyer") else "walk"
    wanted = NPC_ANIMS if ch.get("npc") else ["idle", walk_name, "telegraph", "attack", "hurt", "death"]
    frames = {}
    for a in wanted:
        if a == "death":
            continue
        key = a
        frames[a] = [render_pose(ch, q) for q in sp[key]]
    if "death" in wanted:
        frames["death"] = death_frames(ch, frames["hurt"][0])
    # alignment from idle frame 0: feet on the bottom row (flyers: bbox centred)
    bb = frames["idle"][0].getbbox()
    if ch.get("flyer"):
        cy = (bb[1] + bb[3]) / 2.0
        oy = int(round(cy - F / 2.0))
    else:
        oy = bb[3] - F
    ox = F // 2
    # report: idle frame 0 visible rect vs hurtbox
    vis_w = bb[2] - bb[0]
    vis_h = bb[3] - bb[1]
    vx0 = bb[0] - F  # relative to centre
    msg = "%-17s F=%-3d idle vis %dx%d (x %d..%d)" % (ch_id, F, vis_w, vis_h, vx0, vx0 + vis_w)
    ok = True
    if ch.get("hurt"):
        hw, hh = ch["hurt"]
        ix = min(vx0 + vis_w, hw / 2) - max(vx0, -hw / 2)
        iy = min(vis_h, hh)
        ok = ix >= vis_w * 0.72 and iy >= vis_h * 0.72
        msg += "  hurt %dx%d -> %s" % (hw, hh, "ok" if ok else "TOO BIG")
    print(msg)
    if check_only:
        return ok
    sheet = Image.new("RGBA", (COLS * F, ROWS * F), (0, 0, 0, 0))
    meta = []
    for name, row, n, fps, loop in ANIMS:
        key = name
        if name == "walk" and ch.get("flyer"):
            key = "fly"
        if key not in frames:
            continue
        imgs = frames[key]
        for i, img in enumerate(imgs[:COLS]):
            crop = img.crop((ox, oy, ox + F, oy + F))
            sheet.alpha_composite(crop, (i * F, row * F))
        meta.append((key, row, len(imgs), fps, loop))
    cat = ch["cat"]
    png_rel = "assets/sprites/%s/%s.png" % (cat, ch_id)
    tres_rel = "assets/sprites/%s/%s.tres" % (cat, ch_id)
    os.makedirs(os.path.join(ROOT, os.path.dirname(png_rel)), exist_ok=True)
    sheet.save(os.path.join(ROOT, png_rel))
    write_frames(os.path.join(ROOT, tres_rel), "res://" + png_rel, F, meta)
    return ok


def write_frames(path, tex_path, F, meta):
    lines = ['[gd_resource type="SpriteFrames" format=3]', "",
             '[ext_resource type="Texture2D" path="%s" id="1_sheet"]' % tex_path, ""]
    anims = []
    for m in meta:
        name, row, n, fps, loop = m[:5]
        col0 = m[5] if len(m) > 5 else 0  # G1 player sheet: two animations per row
        refs = []
        for i in range(n):
            sid = "%s_%d" % (name, i)
            lines += ['[sub_resource type="AtlasTexture" id="%s"]' % sid, 'atlas = ExtResource("1_sheet")',
                      "region = Rect2(%d, %d, %d, %d)" % ((col0 + i) * F, row * F, F, F), ""]
            refs.append('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % sid)
        anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}'
                     % (", ".join(refs), "true" if loop else "false", name, fps))
    lines += ["[resource]", "animations = [%s]" % ", ".join(anims), ""]
    with open(path, "w") as fh:
        fh.write("\n".join(lines))


# ------------------------------------------------------------------ props (stall, sentry barrel, ember shield)

def build_stall():
    """Merchant stall 128x128 (decorative): awning, posts, counter with goods, sacks, hanging lantern.
    Merchant stands at x=64 (centre), the counter is on his left, the open side faces the pedestals (right)."""
    pal = PAL["hub"]
    S = 128
    c = Ctx(64, pal)  # 128x128 canvas
    d = c.d
    G = S - 2
    wood, wood_d = pal["wood"], darker(pal["wood"], 0.35)
    # back wall / shelf behind the merchant
    d.rectangle([22, G - 62, 104, G - 58], fill=wood_d)
    d.rectangle([24, G - 40, 102, G - 38], fill=wood_d)
    for x, col in ((30, rgb("a83a3a")), (40, rgb("3a7a5a")), (50, rgb("c8a03a")), (84, rgb("5a5aa8")), (94, rgb("a83a3a"))):
        d.rectangle([x, G - 48, x + 5, G - 41], fill=col)
        d.rectangle([x + 1, G - 50, x + 4, G - 48], fill=darker(col, 0.3))
    # posts
    for x in (14, 110):
        d.rectangle([x, G - 84, x + 3, G], fill=wood)
        d.rectangle([x, G - 84, x + 1, G], fill=lighter(wood, 0.15))
    # awning (striped canopy, scalloped edge)
    top, bot = G - 98, G - 80
    d.polygon([(6, bot), (122, bot), (112, top), (16, top)], fill=rgb("7a2a34"))
    for i in range(8):
        x0 = 8 + i * 14
        if i % 2 == 0:
            d.polygon([(x0, bot), (x0 + 14, bot), (x0 + 13, top), (x0 + 2, top)], fill=rgb("d8c8a0"))
    for i in range(9):
        x0 = 6 + i * 13
        d.pieslice([x0, bot - 4, x0 + 13, bot + 6], 0, 180, fill=rgb("d8c8a0") if i % 2 else rgb("7a2a34"))
    d.rectangle([10, top - 2, 118, top + 1], fill=wood_d)
    # hanging lantern on the right post
    d.line([(104, bot + 4), (104, bot + 12)], fill=pal["metal_d"], width=1)
    d.rectangle([101, bot + 12, 107, bot + 20], fill=pal["metal_d"])
    c.glow((104, bot + 16), rgb("ffd27a"), 1.6)
    # counter on the left side
    d.rectangle([4, G - 22, 48, G], fill=wood)
    d.rectangle([2, G - 25, 50, G - 21], fill=lighter(wood, 0.1))
    for y in (G - 15, G - 8):
        d.line([(6, y), (46, y)], fill=wood_d, width=1)
    # goods on the counter: potions, coins, a scroll
    for x, col in ((8, rgb("c83a3a")), (15, rgb("3a9ac8")), (22, rgb("6ac83a"))):
        d.rectangle([x, G - 31, x + 4, G - 26], fill=col)
        d.rectangle([x + 1, G - 33, x + 3, G - 31], fill=pal["metal"])
        c.glow((x + 2, G - 29), col, 0.6)
    c.ell((36, G - 27), 5, 2, rgb("e6c050"))
    c.ell((36, G - 29), 3, 1.5, rgb("ffe08a"))
    d.rectangle([42, G - 30, 48, G - 26], fill=rgb("e8dcc0"))
    # sacks + crate on the right
    d.rectangle([92, G - 14, 108, G], fill=wood_d)
    d.line([(92, G - 7), (108, G - 7)], fill=wood, width=1)
    for cx, w, h in ((116, 9, 14), (84, 7, 10)):
        c.ell((cx, G - h / 2), w / 2 + 1, h / 2, rgb("a08a5a"))
        c.ell((cx, G - h + 1), 2, 1.5, rgb("6a5a3a"))
    img = c.finish()
    out = img.crop((0, 0, S, S))
    path = os.path.join(ROOT, "assets/sprites/props/merchant_stall.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out.save(path)
    print("merchant_stall    128x128 prop")


def build_small_props():
    # sentry barrel 8x4
    pal = PAL["clock"]
    img = Image.new("RGBA", (8, 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 7, 3], fill=pal["out"])
    d.rectangle([0, 1, 6, 2], fill=pal["metal"])
    d.point((7, 1), fill=pal["glow"])
    d.point((7, 2), fill=pal["glow"])
    d.line([(2, 1), (2, 2)], fill=pal["base"])
    img.save(os.path.join(ROOT, "assets/sprites/enemies/clockwork_sentry_barrel.png"))
    # ember knight tower shield 4x16
    pal = PAL["ash"]
    img = Image.new("RGBA", (4, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 3, 15], fill=pal["out"])
    d.rectangle([1, 1, 2, 14], fill=pal["metal_d"])
    d.line([(1, 1), (1, 14)], fill=pal["metal"])
    d.point((2, 7), fill=pal["rim"])
    d.point((2, 8), fill=pal["glow"])
    img.save(os.path.join(ROOT, "assets/sprites/enemies/ember_shield.png"))


def main(argv):
    check = "--check" in argv
    ids = [a for a in argv if not a.startswith("--")] or list(CHARS.keys())
    bad = []
    for i in ids:
        if i == "merchant_stall":
            build_stall()
            continue
        if i == "player":
            build_player(check)
            continue
        if not build(i, check):
            bad.append(i)
    if not check and len(ids) == len(CHARS):
        build_stall()
        build_small_props()
    if bad:
        print("WARNING: idle sprite larger than hurtbox/0.72:", ", ".join(bad))


# ------------------------------------------------------------------ G1 player

# Sheet 512x512 = 16 columns x 16 rows of 32x32. Row r holds two animations: cols 0-7 and cols 8-15.
# name, row, col0, frames, fps, loop
PLAYER_ANIMS = [
    ("idle", 0, 0, 4, 6.0, True), ("run", 0, 8, 6, 12.0, True),
    ("jump", 1, 0, 2, 10.0, False), ("fall", 1, 8, 2, 8.0, True),
    ("land", 2, 0, 2, 14.0, False), ("dash", 2, 8, 3, 20.0, False),
    ("attack_1", 3, 0, 4, 18.0, False), ("attack_2", 3, 8, 4, 18.0, False),
    ("attack_3", 4, 0, 4, 14.0, False), ("heavy_windup", 4, 8, 4, 12.0, False),
    ("heavy", 5, 0, 4, 14.0, False), ("slam", 5, 8, 2, 12.0, True),
    ("block", 6, 0, 2, 4.0, True), ("parry", 6, 8, 3, 16.0, False),
    ("drink", 7, 0, 4, 8.0, True), ("hurt", 7, 8, 2, 10.0, False),
    ("death", 8, 0, 6, 10.0, False), ("thrust", 8, 8, 4, 18.0, False),
]
PLAYER = dict(id="player", cat="player", F=32, pal="hero", hurt=(10, 18), style="player",
              # Playtest: player drawn ~20% bigger (was H 19, sw 8, hw 6, arm 7, head_r 3.0, flame 4.5). Hitbox unchanged.
              spec=humanoid(23, head="hood", eyes=2, eye_col=rgb("ffe6a0"), flame=rgb("ff8a2a"), flame_len=4.0,
                            sw=10, hw=7, lw=3, aw=2, arm=8.5, head_r=3.6, body_col=rgb("343a5e"), head_col=rgb("2a2e4c"),
                            leg_col=rgb("262a3e"), boot=rgb("4a3428"), belt_col=rgb("6a4a2a"),
                            # Playtest 2: no cape (back flaps), hood peak upright instead of swept back
                            hood_tip=1.02, hood_len=1.6, flame_sweep=0.0, no_back_arm=True,
                            hood_round=True, flame_upright=True))
PAL["hero"] = {n: rgb(c) for n, c in dict(out="0c0a14", base="343a5e", shade="22263e", light="5a628e", rim="5ee0d0",
                                           glow="ffb43c", metal="9a9aa8", metal_d="55556a", skin="c8a088",
                                           cloth="a8382a", wood="6a4a2a").items()}


def player_poses(s):
    """{anim: [pose, ...]} for the player. No weapon is drawn: S1 HeldWeapons puts the real one in the hand."""
    leg = s["leg"]
    base = dict(ua=0.1, fa=0.6, ub=-0.15, fb_=0.15)
    sp = {}
    sp["idle"] = [dict(base, bob=[0, 0, 1, 1][f], cape=[0, 0.5, 1, 0.5][f], t=f * 0.8,
                       ua=base["ua"] + [0, 0.04, 0.08, 0.04][f]) for f in range(4)]
    run = []
    stride, lift = leg * 1.1, leg * 0.35
    for f in range(6):
        ph = f / 6.0 * 2 * math.pi
        fx_ = math.sin(ph) * stride * 0.5
        run.append(dict(ff=(fx_, max(0.0, math.cos(ph)) * lift), fb=(-fx_, max(0.0, -math.cos(ph)) * lift),
                        bob=-1 if f % 3 == 1 else 0, cape=2.0 + math.sin(ph) * 0.6, lean=0.22, t=f * 1.1,
                        ua=0.6 - math.sin(ph) * 0.5, fa=1.3 - math.sin(ph) * 0.4, ub=-0.2 + math.sin(ph) * 0.6,
                        fb_=0.3 + math.sin(ph) * 0.4, flame_bend=0.4))
    sp["run"] = run
    sp["jump"] = [dict(ff=(2, 4), fb=(-2, 2), lean=0.05, ua=-0.4, fa=0.3, ub=-0.7, fb_=-0.3, cape=-1, t=0, flame_bend=-0.3),
                  dict(ff=(3, 5), fb=(-1, 4), lean=0.1, ua=-0.2, fa=0.6, ub=-0.5, fb_=0.0, cape=-0.5, t=1, flame_bend=-0.3)]
    sp["fall"] = [dict(ff=(2, 2), fb=(-3, 3), lean=-0.05, ua=2.2, fa=2.5, ub=-2.0, fb_=-2.3, cape=1.5, t=f * 1.5,
                       flame_bend=-0.6, flame=1.3) for f in range(2)]
    sp["land"] = [dict(base, crouch=3, ff=(3, 0), fb=(-3, 0), lean=0.15, ua=0.9, fa=1.2, cape=1.5),
                  dict(base, crouch=1.5, ff=(2, 0), fb=(-2, 0), lean=0.08, cape=0.8)]
    sp["dash"] = [dict(lean=0.55, crouch=1, ff=(5, 1), fb=(-5, 2), ua=-1.0, fa=-0.7, ub=-1.2, fb_=-0.9, cape=3.0,
                       trail=a, t=f, flame_bend=0.9, flame=0.8) for f, a in enumerate([0.9, 0.7, 0.4])]
    lunge = (leg * 0.5, 0)
    sp["attack_1"] = [dict(ua=-0.6, fa=-0.9, ub=0.3, fb_=0.5, lean=-0.1, crouch=1),
                      dict(ua=1.5, fa=1.6, ub=-0.4, fb_=-0.2, lean=0.25, ff=lunge, smear=(3.7, 1.5, 0.85)),
                      dict(ua=1.0, fa=0.8, ub=-0.3, fb_=0.0, lean=0.2, ff=lunge, smear=(2.4, 0.9, 0.4)),
                      dict(base, lean=0.05)]
    sp["attack_2"] = [dict(ua=1.0, fa=0.6, ub=-0.3, fb_=0.0, lean=0.1, crouch=1.5),
                      dict(ua=2.5, fa=2.8, ub=-0.6, fb_=-0.3, lean=-0.1, ff=lunge, smear=(0.9, 2.9, 0.85)),
                      dict(ua=2.7, fa=3.0, ub=-0.5, fb_=-0.2, lean=-0.12, ff=lunge, smear=(1.9, 3.0, 0.4)),
                      dict(base, lean=0.0)]
    # Playtest 2: stab for spears/rapiers/daggers (no swing smear; the thrust streak is a separate sprite)
    sp["thrust"] = [dict(ua=1.1, fa=0.7, ub=-0.3, fb_=0.0, lean=-0.08, crouch=1.5, fb=(-leg * 0.3, 0)),
                    dict(ua=1.57, fa=1.57, ub=-0.6, fb_=-0.4, lean=0.3, crouch=1, ff=(leg * 0.8, 0), fb=(-leg * 0.4, 0)),
                    dict(ua=1.5, fa=1.5, ub=-0.5, fb_=-0.3, lean=0.25, crouch=1, ff=(leg * 0.8, 0), fb=(-leg * 0.4, 0)),
                    dict(base, lean=0.08)]
    sp["attack_3"] = [dict(ua=2.9, fa=3.1, ub=2.4, fb_=2.8, lean=-0.25, crouch=1.5, glow=0.6),
                      dict(ua=1.6, fa=1.5, ub=1.4, fb_=1.3, lean=0.35, crouch=1, ff=(leg * 0.7, 0), smear=(3.4, 1.0, 0.95), glow=0.8),
                      dict(ua=1.0, fa=0.7, ub=0.9, fb_=0.7, lean=0.3, crouch=2, ff=(leg * 0.7, 0), smear=(2.0, 0.7, 0.45)),
                      dict(base, lean=0.1, crouch=0.5)]
    sp["heavy_windup"] = [dict(ua=-0.8 - 1.8 * k, fa=-1.0 - 2.0 * k, ub=0.4 + 0.6 * k, fb_=0.6 + 0.8 * k,
                               lean=-0.28 * k, crouch=2.5 * k, glow=1.2 * k, ff=(leg * 0.35, 0), fb=(-leg * 0.35, 0),
                               cape=-1, t=f, flame=1.0 + 0.4 * k, dx=(1 if f == 3 else 0))
                          for f, k in enumerate([0.3, 0.6, 0.9, 1.0])]
    hl = (leg * 0.8, 0)
    sp["heavy"] = [dict(ua=1.6, fa=1.7, ub=1.2, fb_=1.4, lean=0.45, crouch=2, ff=hl, smear=(4.0, 1.4, 1.0), glow=1.0),
                   dict(ua=1.2, fa=1.0, ub=1.0, fb_=0.9, lean=0.4, crouch=2.5, ff=hl, smear=(2.6, 0.8, 0.6), glow=0.6),
                   dict(ua=0.8, fa=0.6, ub=0.6, fb_=0.5, lean=0.3, crouch=2, ff=hl),
                   dict(base, lean=0.12, crouch=1)]
    sp["slam"] = [dict(ua=0.15, fa=0.05, ub=-0.1, fb_=0.0, ff=(3, 6), fb=(-2, 5), lean=0.05, vtrail=a, cape=-2,
                       flame_bend=-1.2, flame=1.4, t=f * 2, glow=0.5) for f, a in enumerate([0.9, 0.6])]
    sp["block"] = [dict(ua=1.3, fa=2.3, ub=-0.3, fb_=0.0, lean=-0.05, crouch=1.2 + 0.4 * f, ff=(3, 0), fb=(-3, 0),
                        t=f) for f in range(2)]
    sp["parry"] = [dict(ua=1.7, fa=2.0, ub=-0.5, fb_=-0.2, lean=0.2, crouch=1, ff=lunge, glow=1.5, streak=(1.9, 4)),
                   dict(ua=1.5, fa=1.7, ub=-0.4, fb_=-0.1, lean=0.15, crouch=1, ff=lunge, glow=0.8),
                   dict(base, lean=0.05)]
    sp["drink"] = [dict(ua=0.9 + 0.1 * (f % 2), fa=2.7, ub=-0.2, fb_=0.1, lean=-0.18 - 0.04 * (f % 2), flask=True,
                        bob=[0, 0, 1, 1][f], t=f) for f in range(4)]
    sp["hurt"] = [dict(ua=-0.8, fa=-0.3, ub=-1.0, fb_=-0.6, lean=-0.35, dx=-1, squint=True, crouch=1, cape=1.5),
                  dict(ua=-0.4, fa=0.2, ub=-0.6, fb_=-0.2, lean=-0.2, dx=-1, squint=True, cape=1)]
    for k in sp:
        for q in sp[k]:
            for key, val in base.items():
                q.setdefault(key, val)
            # Playtest 3: never lean back (the head bent backwards looked unnatural)
            q["lean"] = max(q.get("lean", 0.0), 0.0)
    return sp


def render_player_pose(pose):
    pal = PAL[PLAYER["pal"]]
    s = PLAYER["spec"]
    c = Ctx(PLAYER["F"], pal)
    hand = draw_humanoid(c, s, pose)
    if pose.get("flask"):  # green flask at the mouth
        q = add(hand, math.pi * 0.85, 1.5)
        c.d.rectangle([round(q[0] - 1), round(q[1] - 2), round(q[0] + 1), round(q[1] + 1)], fill=rgb("3aa85a"))
        c.glow(q, rgb("8aff9a"), 1.0)
    a = pose.get("trail")
    if a:  # dash afterimage streaks behind the body
        for k, (dy, ln) in enumerate(((-14, 9), (-9, 12), (-4, 8))):
            x0 = c.C - 5
            c.seg((x0, c.G + dy), (x0 - ln, c.G + dy), 1, lighter(pal["rim"], 0.3)[:3] + (int(200 * a) - k * 30,), c.f)
    a = pose.get("vtrail")
    if a:  # slam: speed lines above the head
        for dx, ln in ((-4, 6), (0, 9), (4, 6)):
            top = c.G - 22
            c.seg((c.C + dx, top), (c.C + dx, top - ln), 1, lighter(pal["glow"], 0.3)[:3] + (int(200 * a),), c.f)
    return c.finish(), hand


def build_player(check_only=False):
    ch = dict(PLAYER)
    F = ch["F"]
    sp = player_poses(ch["spec"])
    frames, hands = {}, {}
    for name, *_ in PLAYER_ANIMS:
        if name == "death":
            continue
        out = [render_player_pose(q) for q in sp[name]]
        frames[name] = [o[0] for o in out]
        hands[name] = [o[1] for o in out]
    frames["death"] = death_frames(ch, frames["hurt"][0])
    bb = frames["idle"][0].getbbox()
    oy = bb[3] - F
    ox = F // 2
    vis_w, vis_h = bb[2] - bb[0], bb[3] - bb[1]
    feet_y = oy + F  # canvas y of the frame's bottom edge
    h = hands["idle"][0]
    print("player            F=32  idle vis %dx%d (x %d..%d)  hand rel. feet (%.1f, %.1f)"
          % (vis_w, vis_h, bb[0] - F, bb[2] - F, h[0] - F, h[1] - feet_y))
    if check_only:
        return True
    sheet = Image.new("RGBA", (16 * F, 16 * F), (0, 0, 0, 0))
    meta = []
    for name, row, col0, n, fps, loop in PLAYER_ANIMS:
        imgs = frames[name][:8]
        for i, img in enumerate(imgs):
            sheet.alpha_composite(img.crop((ox, oy, ox + F, oy + F)), ((col0 + i) * F, row * F))
        meta.append((name, row, len(imgs), fps, loop, col0))
    png_rel = "assets/sprites/player/player.png"
    os.makedirs(os.path.join(ROOT, "assets/sprites/player"), exist_ok=True)
    sheet.save(os.path.join(ROOT, png_rel))
    write_frames(os.path.join(ROOT, "assets/sprites/player/player.tres"), "res://" + png_rel, F, meta)
    # Playtest 3: where the front hand is in every frame, in Player space (Sprite node at (0,-16), centred
    # 32x32 frame). HeldWeapons puts the weapon grip there, so the sword is always in the hand.
    import json
    anchors = {}
    for name, row, col0, n, fps, loop in PLAYER_ANIMS:
        if name in hands:
            anchors[name] = [[round(hx - ox - F / 2, 1), round(hy - oy - F / 2 - 16, 1)] for hx, hy in hands[name][:8]]
    with open(os.path.join(ROOT, "assets/sprites/player/hand_anchors.json"), "w") as f:
        json.dump(anchors, f, indent=0)
    return True


if __name__ == "__main__":
    main(sys.argv[1:])
