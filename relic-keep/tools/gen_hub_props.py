#!/usr/bin/env python3
"""FIX4 prop sprites: hub portals (stone archway + glowing swirl), level exit door, codex lectern.

Same look as the G2 characters (tools/gen_sprites.py): dark outline, 3-tone stone, warm wood,
light from the top-left. Every prop is its own PNG, so each one can be repainted by hand.

Usage (from relic-keep/):  python3 tools/gen_hub_props.py   then  godot --headless --path . --import

Outputs (all pow2):
    assets/sprites/hub/portal_arch.png      64x64   stone archway, untinted (feet = bottom row)
    assets/sprites/hub/portal_swirl.png    256x64   4 frames 64x64, white swirl -> tinted by Portal.tint
    assets/sprites/level/exit_door_frame.png 32x32  small stone door frame, untinted
    assets/sprites/level/exit_door_glow.png 128x32  4 frames 32x32, white swirl -> tinted locked/open/route
    assets/sprites/npcs/codex_lectern.png    32x32  wooden lectern with open book + candle
Swirls are white/grey with alpha on purpose: the colour comes from the scene's modulate.
"""
import math
import os

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


def rgb(h, a=255):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


OUT = rgb("0e0c16")
ST_L = rgb("8c90a8")
ST = rgb("5c6076")
ST_S = rgb("3a3d52")
ST_D = rgb("2a2c3c")
MORTAR = rgb("24263a")
MOSS = rgb("4c6a3a")
WOOD_L = rgb("9a6e44")
WOOD = rgb("6a4a30")
WOOD_S = rgb("452e1e")
PAGE = rgb("eee6cc")
PAGE_S = rgb("b8ac8c")
INK = rgb("5a4a5a")
COVER = rgb("6a2a3a")
WAX = rgb("e8dcc0")
FLAME = rgb("ffd27a")
FLAME_C = rgb("fff4d0")


GRIT = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(4))


def save(img, rel):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", rel, img.size)


def outline(img):
    """1px dark outline around every opaque pixel (on transparent neighbours)."""
    w, h = img.size
    src = img.copy()
    px = src.load()
    dst = img.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 255 and px[nx, ny] != OUT:
                    dst[x, y] = OUT
                    break


def arch(size, outer_w, outer_h, inner_w, inner_h, block=6, plinth=3):
    """Stone archway on a size x size canvas, centred, standing on the bottom row.
    Returns (image, inside(x, y) test for the opening)."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) / 2.0
    bottom = size - 1
    top = bottom - outer_h + 1
    ro = outer_w / 2.0
    ri = inner_w / 2.0
    ocy = top + ro  # centre of the outer round top
    icy = bottom - inner_h + 1 + ri

    def in_outer(x, y):
        if y < top or y > bottom or abs(x - cx) > ro:
            return False
        return y >= ocy or (x - cx) ** 2 + (y - ocy) ** 2 <= ro * ro

    def in_inner(x, y):
        if y > bottom - plinth or abs(x - cx) > ri:
            return False
        if y < bottom - inner_h + 1:
            return False
        return y >= icy or (x - cx) ** 2 + (y - icy) ** 2 <= ri * ri

    for y in range(size):
        for x in range(size):
            if not in_outer(x, y) or in_inner(x, y):
                continue
            # stone blocks: rings on the round part, courses on the legs
            if y < icy:
                ang = math.atan2(y - icy, x - cx)
                cell = int((ang + math.pi) / (math.pi / 7))
                rad = math.hypot(x - cx, y - icy)
                edge = abs(((ang + math.pi) / (math.pi / 7)) - round((ang + math.pi) / (math.pi / 7))) < 0.08
                c = ST if cell % 2 else ST_S
                if edge and rad > ri + 1:
                    c = MORTAR
            else:
                row = int((bottom - y) // block)
                off = (block // 2) if row % 2 else 0
                c = ST if row % 2 else ST_S
                if (bottom - y) % block == 0 or (x + off) % (block * 2) == 0:
                    c = MORTAR
            # light top-left, shade right
            if x < cx - ri - 1 and (x - cx + ro) < 2:
                c = ST_L
            elif x > cx + ri + 1 and (cx + ro - x) < 2:
                c = ST_D
            if y < ocy and (x - cx) ** 2 + (y - ocy) ** 2 > (ro - 1.6) ** 2 and x < cx:
                c = ST_L
            # inner rim shading
            if in_inner(x + 1, y) or in_inner(x, y + 1):
                c = ST_D
            if in_inner(x - 1, y):
                c = ST_S
            # polish: grit speckle on the block faces (ordered, so it stays crisp)
            if c in (ST, ST_S) and GRIT[y % 4][x % 4] == (x // 5 + y // 7) % 16:
                c = ST_D if (x + y) % 2 else ST_L
            px[x, y] = c
    # polish: moss creeping down the upper-left of the arch
    for x in range(size):
        for y in range(size):
            if px[x, y][3] and px[x, y] != MORTAR and x < cx - ri * 0.3 and y < ocy + 2 \
                    and (x * 7 + y * 3) % 3 == 0 and px[x, max(0, y - 1)][3] == 0:
                px[x, y] = MOSS
                if y + 1 < size and px[x, y + 1][3]:
                    px[x, y + 1] = mix(MOSS, ST_S, 0.5)
    # keystone
    k = max(2, int(outer_w / 10))
    for y in range(top - 1, int(top + k * 2.2)):
        for x in range(int(cx - k), int(cx + k) + 2):
            if 0 <= y < size and not in_inner(x, y):
                px[x, y] = ST_L if x <= cx else ST
    # plinth (wider base step)
    for y in range(bottom - plinth + 1, bottom + 1):
        for x in range(int(cx - ro - 1), int(cx + ro) + 2):
            if 0 <= x < size:
                px[x, y] = ST_L if y == bottom - plinth + 1 else (ST_S if x > cx else ST)
    # a few moss pixels at the foot
    for x, y in ((int(cx - ro + 1), bottom - plinth), (int(cx - ro + 2), bottom - plinth), (int(cx + ro - 2), bottom - plinth)):
        px[x, y] = MOSS
    outline(img)
    return img, in_inner


def swirl_frames(size, frames, inside, phase_turns=1.0, core=0.25):
    """White spiral (alpha) filling `inside`, one frame per rotation step."""
    sheet = Image.new("RGBA", (size * frames, size), (0, 0, 0, 0))
    px = sheet.load()
    pts = [(x, y) for y in range(size) for x in range(size) if inside(x, y)]
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    cx = (min(xs) + max(xs)) / 2.0
    cy = (min(ys) + max(ys)) / 2.0 + (max(ys) - min(ys)) * 0.05
    rmax = max(math.hypot(x - cx, y - cy) for x, y in pts) or 1.0
    for f in range(frames):
        ph = f / frames * math.pi * 2 * phase_turns
        for x, y in pts:
            r = math.hypot(x - cx, (y - cy) * 0.8) / rmax
            a = math.atan2(y - cy, x - cx)
            arm = math.sin(a * 2 + r * 9.0 - ph)  # 2-armed spiral
            v = 0.35 + 0.35 * (arm > 0.2) + 0.15 * (arm > 0.75)
            v += max(0.0, core - r) * 2.0
            v = min(1.0, v)
            # quantise to 4 tones (pixel art), fade slightly at the rim
            tone = [0.45, 0.65, 0.85, 1.0][min(3, int(v * 4))]
            alpha = 200 if r < 0.85 else 150
            g = int(255 * tone)
            px[f * size + x, y] = (g, g, g, alpha if tone < 1.0 else 255)
    return sheet


def portal():
    img, inside = arch(64, 40, 48, 24, 38)
    save(img, "assets/sprites/hub/portal_arch.png")
    save(swirl_frames(64, 4, inside), "assets/sprites/hub/portal_swirl.png")


def exit_door():
    img, inside = arch(32, 22, 30, 14, 24, block=4, plinth=2)
    save(img, "assets/sprites/level/exit_door_frame.png")
    save(swirl_frames(32, 4, inside, core=0.3), "assets/sprites/level/exit_door_glow.png")


def lectern():
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = img.load()

    def rect(x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px[x, y] = c

    # foot + post
    rect(9, 29, 22, 31, WOOD_S)
    rect(10, 29, 21, 29, WOOD)
    rect(14, 17, 17, 28, WOOD)
    rect(14, 17, 14, 28, WOOD_L)
    rect(17, 17, 17, 28, WOOD_S)
    rect(12, 26, 19, 27, WOOD_S)
    # slanted desk (higher at the back/right)
    for i in range(14):
        x = 8 + i
        y_top = 16 - i // 3
        rect(x, y_top, x, 17, WOOD if i % 5 else WOOD_S)
        px[x, y_top] = WOOD_L
    # open book on the desk
    for i in range(16):
        x = 8 + i
        y_base = 15 - (i - 1) // 3
        h = 3 if i in (0, 15) else 4
        for j in range(h):
            y = y_base - j
            c = PAGE if j < h - 1 else PAGE_S
            if i in (7, 8):
                c = PAGE_S  # spine
            if j == 1 and i not in (0, 7, 8, 15) and i % 2 == 0:
                c = INK
            px[x, y] = c
        px[x, y_base + 1] = COVER
    # candle on the left
    rect(5, 20, 6, 28, WAX)
    rect(4, 28, 7, 28, WOOD_S)
    px[6, 20] = PAGE_S
    px[5, 19] = FLAME
    px[5, 18] = FLAME
    px[6, 19] = FLAME_C
    px[5, 17] = FLAME_C
    outline(img)
    save(img, "assets/sprites/npcs/codex_lectern.png")


if __name__ == "__main__":
    portal()
    exit_door()
    lectern()
