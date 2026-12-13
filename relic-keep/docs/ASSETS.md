# Assets

## Folders
- `assets/sprites/{player,enemies,bosses,weapons,items,skills,status,tiles,backgrounds,ui,effects}/<id>.png`
- `assets/audio/{sfx,music}/`
- Legacy PNGs still live in `assets/sprites/*.png` and `assets/tiles/tiles.png` (not yet moved into the category folders).

## Rules
- Width and height of every PNG must be a power of 2 (16, 32, 64, 128...). Sprite sheets too; frames are pow2, so frames x frame_w must be pow2 (1, 2, 4, 8 frames).
- Never hardcode texture paths in logic; reference them from scenes or data `.tres`.
- `tools/tests/test_f1.gd` fails if any PNG breaks the pow2 rule.

## Generate placeholders
```
godot --headless --path . res://tools/make_placeholder.tscn -- --out=res://assets/sprites/items/gem.png --w=16 --h=16 --color=ff8800 --label=gem [--frames=4]
```
Or from GDScript: `PlaceholderMaker.make_png(path, w, h, color, label)` / `PlaceholderMaker.make_sheet(path, frame_w, frame_h, frames, color, label)`. Non-pow2 sizes are refused (error, no file). Run `godot --headless --import` afterwards.

## Existing PNGs
Existing small sprites were padded to the next pow2 with transparent pixels, **centered** (so centered Sprite2Ds keep their position; odd paddings shift by 0.5 px: arrow, coin, key).

| Path | Size | Note |
|---|---|---|
| `assets/sprites/archer.png` | 16x32 | padded from 12x18 |
| `assets/sprites/arrow.png` | 8x4 | padded from 8x3 |
| `assets/sprites/brute.png` | 32x32 | padded from 22x26 |
| `assets/sprites/coin.png` | 8x8 | padded from 7x7 |
| `assets/sprites/flyer.png` | 16x16 | padded from 16x10 |
| `assets/sprites/health_orb.png` | 8x8 | ok |
| `assets/sprites/item.png` | 16x16 | padded from 12x12 |
| `assets/sprites/keeper.png` | 64x64 | padded from 40x48 |
| `assets/sprites/key.png` | 16x8 | padded from 12x7 |
| `assets/sprites/merchant.png` | 16x32 | padded from 16x24 |
| `assets/sprites/pedestal.png` | 32x8 | padded from 24x8 |
| `assets/sprites/player.png` | 16x32 | padded from 12x20 |
| `assets/sprites/relic.png` | 16x32 | padded from 16x24 |
| `assets/sprites/scroll.png` | 16x16 | ok |
| `assets/sprites/shockwave.png` | 16x16 | padded from 12x10 |
| `assets/sprites/slash.png` | 32x16 | padded from 24x16 |
| `assets/sprites/walker.png` | 16x32 | padded from 14x18 |
| `assets/sprites/warden.png` | 32x64 | padded from 28x34 |
| `assets/tiles/tiles.png` | 64x16 | ok |
- `assets/sprites/weapons/rusty_sword.png` 16x16, single frame, placeholder
- `scenes/effects/flask_heal.tscn` placeholder green CPUParticles2D (no texture); HUD text widget `scenes/ui/hud_widgets/10_flask.tscn`

- `assets/sprites/skills/test_pulse.png` 16x16 (skill icon placeholder), `assets/sprites/skills/pulse_ring.png` 64x64 (pulse ring effect)

| `assets/sprites/items/shard.png` | 8x8 | placeholder, cyan, single frame |

- `assets/sprites/enemies/ghoul.png` 16x32, single frame, placeholder
- `assets/sprites/hazards/spike_trap.png` 16x16, single frame (4 steel spikes), placeholder
- `assets/sprites/hazards/spike_slot.png` 16x4, single frame (floor grate, always visible), placeholder
- `assets/sprites/skills/{fire_bomb,bear_trap,frost_nova}.png` 16x16 single frame, placeholders

- `assets/sprites/bosses/frost_colossus.png` 64x64, single frame, placeholder light blue
- `assets/sprites/hazards/ice_patch.png` 32x8, single frame, placeholder
- `assets/sprites/hazards/icicle.png` 8x16, single frame, placeholder
- `assets/sprites/bosses/ash_king.png` 64x64, single frame, placeholder dark red/black with ember orange
- `assets/sprites/hazards/fire_pillar.png` 32x64, single frame, placeholder

- `assets/sprites/enemies/sludge_spitter.png` 16x16, single frame, placeholder
- `assets/sprites/enemies/sludge_glob.png` 8x8, single frame, placeholder
- `assets/sprites/hazards/poison_pool.png` 32x8, single frame, placeholder

- `assets/sprites/weapons/shield.png` 16x16, single frame, placeholder (shield + icon)

- `assets/sprites/weapons/parry_dagger.png` – 16x16, single frame (W4 placeholder, weapon icon/sprite).

- `assets/sprites/weapons/hunting_bow.png` 16x16, single frame, placeholder
- `assets/sprites/arrow.png` 8x4 (shared projectile sprite)

## U4 HUD v2 placeholders (`assets/sprites/ui/`, all single frame)
- `frame_ornate.png` 32x32 NinePatch margin 5 (portrait + currency panel), `slot_frame.png` 32x32 margin 4 (24x24 slots), `bar_frame.png` 16x16 margin 2 (HP/MP bars)
- `portrait.png` 32x32, `flask_full.png` / `flask_empty.png` 8x16 (bottle drawn in the middle 12 rows; shown at 8x12)

- `assets/sprites/level/light_soft.png` 128x128, soft radial gradient (R9 light texture); `lantern.png` 16x32; `assets/sprites/enemies/lurker.png` 16x32 (placeholders).

- `assets/sprites/enemies/sapper.png` 16x16, single frame, placeholder (R10)
- `assets/sprites/hazards/sapper_bomb.png` 8x8, single frame, placeholder (R10)
- `assets/sprites/hazards/falling_rock.png` 8x8, single frame, placeholder (R10)

- `assets/sprites/enemies/penitent.png` 16x32, single frame, placeholder (R11)

- `assets/sprites/bosses/warden_chain.png` 128x16, single frame, placeholder (B10 chain sweep, shown at 112x10)
- `assets/sprites/bosses/warden_shield.png` 16x32, single frame, placeholder (B10 shield bash)

- `assets/sprites/hazards/fire_wave.png` 16x32, single frame, placeholder (B6 fire wave)

- `assets/sprites/enemies/bone_revenant.png` 16x32, single frame, placeholder (R3)
- `assets/sprites/enemies/bone_pile.png` 16x8, single frame, placeholder (R3)
- `assets/sprites/hazards/crumbling_platform.png` 16x8, single frame, placeholder (R3)

- `assets/sprites/enemies/frost_archer.png` 16x32, single frame, pale-blue placeholder (figure 10x18 at bottom) (R4)
- `assets/sprites/hazards/ice_floor.png` 16x8, single frame, tiled x3 (texture_repeat) by ice_floor.tscn (R4)
- `assets/sprites/hazards/ceiling_icicle.png` 8x16, single frame, placeholder (R4)

- `assets/sprites/enemies/clockwork_sentry.png` 16x16, `clockwork_sentry_barrel.png` 8x4, single frame, placeholders (R5)
- `assets/sprites/hazards/gear_platform.png` 16x8 (tiled to width via region + texture_repeat), `gear_cog.png` 16x16 (R5)
- `assets/sprites/hazards/pendulum_mount.png` 16x8, `pendulum_rod.png` 4x32 (scaled to `length`), `pendulum_blade.png` 16x16 (shown rotated 45°, x0.75) (R5)
- `assets/audio/sfx/clock_tick.wav` sfx id `clock_tick` (tools/gen_placeholder_sfx.py) (R5)
- `assets/sprites/enemies/ember_knight.png` 16x32, single frame, placeholder (R6)
- `assets/sprites/enemies/ember_shield.png` 4x16, single frame, front shield placeholder (R6)
- `assets/sprites/hazards/fire_vent.png` 16x4, single frame, vent grate placeholder (R6)
- `assets/sprites/hazards/fire_vent_column.png` 16x32, single frame, flame column placeholder (scaled to column_height) (R6)
## W8 weapon packs (`assets/sprites/weapons/`, 16x16 single frame, used as icon + sprite; made by a PIL script)
- `broadsword.png`, `hand_axe.png`, `rapier.png`, `mace.png`, `greatsword.png`, `war_hammer.png`, `spear.png`, `ember_blade.png`, `venom_dagger.png`, `frost_spear.png`, `serrated_bow.png`
- `hammer_shockwave.png` 32x16, single frame (ring, tweened by `scenes/weapons/hammer_shockwave.tscn`)
## U7 tutorial (`assets/sprites/tutorial/`, single frame)
- `sign.png` 16x16 (wooden sign post), `training_dummy.png` 16x32 (dummy, feet at the bottom)

## W6 off-hand ranged
- `assets/sprites/weapons/throwing_knives.png` 16x16, `hand_crossbow.png` 16x16 – single frame, icon + sprite (crossbow shown x0.75 on the player)
- `assets/sprites/weapons/throwing_knife.png` 8x8, `crossbow_bolt.png` 16x8 – single frame projectiles (rotated to flight direction)
- `assets/sprites/ui/knife_pip.png` 8x8 – HUD charge pip (tinted grey when empty)
- `assets/audio/sfx/knife_throw.wav`, `knife_regen.wav`, `crossbow_shot.wav`, `crossbow_reload.wav` (tools/gen_placeholder_sfx.py)
- `assets/audio/music/miniboss.wav` music id `miniboss`, mini boss fights (`tools/gen_placeholder_music.py miniboss`) (B9)
- `scenes/ui/boss_presentation.tscn` boss name card (ColorRect band + 2 Labels, no textures) (B9)

## M6 / L2 codex + lore notes
- `assets/sprites/items/lore_note.png` 16x16, single frame – lore note pickup (`scenes/items/lore_note.tscn`)
- `assets/sprites/npcs/codex_lectern.png` 32x32, single frame – hub codex lectern (`scenes/hub/codex_lectern.tscn`); FIX4: wooden lectern + open book + candle (`tools/gen_hub_props.py`)
- `scenes/ui/codex_screen.tscn` – no textures; shows item/region `icon` from the data .tres (black modulate = silhouette)

## U6 main menu v2 / credits (no image files)
- `scenes/ui/menu_background.tscn`: generated `GradientTexture2D` 256x256 (radial glow + vignette) + CPUParticles2D embers (no texture, 1-2 px squares). Swap Base color / gradients / particles freely.
- `data/text/credits.txt`: placeholder credits (`# Heading`, `## comment`, plain lines, empty = spacer).

## Q1 placeholder icons (16x16, single frame, `PlaceholderMaker`)
- `assets/sprites/ui/regions/<region_id>.png` – 9 region icons (`RegionData.icon`), G3 silhouettes (see Icons below)
- `assets/sprites/ui/perm_upgrades/<id>.png` – 8 Blacksmith upgrade icons (`PermUpgradeData.icon`), G3 silhouettes
- `data/weapons/test_buckler.tres` uses the existing `assets/sprites/weapons/shield.png` as icon
## K3 skill pack B (`tools/make_placeholder.tscn`)
- `assets/sprites/skills/crossbow_turret.png` 16x16 (skill icon + turret sprite), `crossbow_bolt.png` 8x4 (bolt, set on projectile.tscn's Sprite), `relic_barrier.png` 16x16 (icon), `shadow_step.png` 16x16 (icon); barrier bubble reuses `pulse_ring.png` 64x64 at x0.5
- `scenes/effects/shadow_step_puff.tscn`, `relic_barrier_break.tscn` (CPUParticles2D one-shot)
- `assets/audio/sfx/skill_turret_shot.wav`, `skill_barrier.wav`, `skill_barrier_break.wav`, `skill_shadow_step.wav` (tools/gen_placeholder_sfx.py)

## A1 SFX hooks (`python3 tools/gen_placeholder_sfx.py`, 22050 Hz mono 16-bit, 0.04–1.3 s)
Every sfx id = `assets/audio/sfx/<id>.wav`, registered in `data/audio/sound_bank.json` (bus `UI` for `ui_*`, else `SFX`). Replace a sound = overwrite the wav (or point `file` elsewhere). The generator only appends new ids; re-running it rewrites all wavs (restore hand-made ones from git).
| Group | ids (where hooked) |
|---|---|
| Player | `jump`, `air_jump`, `land`, `dash`, `slam_start`, `slam_land`, `hurt`, `player_death` (player.gd) |
| Combat | `swing`, `heavy_charge`, `heavy_swing` (player.gd), `hit`/`crit` (Enemy._on_hurt, any source) |
| Block/parry | `block`, `parry` (shield.gd, parry_dagger.gd) |
| Flask | `flask_drink`, `flask_heal`, `flask_cancel` (flask.gd) |
| Enemies | `enemy_attack` (Hitbox.set_active, melee hitbox of a node in group `enemies`), `enemy_shoot` (Projectile.launch by an enemy), `enemy_death` (Enemy._die) |
| Bosses | `boss_windup` (BossEnemy._windup), `boss_roar` (_enter_phase2), `boss_intro`, `boss_death` (boss_arena.gd) |
| Pickups | `coin`, `key`, `shard` (loot_pickup.gd), `health_orb`, `pickup` (relic/equipment/blueprint/scroll/lore note) |
| Shop | `shop_buy`, `shop_deny` (pedestal, also gates without key/coins), `sell` (item/equipment sell) |
| UI | `ui_move` (focus), `ui_confirm` (press) – auto-hooked on every BaseButton/Slider by the Audio autoload; `ui_back` (MenuInput back), `ui_pause` (pause menu) |
| Doors | `door` (exit door, hub portal), `door_seal`, `door_open` (boss/defense rooms), `gate_unlock` (locked gate), `relic_break` (defense relic) |
| Older | `clock_tick`, `knife_throw`, `knife_regen`, `crossbow_shot`, `crossbow_reload`, `skill_*` |
- `assets/sprites/hazards/ice_spike.png` 16x32, single frame, placeholder (B4)
- `assets/sprites/hazards/frost_nova_ring.png` 64x64, single frame, placeholder ring (B4)
## Icons (G3)
One 16x16 PNG per content id (single frame, pow2; repaint at 16x16 or 32x32 – same path, nothing else to change).

| Kind | Path | Set in |
|---|---|---|
| weapons | `assets/sprites/icons/weapons/<id>.png` | `WeaponData.icon` (the in-hand `sprite` is separate) |
| skills | `assets/sprites/icons/skills/<id>.png` | `SkillData.icon` |
| relics | `assets/sprites/icons/relics/<file name>.png` | `ItemData.icon` |
| upgrades | `assets/sprites/icons/upgrades/<id>.png` | `UpgradeData.icon` (stat glyph + green arrow) |
| statuses | `assets/sprites/icons/statuses/<id>.png` | `StatusData.icon` |
| regions | `assets/sprites/ui/regions/<id>.png` | `RegionData.icon` |
| perm_upgrades | `assets/sprites/ui/perm_upgrades/<id>.png` | `PermUpgradeData.icon` |
| pickups | `assets/sprites/icons/pickups/{shard,key}.png` | `shard.tscn`, `key_pickup.tscn` |
| fallback | `assets/sprites/icons/missing.png` (magenta checker) | `Icons.FALLBACK` |

- Lookup in code: `Icons.get_icon(kind, id)` / `Icons.of(resource)` (data `icon` -> path above -> fallback). Folders: `Icons.DIRS`.
- Generate missing icons + wire new `.tres`: `godot --headless --path . res://tools/make_icons.tscn` then `godot --headless --import`. `-- --force` repaints ALL (overwrites hand-painted ones!).
- Look per id: `SPEC` table in `tools/make_icons.gd` (shape + primary + accent colour; upgrades by `stat` in `STAT_SPEC`, unknown ids by id keyword). Shapes: `tools/icon_art.gd` (sword, bow, ring, amulet, gem, scroll, skull, rune, potion, crown, flame, ...).
- World pickups (relic, weapon/skill, blueprint, shop offer, defense relic, shard, key) all use `scenes/items/pickup_visual.tscn`: icon scaled to `world_size` (32 px; shop/defense 24, key 16, shard 12), rarity outline shader `scenes/items/pickup_outline.gdshader`, radial glow (GradientTexture2D), bob. Swap pickup look there.
- Old `assets/sprites/item.png`, `relic.png` (defense relic fallback), `key.png`, `items/shard.png`, `skills/<id>.png`, `weapons/<id>.png` stay as in-world/skill/held sprites.
## S1 held (in-hand) weapon sprites – NOT UI icons
- `assets/sprites/weapons_held/<weapon id>.png` – 32x32, single frame, one per weapon id (incl. `worn_*`). Drawn by `scenes/player/held_weapons.tscn` on Player/AttackPivot.
  Convention: weapon points **up**, grip at pixel **(16,24)** (= rotation point), facing right (flipped by code). Repaint a file in place to replace it; nothing else changes.
- `assets/sprites/weapons_held/kinds/<kind>.png` – 32x32 silhouettes: sword, greatsword, rapier, dagger, axe, mace, spear, hammer, bow, crossbow, knives, shield. Fallback textures (sword = 1H, greatsword = 2H, bow = ranged, shield = off-hand) for weapons without their own file.
- Generator: `godot --headless --path . res://tools/make_held_weapons.tscn [-- --force]` (only writes missing files unless `--force`; kind + tint per id in `IDS`). Then `godot --headless --import`.
- `WeaponData.icon` / `sprite` are not used for in-hand art. Off-hands whose scene draws its own sprite (hand crossbow, shield while blocking) hide the held sprite meanwhile.

## G2 character sprites (`python3 tools/gen_sprites.py [ids]`, then `godot --headless --import`)
Procedural, part-based (legs/torso/head/arms/weapon) Dead-Cells-inspired pixel art: dark outline, one palette per region (`PAL`), rim light on the back edge, glowing eyes/weak spots, smear frames. Tweak a look in `CHARS` (palette, proportions, head, weapon, style). Hand-painted sheet: same path, same frame size + row layout, then stop re-generating that id.

Each id = `assets/sprites/<cat>/<id>.png` (sheet, **8 columns x 8 rows** of FxF frames) + `<id>.tres` (SpriteFrames, AtlasTextures into the sheet, set on the scene's `Sprite` AnimatedSprite2D).

| Row | Animation | Frames | fps | Loop |
|---|---|---|---|---|
| 0 | `idle` | 4 | 6 | yes |
| 1 | `walk` (flyer: `fly`) | 6 | 10 | yes |
| 2 | `telegraph` (anticipation, eyes flare) | 4 | 10 | no |
| 3 | `attack` (with smear) | 4 | 14 | no |
| 4 | `hurt` | 2 | 10 | no |
| 5 | `death` | 6 | 12 | no |
| 6 | `talk` (NPCs only) | 4 | 8 | yes |
| 7 | spare (empty) | – | – | – |

Frame 0 of `idle`: feet on the bottom pixel row (flyer: centred); the scene's Sprite sits at `body bottom - F/2`, so a repaint must keep the feet there and stay within ~hurtbox/0.7 (`test_qa_geometry`). NPCs fill only rows 0 and 6.

| cat | ids | F | sheet |
|---|---|---|---|
| enemies | walker, archer, flyer, ghoul, lurker, bone_revenant, penitent, sludge_spitter, sapper, frost_archer, clockwork_sentry, ember_knight | 32 | 256x256 |
| enemies | brute | 64 | 512x512 |
| bosses | warden, keeper, frost_colossus | 64 | 512x512 |
| bosses | ash_king (final boss) | 128 | 1024x1024 |
| npcs | old_keeper, blacksmith, collector | 32 | 256x256 |
| npcs | merchant (shopkeeper) | 64 | 512x512 |

- `assets/sprites/props/merchant_stall.png` 128x128, single frame (awning, counter with goods, sacks, lantern), `scenes/items/merchant_stall.tscn`, bottom = floor, merchant stands at its centre.
- Restyled by the same script (same sizes): `enemies/clockwork_sentry_barrel.png` 8x4, `enemies/ember_shield.png` 4x16.
- The old single-frame `assets/sprites/{walker,archer,brute,flyer,keeper,warden,merchant}.png` are no longer used by these scenes.

## G4 – VFX effect ids
All effects = `scenes/effects/<id>.tscn`, CPUParticles2D, no textures (1–4 px squares). Spawn with `Effects.spawn_id(&"<id>", world_pos, flip_x, tint)` (or `Effects.spawn(scene, …)`); replace an effect by replacing its file. Bright effects use `resources/fx_additive.tres` (CanvasItemMaterial, blend Add). Max `amount` per scene = `Balance.fx_max_particles` (64), max alive one-shots = `fx_max_active` (48).
- One-shot (burst_effect.gd, self-freeing): `hit_spark`, `heavy_hit_spark`, `enemy_death_burst`, `player_hurt_burst`, `parry_flash`, `riposte_flash`, `flask_heal`, `dust_puff`, `gold_burst`, `scroll_burst`, `pickup_sparkle`, `ember_burst`, `bear_trap_snap`, `fire_bomb_explosion`, `frost_nova_burst`, `relic_barrier_break`, `shadow_step_puff`, `flask_sip` (FIX6, green droplets while drinking)
- New in G4 (one-shot): `status_pop` (status applied, tinted with status color), `status_tick` (DoT tick, tinted), `skill_cast` (any skill cast), `elite_spawn` (enemy became elite, affix color), `collapse_dust` (collapse reaches a room)
- Looping (hang on their owner): `status_burn`, `status_poison`, `status_bleed`, `status_freeze`, `status_stun` (StatusData.effect_scene), `elite_aura`, `curse_motes`
## G1 player sprite (`python3 tools/gen_sprites.py player`, then `godot --headless --import`)
Hooded, caped hero (indigo cloak, ember-red cape, teal rim light, glowing eyes, ember wisp on the hood tip); no weapon drawn (S1 `HeldWeapons` adds it at the front hand, grip ~(5,-8) from the feet).
- `assets/sprites/player/player.png` 512x512 = **16 columns x 16 rows** of 32x32 frames; each row holds two animations (cols 0-7 and 8-15). `player.tres` = SpriteFrames on `Player/Sprite` (AnimatedSprite2D at (0,-16): feet on the bottom pixel row).

| Row | cols 0-7 (frames, fps, loop) | cols 8-15 (frames, fps, loop) |
|---|---|---|
| 0 | `idle` 4, 6, yes | `run` 6, 12, yes |
| 1 | `jump` 2, 10, no | `fall` 2, 8, yes |
| 2 | `land` 2, 14, no | `dash` 3, 20, no |
| 3 | `attack_1` 4, 18, no | `attack_2` 4, 18, no |
| 4 | `attack_3` 4, 14, no | `heavy_windup` 4, 12, no |
| 5 | `heavy` 4, 14, no | `slam` 2, 12, yes |
| 6 | `block` 2, 4, yes | `parry` 3, 16, no |
| 7 | `drink` 4, 8, yes | `hurt` 2, 10, no |
| 8 | `death` 6, 10, no | – |
| 9-15 | spare | spare |

Hand-painted sheet: same path, size and cell layout (or edit `player.tres` regions), then stop re-generating `player`. The old `assets/sprites/player.png` is no longer used by the player scene.
## R7 region tilesets + parallax backgrounds (`python3 tools/gen_tilesets.py [ids]`, then `godot --headless --import`)
Per region id (9): set in `data/regions/<id>.tres` (`tileset`, `background_scene`).
| Path | Size | Note |
|---|---|---|
| `assets/sprites/tiles/<id>.png` | 128x64 | 8x4 tiles of 16x16, **identical layout for every region** (repaint in place) |
| `assets/tiles/regions/<id>.tres` | – | render-only TileSet (source 0 = the sheet, all 32 tiles, no physics) |
| `assets/sprites/backgrounds/<id>_far.png` | 512x256 | far silhouettes, top fades to transparent (region `clear_color` shows above), tiles in x |
| `assets/sprites/backgrounds/<id>_mid.png` | 512x256 | mid structures, mostly transparent, tiles in x AND y |
| `assets/sprites/backgrounds/<id>_fog.png` | 512x256 | god rays + ground fog (low alpha), tiles in x |
| `scenes/backgrounds/<id>.tscn` | – | Background Node2D + Far/Mid/Fog Parallax2D (see README R7) |

Tile sheet layout (x, y in tiles). Solid tiles: mask m = y*8 + x for rows 0-1, bits **N=1 E=2 S=4 W=8** set = air on that side (so (0,0) = full fill, (1,0) = top edge, (2,0) = right edge, (3,0) = top-right corner, (4,0) = bottom, (5,0) = top+bottom strip, (8 = (0,1)) = left edge, (9 = (1,1)) = top-left corner, (15 = (7,1)) = isolated block).
| y | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| 0 | fill | N | E | NE | S | NS | SE | NES |
| 1 | W | NW | EW | NEW | SW | NSW | ESW | all |
| 2 | inner NE | inner SE | inner SW | inner NW | fill var 1 | fill var 2 (crack) | fill var 3 (detail) | deep fill (≥2 tiles from air) |
| 3 | platform left | platform mid | platform right | platform single | ledge | ground deco A | ground deco B | hanging deco |
- Top-edge tiles carry the region top decoration (moss, bones, algae, crimson trim, slime, rubble, frost, ash+embers, brass trim) inside rows 0-4.
- Platform art: plank in rows 0-4 (logical collision = top 6 px). Deco tiles are drawn into AIR cells: ground deco sits on the bottom pixel row, hanging deco hangs from the top row.
- Transparent pixels in solid tiles (rounded outer corners) show the background.
## FIX4 props (`python3 tools/gen_hub_props.py`, then `godot --headless --import`)
G2 style (dark outline, 3-tone stone, light top-left). Each part is its own file; swirls are white/grey with alpha and get their colour from the scene (`Portal.tint`, `ExitDoor` lock colours), so a repaint keeps them white.
- `assets/sprites/hub/portal_arch.png` 64x64, single frame – stone archway (40x48 visible, feet on the bottom row), `scenes/hub/portal.tscn` node `Arch` (Sprite2D at y -32)
- `assets/sprites/hub/portal_swirl.png` 256x64 – 4 frames 64x64 (hframes 4), swirl filling the arch opening, node `Sprite`; animated by `portal.gd` (`swirl_fps`)
- `assets/sprites/level/exit_door_frame.png` 32x32 – small stone door frame, `scenes/rooms/exit_door.tscn` node `Frame`
- `assets/sprites/level/exit_door_glow.png` 128x32 – 4 frames 32x32 (hframes 4), node `Sprite` (tinted red locked / green open / purple route), animated by `exit_door.gd` (`glow_fps`)
- Removed: `assets/sprites/door.png` (old white rectangle, no longer used).


## R12 hub + tutorial tiles/backgrounds (`python3 tools/gen_tilesets.py hub tutorial`, styles in `EXTRA`)
Same layout/sizes as R7, ids `hub` and `tutorial`:
- `assets/sprites/tiles/{hub,tutorial}.png` 128x64 (8x4 tiles of 16x16, R7 layout) -> `assets/tiles/regions/{hub,tutorial}.tres` (render-only TileSet)
- `assets/sprites/backgrounds/{hub,tutorial}_{far,mid,fog}.png` 512x256 each -> `scenes/backgrounds/{hub,tutorial}.tscn`
- Swap: repaint the PNGs, or point the `tileset` / `background_scene` exports on `hub.tscn` / `tutorial.tscn` root at other resources.
## FIX6
- `scenes/effects/flask_sip.tscn` one-shot CPUParticles2D (no texture), green droplets at the mouth while the flask is drunk.
- `assets/sprites/backgrounds/toxic_sewers_mid.png` (512x256) regenerated: pipe outlet stubs + short dim trickle replace the bright floating slime lines.

## Texture polish (wip/texture-polish)
- Pickups `coin.png` 8x8, `health_orb.png` 8x8, `key.png` 16x8, `items/shard.png` 8x8 are drawn from editable pixel grids in `tools/gen_pickups.py` (same sizes/paths).
- HUD `ui/frame_ornate.png`, `slot_frame.png`, `bar_frame.png`, `portrait.png`, `flask_full/empty.png` are drawn by `tools/gen_ui.py` (same sizes + NinePatch margins; visible border 3 px).
- Weapon sprites `weapons/{rusty_sword,shield,hand_crossbow,throwing_knives}.png` 16x16, `crossbow_bolt.png` 16x8, `throwing_knife.png` 8x8 (projectiles point right) are drawn by `tools/gen_weapon_sprites.py`.
- Hazards (all of `assets/sprites/hazards/` except fire_pillar, ice_spike) are drawn by `tools/gen_hazards.py` (same sizes; it refuses size changes).
- Legacy `arrow.png` 8x4, `pedestal.png` 32x8, `slash.png` 32x16 (white, tinted by modulate) are drawn by `tools/gen_misc_sprites.py`.
