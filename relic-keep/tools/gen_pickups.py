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
    # Gold coin (playtest 2 redraw): 4-frame spin sheet 32x8 (full, turning, edge, turning). Coin scene:
    # Sprite2D hframes = 4, frames stepped by loot_pickup.gd (spin_fps).
    "coin": ("assets/sprites/coin.png", [
        "..oooo....oooo.....oo.....oooo..",
        ".orrrro...orro.....ro.....orro..",
        "orwyyyso.orwyso...orso...orwyso.",
        "oryhdyso.oryyso...orso...oryyso.",
        "orydyyso.orydso...orso...orydso.",
        "oryyyyso.oryyso...orso...oryyso.",
        ".odssso...osso.....so.....osso..",
        "..oooo....oooo.....oo.....oooo..",
    ], dict(o="3a220a", r="ffe48a", w="fffbe0", y="f0b030", d="b8761a", h="ffd060", s="8a5010")),
    # 8x8 gold key lying in the world (playtest 2: the 16x16 icon looked too big on the floor)
    "key_world": ("assets/sprites/key_world.png", [
        "........",
        ".ooo....",
        "ohwyoooo",
        "oy.yhyyo",
        "oyydoddo",
        ".ooo.odo",
        ".....oo.",
        "........",
    ], dict(o="2a1a08", w="fff6c0", h="ffe070", y="f0b830", d="b07818")),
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
