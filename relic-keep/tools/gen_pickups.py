#!/usr/bin/env python3
"""Pickup sprites from editable pixel grids (coin, health orb, key, shard).

Usage (from relic-keep/):
    python3 tools/gen_pickups.py            # all
    python3 tools/gen_pickups.py coin key   # only these
Then: godot --headless --path . --import

Each entry: output path, pixel rows (one char = one pixel, '.' = transparent), palette.
Sizes must stay powers of 2 and match the old PNGs (scenes scale them by size).
Replace art: edit the rows / palette below, or drop a hand-painted PNG at the same path and stop running this id.
"""
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PICKUPS = {
    # 8x8 gold coin: dark outline, lit upper-left, stamped centre, shine pixel
    "coin": ("assets/sprites/coin.png", [
        "..oooo..",
        ".ohhyyo.",
        "ohwhyyso",
        "ohyyyyso",
        "oyyyydso",
        "oyyyddso",
        ".odssso.",
        "..oooo..",
    ], dict(o="2a1a0c", w="fff8d0", h="ffe27a", y="f2b83a", s="b87820", d="8a5a18")),
    # 8x8 health orb (heart): outline, red body, highlight, shadow
    "health_orb": ("assets/sprites/health_orb.png", [
        ".oo..oo.",
        "ohwoorso",
        "ohrrrrso",
        "orrrrrso",
        ".orrrso.",
        "..orso..",
        "...oo...",
        "........",
    ], dict(o="2a0a12", w="ffd8dc", h="ff7a88", r="e83a50", s="a0203a")),
    # 16x8 key: silver bow with hole, shaft, teeth
    "key": ("assets/sprites/key.png", [
        "................",
        ".ooo............",
        "ohwhooooooooooo.",
        "oh.mllllllllllo.",
        "om.smssssssssso.",
        ".oooooooomsoomso",
        ".........oo..oo.",
        "................",
    ], dict(o="14121c", w="ffffff", h="dfe4f0", l="c0c8da", m="9aa2b8", s="6a7088")),
    # 8x8 relic shard: faceted cyan crystal with glow edge
    "shard": ("assets/sprites/items/shard.png", [
        "...oo...",
        "..owlo..",
        ".owllco.",
        ".olllco.",
        "oclllcdo",
        ".ocdcdo.",
        "..odo...",
        "...o....",
    ], dict(o="0a1e2a", w="eaffff", l="7af0ff", c="2ec4e6", d="1a7a9a")),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def build(pid):
    path, rows, pal = PICKUPS[pid]
    w, h = len(rows[0]), len(rows)
    assert all(len(r) == w for r in rows), pid
    assert w & (w - 1) == 0 and h & (h - 1) == 0, "%s: size must be pow2" % pid
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                img.putpixel((x, y), rgb(pal[ch]))
    img.save(os.path.join(ROOT, path))
    print("pickup %-11s %dx%d -> %s" % (pid, w, h, path))


if __name__ == "__main__":
    for pid in (sys.argv[1:] or PICKUPS):
        build(pid)
