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
10. Weapon placeholder boxes → tools/gen_weapon_sprites.py (rusty_sword, shield, hand_crossbow, throwing_knives, crossbow_bolt, throwing_knife).
11. Hazards → tools/gen_hazards.py (all except fire_pillar, ice_spike; refuses size changes; tiling/stretch-safe).
12. Legacy arrow, pedestal, slash → tools/gen_misc_sprites.py.
13. Held weapons edge shading. 14. Deleted 9 unused legacy PNGs (archer, brute, flyer, item, keeper, merchant, player, walker, warden in assets/sprites/; 0 refs, uid-checked).
15. World props → tools/gen_world_props.py (bear trap, turret, bolt, fire bomb, sign, training dummy, warden shield, bone pile, sludge glob, lore note, lantern, warden chain); deleted 5 unused skill/blueprint PNGs.
17. Flyer: lighter body, purple wing membrane, bigger wings (read better on dark walls; hurtbox unchanged).
18. Sludge spitter: organic blob (puddle base + lumps) instead of a box shape; same visible size.
19. Capes get a soft middle fold highlight (player, warden, ash king, ...).
Main merged; FULL test suite passed 2026-12-14 (0 failures).

## Next
- Backgrounds left as they are on purpose (dark, low contrast keeps fights readable); only touch them if the team asks.
- Held weapons got the same edge shading (make_held_weapons.gd `_shade`, regenerated with --force). relic/scroll/shockwave are OK.
- Team art ideas: adapt when they arrive. Run the full test suite once before this becomes a PR.
