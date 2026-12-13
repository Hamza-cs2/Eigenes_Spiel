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

4. Pickups: tools/gen_pickups.py (editable pixel grids): coin, health_orb (heart), key, shard.
5. Deco tiles: `polish_deco` in gen_tilesets.py (light/shadow + outline for solid props only).
6. Hub props: grit + moss on portal arch / exit door frame (gen_hub_props.py).
7. HUD: tools/gen_ui.py (frame_ornate/slot_frame/bar_frame, same NinePatch margins, 3 px border; portrait; flasks).
8. Icons: icon_art.gd `_shade` (upper-left light, right shadow, glint); regenerated via make_icons --force.
9. Bosses/big sprites (F>=64): `Ctx.form_shade` (dithered volume per row), robe folds, armour plate seams.
Main (#10/#11) merged into the branch; test_f1 (pow2) passes.

## Next
- Weapon sprites/held weapons (make_held_weapons.gd), hazards (spikes, fire, ice), effects sprites.
- Parallax backgrounds (gen_tilesets.py make_far/make_mid) detail pass.
- Remaining legacy PNGs in assets/sprites/*.png (arrow, slash, pedestal, relic, scroll, item) → generator.
- Team art ideas: adapt when they arrive. Run the full test suite once before this ever becomes a PR.
