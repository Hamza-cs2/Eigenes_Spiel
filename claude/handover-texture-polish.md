# Handover: texture polish (branch wip/texture-polish, NO PR on purpose)

Person said: keep this out of any PR they could merge by accident. Push to the branch only.
Branch base: PR #11 head (claude/project-thread-2m5nc8-juice, contains #10). Once #10/#11 are on main:
`git fetch origin main && git merge origin/main` (should be conflict-free), then `godot --headless --import`.

## Done
1. Characters (tools/gen_sprites.py, all ids regenerated, .tres unchanged):
   - `Ctx.finish`: shadow-side band on lower/right edges (`SHADE_EDGE`, 0 = off), light from upper-left.
   - `Ctx.layer_begin/layer_end`: head + front arm cast a 1 px shadow on the body (readable overlaps).
2. Tiles (tools/gen_tilesets.py, all regions + hub/tutorial; backgrounds untouched):
   - Brick: bevel (lit left face, shadow above mortar), grit speckle, chipped corner on variants 1/3.
   - Rock/bone: smooth tileable value noise in dithered tones instead of white noise.
   - Platforms: wood grain, plank seams + nails; stone slab joints.
Sizes, ids, paths and sheet layouts unchanged. Re-run the scripts to regenerate.

## Next (most visible first)
- Pickups (coin/heart/key/shard; legacy PNGs, no generator yet → add tools/gen_pickups.py, same sizes).
- Ground deco + hanging deco row (row 3, cols 5-7) more detail; top-edge moss/slime variety.
- Hub props (gen_hub_props.py), weapon/item icons (make_icons.gd / icon_art.gd), UI frames (assets/sprites/ui).
- Bosses: per-boss detail (crown, armor plates) beyond the shared shading pass.
- After merging main: run the asset tests (test_f1 pow2) once.
