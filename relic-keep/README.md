# Relic Keep – Godot 4.7 roguelike

A Dead-Cells-style roguelike. Every **level** is a different region, built from hand-made **room templates**
that get stitched together into **one seamless, branching map** with loops, dead ends, treasure rooms and
**2 exits that lead to different regions**. Sometimes there's a **Relic Chamber**: a relic holding a legendary item that you defend
against waves of enemies. The relic has its own **durability** (it doesn't use your HP). If it breaks,
you still have to beat the remaining waves, but you get nothing. **Permadeath**: if you die, the run is over.

Made for **Godot 4.7.2**. Open `project.godot` and press **F5** (Play Project).

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | A/D or arrows | Left stick |
| Jump (hold = higher) | Space / W / Up | A |
| Drop through a platform / ledge | S + Jump | Down + A |
| Ground slam (when high enough above the ground) | tap S / Down | stick down |
| Map | M / Tab | Back |
| Inventory | I | LB |
| Dash (invincible) | Shift / L | B |
| Attack (3-hit combo, each hit goes where you hold) | J / left mouse | X |
| Heavy attack (slow, 2.5x damage, staggers) | K / right mouse | RB |
| Dash strike (attack late in a dash; too early = no strike) | Shift, then J | B, then X |
| Interact (door, start a defense, buy) | E | Y |
| Relic on the ground: take / sell for coins | tap E / hold E | tap Y / hold Y |
| Pause (also shows the inventory) | Esc | Start |
| Fullscreen on/off | F11 | – |

## Features

- **Display:** starts in fullscreen. The 640x360 pixel-art image is scaled up in whole steps (3x on a 1080p screen) so pixels stay sharp.
- **Player:** acceleration, variable jump height, coyote time, jump buffer, air jumps (from items), dash with i-frames, 3-hit combo that follows your direction keys with a bit of **aim assist** (swings shift up/down toward an enemy slightly above or below you, and turn around for an enemy right behind you if you aren't holding a direction), ground slam (tap down when you're **at least 4.5 tiles (72 px) above the ground or ledge below you**. A normal jump only reaches ~60 px, so it works when jumping/falling off ledges but not when hopping on flat ground. Tune it with `SLAM_MIN_HEIGHT` in `player.gd`. You fall through platforms but land on ledges and ground, can't be hit while falling, **hit every enemy you fall through**, then a shockwave deals 2x damage), drop through platforms and ledges
- **Seamless levels:** no loading or teleporting inside a level. Only the exit doors fade to the next region (6 regions with their own colors). Each exit is labelled with the region it leads to.
- **Level layout:** like Dead Cells' maps, about 20–32 rooms:
  1. The map grows outwards from random rooms, so it branches in all directions.
  2. Generated corridors join dead ends into **loops**.
  3. The **2 exits** are placed far from the start and from each other.
  4. 2–3 treasure side rooms are added, plus sometimes a relic room in the middle.
  5. At most 3 rooms are stacked vertically, and **ledges** between stacked rooms stop the slam, so you can't fall through the whole level.
- **Coins:** enemies drop coins that fly to you; bigger enemies drop more. Lost on death.
- **Merchants:** one shop per level (and right before every boss). It sells 3 items: common, common/rare, and rare/legendary. Prices go up on later levels. The shop is built so weapons can be added later (`ShopPedestal._give()`).
- **Keys & locked rooms:** most treasure side rooms are locked behind bars. Open them with a **key** or by **paying coins**; inside are rare/legendary items and a coin pile. For every key-locked room there's a key lying somewhere in the level, **guarded by tougher enemies**. Keys also drop rarely from enemies (Brutes and mini bosses drop them more often).
- **Mini bosses:** every level has a mini boss arena. Walk in and the doors close. **The Warden** slashes and charges, and drops coins, a key and a rare item.
- **Boss stages:** every 3rd level (3, 6, 9...) is a boss stage: start → 2 rooms → merchant → arena. You're healed when it starts.
  - **The Keeper of Relics** slashes, charges, jump-slams (shockwaves along the floor: jump over them!) and fires arrow volleys.
  - Below half HP it gets faster and summons helpers.
  - The exit stays sealed until it's dead. It drops a legendary item.
- **More enemies:** about 5 per normal room, and Brutes from level 2.
- **Harder maps:** smaller, winding rooms (zigzag, chimney, pillars, crossroads, gallery, cramped), fewer loops, about 30–38 rooms per level.
- **Map (M / Tab):** shows explored rooms (they get revealed as you go), where you are, the exits, the relic room and scrolls of power you haven't picked up.
- **Enemies (Dead-Cells style):**
  - They patrol around their spawn point, turn at walls and ledges, and stop now and then.
  - They only notice you when you're close, at roughly the same height, and in line of sight. If you get far away, they give up.
  - They never spawn inside each other (at least 2 tiles apart).
  - Number of enemies per room = random, more on later levels.
- **4 enemies:** Walker (melee), Archer (keeps its distance, shoots), Flyer (weak, swoops in), Brute (heavy, can't be interrupted, level 3+). Every attack is telegraphed (the enemy glows before it hits).
- **Relic Chambers:** from level 2, roughly every 2–3 levels. Pressing E at the relic seals the doors, then 3–6 waves come. Doors open again afterwards.
- **Items:** 15 items (Common / Rare / Legendary). Item markers in rooms have a chance to drop one (side rooms always do). Enemies sometimes drop health orbs.
- **Heavy attack (right mouse / K):** short windup (orange sparks pull in), then a big swing: 2.5x damage, strong knockback and a small lunge. It **staggers enemies that normal hits can't interrupt** (Brutes), but not bosses. Upgrades with "heavy attack damage" make it stronger. Tune it with the `HEAVY_*` constants in `player.gd`.
- **Particles:** hit sparks (big orange ones for heavy hits and crits), enemy death bursts, red burst when you get hurt, run dust, jump / landing / air-jump dust, a dash trail, slam dust, gold burst when you sell a relic, purple burst + floating sparkles on scrolls.
- **Menus:** HUD, pause menu, inventory screen (I), main menu, game over with stats. Your best level is saved.

## Relics, backpack, upgrades

- **Relics** (the items) give stats. You can equip **3**. Plus **1 backpack slot**: a spare relic that gives **no** stats.
- **Picking up:** stand on a relic and
  - **tap E** to take it (it goes into a free relic slot, otherwise into the backpack),
  - **hold E** (~0.7 s, a gold ring fills up) to **sell** it: it turns into coins (40% of its shop price, more for rarer relics and later levels).
  - All slots full? Tapping E opens the **swap menu**: pick which relic (or the backpack) gets replaced. The old one is left lying on the ground, so you can still sell it.
- **Inventory (I, or in the Esc menu):** shows weapons, skills, your 3 relics, the backpack and your upgrades. Focus or hover a row for a tooltip with stats; relics are compared (green/red) with the backpack relic, or with the new relic while swapping. Relics can be **dropped**, moved **to the backpack**, **equipped** from it, or **sold**.
- **Scrolls of Power:** 2-3 per level (not on boss stages), lying on the ground. Once you've seen their room they show up on the map as **purple diamonds**. Touching one pauses the game and offers **3 different upgrades**:
  - **Common** (grey): small boosts like +15 max HP, +2 damage, +6% attack speed, -8% dash cooldown, +25% heavy damage
  - **Rare** (blue): +5 damage, +35 max HP, +8% crit, +2% lifesteal, +60% heavy damage
  - **Legendary** (orange): +1 air jump, +10% armor, +20% attack speed
  - Rarer upgrades get a bit more likely on later levels. Upgrades last for the whole run (permadeath clears them).
  - **Add your own:** drop an `UpgradeData` .tres into `data/upgrades/` (see F4).

### F4 - data-driven items
- Relics = `ItemData` resources (reused as the relic resource) in `data/relics/*.tres`; upgrades = `UpgradeData` (`scripts/items/upgrade_data.gd`: id, upgrade_name, description, rarity, stat, amount, weight) in `data/upgrades/*.tres`.
- Autoload `ItemDB` (`scripts/autoload/item_db.gd`) scans both folders (handles `.remap` in exports): `relics`, `upgrades`, `relics_of_rarity()`, `random_relic()`, `roll_upgrades()`. `GameState.roll_item` / `roll_upgrade_options` call it.
- To add content: just add a .tres file. No central list.


| # | Name | What's on it |
|---|---|---|
| 1 | World | Solid tiles (TileSet physics layer 0) |
| 2 | Player | Player body |
| 3 | Enemies | Enemy bodies |
| 4 | PlayerAttack | Player Hitbox, SlamHitbox |
| 5 | EnemyAttack | Enemy Hitboxes, arrows |
| 6 | Pickups | Health orb, item pickup, exit door |
| 7 | Platforms | One-way platform tiles (TileSet physics layer 1) – the slam goes through |
| 8 | Ledges | One-way ledges between stacked rooms (TileSet physics layer 2) – the slam lands on them |

Masks:
- Player body → 1 + 7 + 8. Slamming turns 7 off; dropping through turns 7 and 8 off.
- Walker, Archer and Brute bodies → 1 + 7 + 8. Flyers → 1 only, so they fly through platforms.
- Hurtboxes: Player → 5, Enemies → 4, Relic → 5.
- Arrow → 1 (arrows fly through platforms).
- Pickups / Door → 2.

Line of sight is only blocked by layer 1.

## Making your own rooms ⭐

All rooms live in **`scenes/rooms/templates/`**. Every `.tscn` in that folder is picked up **automatically**, so there's no list to update.
Files starting with `_` are ignored, so use that for rooms you're still working on.

**Fastest way:** right-click `_template_base.tscn` → **Duplicate** → give it a name without `_` → open it and paint.

### Node tree of a room
```
MyRoom (Node2D, script: scripts/level/room_template.gd)   ← DEFENSE rooms: scripts/rooms/defense_room.gd
├─ Tiles        (TileMapLayer, Tile Set = assets/tiles/tileset.tres)   ← paint here
├─ Exits        (Node2D)
│  └─ ExitLeft, ExitRight, ... (Marker2D + script scripts/level/room_exit.gd)
├─ EnemySpawns  (Node2D)
│  └─ Enemy0, Enemy1, ...      (Marker2D + script scripts/level/enemy_spawn.gd)
├─ ItemSpawns   (Node2D)
│  └─ Item0, ...               (Marker2D + script scripts/level/item_spawn.gd)
├─ PlayerSpawn  (Marker2D)   START rooms only
├─ LevelExit    (Marker2D)   END rooms only (the exit door goes here)
├─ RelicSpawn   (Marker2D)   DEFENSE rooms only
├─ ShopSlots    (Node2D with Marker2Ds on the floor) + Merchant (Marker2D)   SHOP rooms only
└─ BossSpawn    (Marker2D)   MINIBOSS / BOSS rooms only (BOSS also needs LevelExit)
```

**Root script per room type:**

| Room type | Script |
|---|---|
| NORMAL, START, END, BRANCH | `scripts/level/room_template.gd` |
| DEFENSE | `scripts/rooms/defense_room.gd` |
| SHOP | `scripts/rooms/shop_room.gd` |
| MINIBOSS, BOSS | `scripts/rooms/boss_arena.gd`, with **Boss Scene** set to `warden.tscn` / `keeper.tscn` (or your own boss) |

BRANCH rooms become locked treasure rooms automatically; you don't need to add the gate yourself.

### Inspector settings on the root
- **Size Tiles:** size in tiles, including the border. The blue box in the editor shows it.
- **Room Type:** NORMAL, START, END, DEFENSE or BRANCH (treasure side room).
- **Weight:** how often the room is picked (1 = normal).
- **Min Level:** the first level the room can appear on.
- **Max Enemies:** -1 = automatic.
- **Item Chance:** chance per item marker to drop an item.

### Rules (so rooms fit together)
1. **Border = 2 tiles thick** on all sides (solid tiles), filling the whole blue box.
2. **Exits:** leave a **4-tile-wide hole** through the border and put a RoomExit marker there.
   - Set `Dir` (LEFT / RIGHT / UP / DOWN). The marker snaps onto the border by itself.
   - The **green box** shows exactly where the hole has to be.
3. **LEFT/RIGHT exits:** the floor should be right under the hole (holes are 4 tiles tall).
4. **UP exits:** the player must be able to get to **row 5** under the hole, for example with a platform there. The game adds a one-way platform in row 2 automatically.
5. **DOWN exits:** the game puts a one-way **ledge** at the bottom of the hole automatically.
6. **Jump height ≈ 3.7 tiles:** keep platforms and ledges **max 3 tiles** above where you stand.
7. **Unused exits** are filled with wall tiles automatically, so give rooms several exits for variety.
8. Use the **platform tile** (3rd tile) for one-way platforms (collision layer 7). The 4th tile is the **ledge** (layer 8): the slam can't break through it, so use it where you want the slam to stop.
9. **Markers:**
   - EnemySpawn (GROUND) goes on the floor; the marker is the enemy's feet.
   - EnemySpawn (AIR) goes anywhere in the air.
   - ItemSpawn goes on the floor.
   - Put more enemy markers than you need, because the game only uses some of them.
10. **More exits = better maps:** rooms with 3–4 exits (like `junction`, `long_hall`, `twin_level`) are what make the map branch. Rooms with only 2 exits make corridors.

The game needs at least 1 START, 1 END and a few NORMAL rooms whose exits can connect.
If a room breaks a rule, a **warning** shows up in the Output panel when a run starts.
To check everything, run the automated test: it builds 40 levels and checks for overlaps and blocked passages.

The generator also builds **connector corridors** in code to close loops; they don't need templates.
Your own tileset also works: solid tiles on collision layer 1, platforms on layer 7, ledges on layer 8.

## Folder structure
```
assets/           sprites/ (placeholder pixel art), tiles/ (tiles.png + tileset.tres)
resources/        items/*.tres (ItemData), ui_theme.tres
scenes/rooms/templates/   ← room templates (yours go here)
scenes/           player/, enemies/, combat/, effects/ (particles), items/, rooms/, ui/, run/, main/
scripts/level/    level.gd (generator), room_template.gd, room_exit.gd, enemy_spawn.gd, item_spawn.gd, room_library.gd
scripts/          autoload/game_state.gd, player/, enemies/, combat/, effects/, items/, rooms/, ui/, run/
tools/            test_runner.tscn, build_room_templates.tscn (+ room_layouts.json), build_tileset.gd
```

## Other scenes (node trees)

**Player** `scenes/player/player.tscn`
```
Player (CharacterBody2D, player.gd, group "player", Layer 2, Mask 1+7)
├─ CollisionShape2D   Capsule r5 h20, pos (0,-10)  ← origin is at the FEET
├─ Sprite (Sprite2D)  pos (0,-10)
├─ AttackPivot (Node2D)           ← scale.x follows the facing direction
│  ├─ Hitbox (hitbox.tscn, Layer 4) → Rect 26x20 at (14,-10)
│  ├─ Slash (Sprite2D)
│  ├─ HeavyHitbox (hitbox.tscn, Layer 4) → Rect 40x30 at (20,-12)   ← heavy attack
│  └─ HeavySlash (Sprite2D, slash.png, scale (1.8,1.6), orange modulate)
├─ SlamHitbox (hitbox.tscn, Layer 4) → Rect 64x22 at (0,-9)        ← landing shockwave
├─ SlamFallHitbox (hitbox.tscn, Layer 4) → Rect 20x26 at (0,-8)    ← active while slamming down
├─ SlamDust (CPUParticles2D, One Shot)
├─ RunDust (CPUParticles2D, at the feet)         ← on while running
├─ DashTrail (CPUParticles2D, pos (0,-10))       ← on while dashing
├─ HeavyCharge (CPUParticles2D, Local Coords, Sphere Surface r14, negative Radial Accel) ← heavy windup
├─ Hurtbox (hurtbox.tscn, Mask 5) → Rect 10x18 at (0,-10)
├─ Camera2D (pos (0,-24), smoothing)
└─ CoyoteTimer, JumpBufferTimer, DashTimer, DashCooldownTimer, InvincibleTimer (One Shot)
```

**Enemies** (`scenes/enemies/`):
- **Walker / Brute** (`melee_enemy.gd`): CharacterBody2D (Layer 3, Mask 1+7) → Sprite, CollisionShape2D, Hurtbox (Mask 4), AttackPivot/Hitbox (Layer 5) + Slash
- **Archer** (`archer_enemy.gd`): + Muzzle (Marker2D). Set `projectile_scene` = arrow.tscn.
- **Flyer** (`flyer_enemy.gd`): Motion Mode Floating, Mask 1, ContactHitbox (Layer 5, always active).
- Detection, patrol and combat values are grouped in the Inspector: Aggro Range, Vertical Aggro, Lose Aggro Range, Patrol Radius, ...

**Hitbox / Hurtbox** (`scenes/combat/`): reusable Area2D scenes. Instance them, turn on **Editable Children**, and give the CollisionShape2D a shape.
**Run** `scenes/run/run.tscn`: Node2D → LevelHolder, Player, HUD, PauseMenu, MapScreen, UpgradeChoice, InventoryScreen. The level is built by `level.gd`.

**Inventory** (`scenes/ui/`):
- `inventory_panel.tscn`: VBoxContainer + `inventory_panel.gd` (class `InventoryPanel`). Builds the lists and buttons in code. Used in two places:
- `inventory_screen.tscn`: CanvasLayer (layer 22, Process Mode Always, group "inventory_screen") → Dim (ColorRect), Title (Label), InventoryPanel, Hint. Opens with I, and in swap mode from `ItemPickup.take()`.
- `pause_menu.tscn`: has an InventoryPanel instance named Inventory.

**Relic pickup** `scenes/items/item_pickup.tscn`: Area2D (Layer 6, Mask 2) → Glow, Icon (Sprite2D), CollisionShape2D, SellRing (Node2D, z_index 10, the hold-to-sell ring), Prompt (Label). Constants `SELL_HOLD_TIME`, `TAP_TIME` in `item_pickup.gd`.

**Scroll** `scenes/items/upgrade_scroll.tscn`: Area2D (Layer 6, Mask 2) → Sparkles (CPUParticles2D), Icon (Sprite2D, `scroll.png`), CollisionShape2D, Label.

**Particle effects** `scenes/effects/`: hit_spark, heavy_hit_spark, enemy_death_burst, player_hurt_burst, dust_puff, gold_burst, scroll_burst, pickup_sparkle. Each one is a **CPUParticles2D** (One Shot, Explosiveness 1, Local Coords on, Color Ramp for the fade-out) with `scripts/effects/burst_effect.gd`, which plays it once and frees it. Spawn one from code with `Effects.spawn(Effects.GOLD_BURST, global_position)` (`scripts/effects/effects.gd`). To change how one looks, just edit its scene.

**Tuning the aim assist / slam:** constants at the top of `scripts/player/player.gd`:
`AIM_ASSIST_RANGE_X`, `AIM_ASSIST_UP`, `AIM_ASSIST_DOWN`, `AIM_MAX_UP`, `AIM_MAX_DOWN`, `AIM_TURN_RANGE`,
`SLAM_FALL_DAMAGE_MULT`, `SLAM_DAMAGE_MULT`.

## Tools
- **Automated test:** `godot --headless --path . --fixed-fps 60 res://tools/test_runner.tscn`
- **Rebuild the starter rooms** from `tools/room_layouts.json`: `godot --headless --path . res://tools/build_room_templates.tscn` (this overwrites the starter templates, but not your own rooms)
- **Enemy loot:** every enemy has **Coin Drop** (min/max) and **Key Drop Chance** in the Inspector (Loot group).
- **Bosses** (`scenes/enemies/warden.tscn`, `keeper.tscn`, script `boss_enemy.gd`):
  ```
  Boss (CharacterBody2D, Layer 3, Mask 1+7+8)
  ├─ Sprite, CollisionShape2D, Hurtbox (Mask 4)
  ├─ AttackPivot/Hitbox (Layer 5) + AttackPivot/Slash      ← slash attack
  ├─ BodyHitbox (hitbox.tscn, Layer 5)                     ← charge / slam landing
  └─ Muzzle (Marker2D)                                     ← arrow volley
  ```
  In the Inspector, pick the **Attacks** (`slash`, `charge`, `slam`, `volley`, `summon`), **Summon Kinds**, **Phase 2 Ratio**, **Attack Pause**, and the projectile/shockwave scenes.
- **Rebuild the TileSet:** `godot --headless --path . -s res://tools/build_tileset.gd`

## F3 – Damage pipeline
- `DamageInfo` (`scripts/combat/damage_info.gd`, RefCounted): `amount, is_crit, is_heavy, knockback, source, origin, statuses, element`.
- `Hitbox.make_info()` builds it (new Hitbox vars `statuses`, `element`). `Hurtbox.hurt(info: DamageInfo)` now emits it.
- `_on_hurt(info)` in player, `Enemy` (+ subclasses, `_can_interrupt(info)`), defense relic. Tests call `_on_hurt(hitbox.make_info())`.

## C1 – Status effects
- `StatusData` (`scripts/combat/status_data.gd`, Resource) + `.tres` in `data/statuses/` (burn, poison, bleed, freeze, stun): duration, tick, damage per tick (per stack), max stacks, slow per stack, freeze at N stacks, stuns, tint, `effect_scene`. New status = new `.tres` (+ optional `scenes/effects/status_<id>.tscn`).
- `DamageInfo.statuses` / `Hitbox.statuses` entries: a `StatusData` (1 stack) or `{"status": StatusData, "stacks": n}`.
- `StatusComponent` (`scenes/combat/status_component.tscn`, Node2D) is a child of the Player and every enemy scene. `Player._on_hurt` / `Enemy._on_hurt` call `status.apply_all(info.statuses)`. API: `apply(data, stacks)`, `has_status(id)`, `stacks_of(id)`, `speed_multiplier()`, `is_stunned()`, `clear()`. Export `immunities: Array[StringName]` (status ids). Owner must be BossEnemy -> slow/freeze/stun durations x`boss_control_mult` (0.3).
- DoT goes through `apply_status_damage(amount, tint)` on Player/Enemy (no knockback/crit/lifesteal; small number in status tint). Bleed only ticks while moving. Freeze: -20% speed per stack, frozen (stunned) at 3 stacks.
- Tint = rgb of the owner node's `modulate` (alpha untouched), so it doesn't fight hit flashes or telegraph glows. Particles: looping `CPUParticles2D` scenes `scenes/effects/status_*.tscn`, child of the component.
- Test: `tools/tests/test_c1.gd`.

## C2 – MetaState (meta progression + save v2)
Autoload `MetaState` (`scripts/autoload/meta_state.gd`), saved to `user://meta.json` (pretty JSON, `version` + `migrate()` hook; written to `.tmp` then renamed). On first run the best level is imported from the old `user://save.cfg`.
- Fields: `shards`, `unlocked`, `perm_upgrades` (id → level), `stats` (runs, deaths, kills, best_level, best_loop, total_coins, play_time), `settings` (volumes, fullscreen, screen_shake, damage_numbers, locale, keybinds), `flags`. Signal `changed`.
- API: `add_shards(n)`, `spend_shards(n) -> bool`, `is_unlocked(id)`, `unlock(id)`, `get_perm_level(id)`, `set_perm_level`, `set_flag/get_flag`, `set_setting`, `record_run({kills, coins, level, loop, time, died})`, `save()`, `load_data()`.
- Tests override `save_path` / `legacy_path`.
- Hook points (not wired yet): `GameState` game over / run end -> `record_run`; boss kill / run end -> `add_shards`; hub/shop -> `spend_shards`, `get_perm_level`; menus -> `settings`; hard-region portal -> flags.

## F2 – Audio
Autoload `Audio` (`scripts/autoload/audio.gd`, no scene): pool of 12 `AudioStreamPlayer` + 12 `AudioStreamPlayer2D` for SFX, two `AudioStreamPlayer` on bus Music for crossfading.
- `Audio.sfx("id")` or `Audio.sfx("id", world_pos)` (positional), `Audio.music("id", fade := 1.0)`, `Audio.stop_music(fade)`, `Audio.set_bus_volume(bus, linear)`.
- Buses (`default_bus_layout.tres`): Master, Music, SFX, UI.
- Bank `data/audio/sound_bank.json`: `{"sfx": {id: {file, bus, volume_db, pitch_rand}}, "music": {id: {file, volume_db}}}`. Unknown id or missing file = one warning, silence. Add music by dropping a file in `assets/audio/music/` and adding an entry under `"music"`.
- Placeholders: `python3 tools/gen_placeholder_sfx.py` regenerates the 15 wavs in `assets/audio/sfx/` and rewrites the bank's sfx part (it resets `music` to empty; edit it if you add music). Replace a sound by overwriting the file.
- Not hooked into gameplay yet (task A1).

## F5 – Text / translations
- UI text lives in `data/text/<feature>.csv` (columns `keys,en,de`); Godot imports each CSV into `<name>.<lang>.translation` files, registered in `project.godot` `[internationalization]` (fallback `en`). UI is in `data/text/ui.csv`.
- Edit text: change the cell in the CSV, run `godot --headless --import`.
- Add a key: new CSV row; in `.tscn` set the Label/Button `text` to the key (auto-translated); in code use `tr("KEY")` (+ `%` / `format()` for numbers). `HUD.show_toast()` runs its text through `tr()`, so it accepts keys or plain strings.
- Add a language: add a column (e.g. `fr`) to every CSV, re-import, then add `res://data/text/<name>.fr.translation` to `locale/translations` in `project.godot`. Switch with `TranslationServer.set_locale("de")`.
- New feature CSV: create `data/text/<feature>.csv`, import, append its `.en/.de.translation` paths to `locale/translations`.
- Not yet translated (other tasks' files): item/relic/upgrade names, run/level toasts, region names.

## U3 – InputPrompt

`scenes/ui/input_prompt.tscn` (`InputPrompt`, `scripts/ui/input_prompt.gd`). Exports: `action`, `text_before`, `text_after`, `glyphs` (Dictionary label -> pow2 Texture2D, future use; text fallback).
```
InputPrompt (HBoxContainer, input_prompt.gd)
├─ InputDevice (Node, input_device.gd)   ← tracks last device (static InputDevice.gamepad), emits device_changed
├─ Before (Label)
├─ Glyph (TextureRect, hidden unless glyphs has an entry)
├─ Key (Label, "[E]")
└─ After (Label)
```
Labels: keyboard = OS key name, mouse = LMB/RMB/MMB, gamepad = A/B/X/Y/LB/RB/Back/Start/D-pad/LS/RS/LT/RT. `InputPrompt.label_for(action, gamepad)` is static. No autoload. Test: `tools/tests/test_u3.gd`.

## C4 – Acts + loop
- `GameState.advance_level()` replaces `depth += 1`: `depth` stays the global counter; `act` (1..3), `act_level` (1..3), `loop` (0 = first playthrough). Boss when `is_boss_level()` (act_level 3). `start_next_loop()` after the act-3 boss: loop+1, everything kept.
- `LOOP_HP_MULT` 1.5 / `LOOP_DMG_MULT` 1.3 per loop multiply `enemy_hp_mult()`/`enemy_damage_mult()` (C3 moves them to balance.tres).
- `scenes/ui/ending_screen.tscn` (Control > Background, Box[Title, LoopLabel, ContinueButton]; signal `continue_pressed`) is shown by Run when the act-3 boss exit is used; Continue builds Act 1.
- HUD level label appends "Act X" / "Act X · Loop N" (`hud.set_act`). Texts: `data/text/run.csv`.
- `end_run()` calls `MetaState.record_run(...)`.

## C5 – Weapon data framework
- `scripts/weapons/attack_data.gd` (`AttackData`: windup/active/recovery, damage_mult, hitbox_size/offset, lunge, knockback, anim, statuses) and `weapon_data.gd` (`WeaponData`: id, weapon_name, type ONE_HANDED/TWO_HANDED/OFF_HAND/RANGED, rarity, icon, sprite, light_combo, heavy, statuses, price, attack_speed_mult, description).
- **Add a weapon:** create `data/weapons/<id>.tres` (Resource, script `WeaponData`, inline `AttackData` sub-resources; copy `rusty_sword.tres`) + 16x16 icon in `assets/sprites/weapons/`. `ItemDB` auto-loads it: `ItemDB.weapons`, `weapon_by_id(id)`, `random_weapon(rarity, rng)`.
- `GameState.main_hand` (default rusty_sword, reset on new run, kept on loop), `off_hand` (null); `equip_weapon(w)` (two-handed clears off_hand; off-hand refused while 2H). Player does not use them yet (W1).

## U1 – Settings menu
- `scenes/ui/settings_menu.tscn` (`SettingsMenu`, Control, process_mode always): `Box/Grid` rows of Label + control (`Master/Music/SFX/UI` HSlider, `Fullscreen`/`VSync`/`DmgNumbers` CheckButton, `Shake` HSlider, `Language` OptionButton), `Box/BackButton`. Signal `closed`. Esc/B closes; focus starts on Master.
- Stored in `MetaState.settings`: `volumes{Master,Music,SFX,UI}`, `fullscreen`, `vsync`, `screen_shake` (0..1; legacy bool ok), `damage_numbers`, `locale`. F11 (GameState) also saves `fullscreen`.
- `SettingsMenu.apply_saved()` (called in `main.gd _ready`), `shake_scale()` (used by `Player.shake`), `damage_numbers_enabled()` (used by `GameState.spawn_damage_number`).
- Instanced as `Settings` child in main menu and pause menu, opened by a `SettingsButton`. Text: `data/text/settings.csv`.

## M3 – NPC + dialog

Scenes: `scenes/npc/npc.tscn` (`Npc`), `scenes/npc/old_keeper.tscn` (example instance), `scenes/ui/dialog_box.tscn` (`DialogBox`).
```
Npc (Area2D, npc.gd; layer 6 / mask 2)       exports: npc_name (key), dialog_id, texture; signal dialog_finished(choice_id)
├─ Sprite2D            (16x32 placeholder assets/sprites/npcs/old_keeper.png)
├─ CollisionShape2D    (48x32 talk range)
├─ NameLabel (Label)
└─ InputPrompt         (action "interact", shown when player near)

DialogBox (CanvasLayer 60, process_mode always, dialog_box.gd)   signal finished(choice_id)
└─ Panel (PanelContainer) / Margin / VBox: NameLabel, TextLabel (typewriter), Choices (VBox of Buttons), Hint
```
E pressed near an NPC -> Npc spawns a DialogBox at root, `open(dialog_id)`, game paused until closed (previous pause state restored). interact / attack / ui_accept: skip typewriter, then next line; after the last line choices appear (or it closes if none). `DialogBox.open_data(dict)` also works from code.

Write a dialog: create `data/text/dialog/<id>.json`:
```json
{"lines":[{"speaker":"KEY_NAME","text":"KEY_TEXT"}], "choices":[{"id":"buy","text":"KEY_CHOICE"}]}
```
`choices` is optional (empty = closes after last line; finished("") ). All strings are keys in `data/text/dialog.csv` (`keys,en,de`; re-run `godot --headless --import`). New NPC: inherit `npc.tscn`, set `dialog_id`, `npc_name`, `texture`; connect `dialog_finished`. Test: `tools/tests/test_m3.gd`.

## W1 – Player uses weapons
`player.gd` reads `GameState.main_hand` (falls back to rusty_sword): light combo by `combo_index` from `light_combo`, heavy from `.heavy`. Per attack: windup/active/recovery (divided by attack_speed * weapon `attack_speed_mult`), `damage_mult`, `knockback`, `lunge`, hitbox size/offset (the `Hitbox`/`HeavyHitbox` CollisionShape2D shape is duplicated once in `_ready`, resized at attack start). Weapon + attack `statuses` ids resolve to `data/statuses/<id>.tres` and go into `Hitbox.statuses`. Old `COMBO_*`/`SWING_*`/`HEAVY_*` consts remain as legacy references for tests only. Test: `tools/tests/test_w1.gd`.

## R0 – RegionData

`scripts/level/region_data.gd` (`RegionData`, Resource): id, order, name_key, tint, clear_color, icon, tileset, background_scene, enemy_weights (kind -> weight), hazards, music_id, is_hard, twist_script. 9 files in `data/regions/*.tres` (6 normal + sunken_catacombs, collapsing_mine, cursed_cathedral = `is_hard`, not routed yet - task B1). Loaded by the static `RegionData.load_all()` / `normal_regions()` / `by_id()` (no autoload; adding a region = adding a .tres).
`Level.regions()` = normal regions; `level.region` = `{name (translated), tint, bg, data}`. Level applies `tint` to room tiles and passes `enemy_weights` to rooms (`RoomTemplate.enemy_weights`; empty = old default mix; brute only from level 2, x3 from level 4). Names: keys `REGION_<ID>` in `data/text/regions.csv`; HUD/map/exit prompts show `tr(name_key)`.
Room template marker `HazardSpawns` (Node2D of Marker2D, optional, unused): for region hazard tasks. Test: `tools/tests/test_r0.gd`.

## M2 – Hub

`scenes/hub/hub.tscn` (`Hub`, hub.gd), `scenes/hub/portal.tscn` (`Portal`, portal.gd). Flow: main menu Play / game over New run -> hub -> RunPortal (E) -> run.
```
Hub (Node2D, hub.gd)   signal run_requested(hard)
├─ Tiles (TileMapLayer, shared tileset, 40x14)
├─ PlayerSpawn (Marker2D)
├─ Player (player.tscn)
├─ RunPortal / HardPortal (portal.tscn; Area2D layer 6 / mask 2: Sprite, CollisionShape2D, Label, InputPrompt)
├─ OldKeeper (old_keeper.tscn)
└─ BlacksmithSpot, CollectorSpot (Marker2D, empty)
```
HardPortal is locked (grey + text) unless `MetaState.get_flag("hard_act1_unlocked")`. Text: `data/text/hub.csv`. Test: `tools/tests/test_m2.gd`.

## B8 Elite enemies
`EliteModifier` (scripts/enemies/elite_modifier.gd, Node child of the enemy, `EliteModifier.make_elite(enemy, affix)`):
```
Enemy
└─ EliteModifier (Node)
   └─ EliteAura (CPUParticles2D, scenes/effects/elite_aura.tscn, tinted per affix)
```
Elite: x2.5 HP, scale 1.25, 3x coins, 25% key. Affixes: `fast` (x1.4 speed), `shielded` (first 3 hits deal 0), `burning` (adds `burn` to enemy hitboxes), `splitting` (2 walkers on death). Chance `0.05 + 0.02*depth + 0.05*loop`, max 1 per room (rolled in `RoomTemplate._spawn_enemies`), never bosses. `GameState.force_elite = true` forces it. `_drop_shards()` is an empty TODO for M1. Test: tools/tests/test_b8.gd.


## C3 – Balance config
`scripts/data/balance.gd` (`class_name Balance`, Resource) + `data/balance.tres`. Access: `Balance.get_default()` (cached, no autoload).
Holds enemy scaling (depth/loop/hard region), prices, sell share, vault cost/chance, enemies per room, elites, drop chances, upgrade weight growth, defense room durability/waves, and placeholders for flask and shard keep %.

**How to balance:** open `data/balance.tres` in the Godot inspector and edit the grouped values; no code changes needed. New tunables: add an `@export` (with a comment) to `Balance` and read it via `Balance.get_default().x`.

## M7 – Healing flask
- Input `flask` (V / gamepad D-pad down). `GameState`: `flask_charges`, `flask_charges_max()` (Balance + perm level `flask_charges`), `flask_heal_pct()` (Balance + 0.1 x perm level `flask_heal` + run stat), `flask_disabled`, `refill_flask()` (run start + every `advance_level`, not on loop), signal `flask_changed`.
- `Player/Flask` (`scenes/player/flask.tscn`, `scripts/player/flask.gd`): drink `Balance.flask_drink_time` (0.8 s), movement x `flask_drink_speed` (0.4), a hit cancels (charge lost), heals max HP x pct at the end + `scenes/effects/flask_heal.tscn`. Won't start at full HP.
- HUD: `scenes/ui/hud_widgets/10_flask.tscn` ("Flask n/max", grey when empty/disabled). Text: `data/text/flask.csv`.

## K1 – Skill framework
- `SkillData` (`scripts/skills/skill_data.gd`: id, skill_name, description, icon, rarity, cooldown, scene, price) in `data/skills/*.tres`; `ItemDB.skills`, `skill_by_id(id)`, `random_skill(rarity, rng)`.
- **Add a skill:** scene whose root extends `Skill` (`scripts/skills/skill.gd`, Node2D; override `activate(player)`, emit `finished` when done; base frees itself) + `.tres`. See `scenes/skills/skill_base.tscn` and `test_pulse.tscn` (Skill > Hitbox[CollisionShape2D circle r36], Ring Sprite2D; `pulse_skill.gd`).
- `GameState.skills` (2 slots, null = empty), `equip_skill(slot, data)` (returns old), `skill_cd[slot]`, `skill_ready`, `start_skill_cooldown`; signal `skills_changed`. Reset on new run, kept on loop. Stat `skill_cooldown` (multiplier, default 1.0, min 0.2).
- Player child `SkillCaster` (`scripts/player/skill_caster.gd`): inputs `skill_1` (Q / gamepad RT axis), `skill_2` (R / D-pad up); `cast(slot)`.
- HUD widget `scenes/ui/hud_widgets/30_skills.tscn` (Control > Row[Slot1, Slot2: Icon, Initial, Cooldown overlay, Key]).
- Assets: `assets/sprites/skills/pulse_ring.png` 64x64 (icon: `icons/skills/test_pulse.png`).

## W2 – Off-hand framework
```
Player
└─ OffHandUser (Node, scripts/player/offhand_user.gd)
   └─ <WeaponData.offhand_scene root> (extends OffHand, scripts/weapons/offhand.gd)
```
Input `offhand` = F / gamepad LT. `OffHand` virtuals: `on_press/on_release/on_hold(player[, delta])`, `modify_incoming_damage(info)`, `is_busy()`. `OffHandUser` swaps the node when `GameState.off_hand` changes; `Player._on_hurt` passes DamageInfo through it. Equipping a 2H just unequips the off-hand (no weapon pickup scene exists yet; W7 may drop it). Test off-hand: `data/weapons/test_buckler.tres` (halves frontal damage while held). Test: tools/tests/test_w2.gd.

## M1 – Shards
- `scenes/items/shard.tscn`: same tree as coin (RigidBody2D + LootPickup, `kind = SHARD`, Sprite 8x8 `assets/sprites/items/shard.png`, PickupArea). `LootPickup.spawn_shards(parent, pos, amount)`.
- `GameState.run_shards` (reset on new run, kept on loop), `add_shards()` (x`hard_region_shard_mult` if `in_hard_region`), `shards_changed`.
- Drops: elites (`EliteModifier._drop_shards`), mini-boss/boss (`BossArena._on_boss_died`); amounts in Balance "Shards".
- On death `GameState.end_run()`: `MetaState.add_shards(floor(run_shards * shard_keep_pct()))`; game over shows collected/kept (`data/text/shards.csv`).
- HUD widget `scenes/ui/hud_widgets/20_shards.tscn`.

## A2 – Music
`tools/gen_placeholder_music.py` renders 14 seamless ~15-30 s loops (22 kHz mono, ~13 MB total) to `assets/audio/music/<id>.wav` and fills the `"music"` section of `data/audio/sound_bank.json` (sfx entries kept; `gen_placeholder_sfx.py` preserves `music` too). Ids: menu, hub, 9 region ids, boss, final_boss, ending. Looping is set in code (`Audio._load_stream` -> `AudioStreamWAV.LOOP_FORWARD`), not via .import. Hooks (1 line each): main_menu/hub/ending_screen `_ready`, `Level._instantiate` (`RegionData.music_id`, fallback region id), `BossArena.start_fight` (`boss` / `final_boss` in the last act). Replace a track = overwrite the wav. Test: tools/tests/test_a2.gd.

## R1 – Prison Depths
**Ghoul** (`scenes/enemies/ghoul.tscn`, `GhoulEnemy extends MeleeEnemy`): same tree as Walker + `Chain` (Line2D). 40 HP / 8 dmg. Chain throw (`@export` chain_range 120, windup 0.6 green glow, cooldown 4): needs line of sight; on hit deals `chain_damage` and pulls the player `pull_distance` (60 px) toward it; otherwise melee. Kind `ghoul` in `RoomTemplate.ENEMY_SCENES`, weight in `prison_depths.tres`. Sprite `assets/sprites/enemies/ghoul.png` 16x32.
**Spike trap** (`scenes/hazards/spike_trap.tscn`, `SpikeTrap`): Node2D (origin = feet) with `Sprite`, `PlayerHitbox` (layer 5, hurts player) and `EnemyHitbox` (layer 4, hurts enemies), 12 dmg. Cycle hidden 1.6 / warning 0.4 (flash) / up 0.6 (`state`, exports). Sprite `assets/sprites/hazards/spike_trap.png` 16x8.

**R1b (spike trap readability)**: `SpikeTrap` (Node2D, origin = floor surface) = `Slot` (permanent 16x4 grate, always visible, y 0..4 = flush in floor; glows red + shakes in warning), `Sprite` (16x16 spikes, region-clipped at the floor line via `spike_h`, tween-rises on UP), `Dust` (CPUParticles2D, 3 puffs on warning), `Glint` (2x2 ColorRect flicker while up), hitboxes as before. Exports `rise_time`, `shake_px`. Placer already positions at tile top (no offset change). Preview: `tools/qa/spike_preview.tscn` -> /tmp/spike_*.png.
**HazardPlacer** (`scripts/level/hazard_placer.gd`): `place(room, hazards, rng)` puts 0-2 of `RegionData.hazards` on floor cells (solid, 2 free above) at least 2 tiles from exits, enemy/item spawns, PlayerSpawn, LevelExit; called for NORMAL rooms in `populate()`; `Level` copies `RegionData.hazards` to `room.hazards`. Test: `tools/tests/test_r1.gd`.

## R2 – Toxic Sewers
**Sludge Spitter** (`scenes/enemies/sludge_spitter.tscn`, `SludgeSpitterEnemy extends Enemy`): same tree as Archer (Sprite, CollisionShape2D, Hurtbox, Muzzle, StatusComponent). 26 HP / 6 dmg, keeps `preferred_distance` 110, windup 0.7 (green glow, only heavy interrupts), cooldown 3. `fire_at(pos)` lobs a `Glob` (`scenes/hazards/glob.tscn`, Area2D, `Projectile` subclass, layer 5 / mask 1): ballistic arc with `glob_gravity`; on hit or world impact applies poison (`data/statuses/poison.tres`) and spawns a 2 s `PoisonPool` on the floor below. Kind `sludge_spitter` in `RoomTemplate.ENEMY_SCENES`, weight in `toxic_sewers.tres`.
**Poison pool** (`scenes/hazards/poison_pool.tscn`, `PoisonPool` Area2D, mask 2+3, group `hazards`): 32x8 strip, origin = bottom centre, `Sprite`, `Bubbles` (CPUParticles2D). Every `apply_interval` (0.5 s) adds `stacks` poison to any body overlapping that has a `StatusComponent`. `lifetime` 0 = permanent (region hazard), >0 = fading puddle. Sprites `assets/sprites/enemies/sludge_spitter.png` 16x16, `sludge_glob.png` 8x8, `hazards/poison_pool.png` 32x8. Test: `tools/tests/test_r2.gd`.

## R3 – Ossuary
**Bone Revenant** (`scenes/enemies/bone_revenant.tscn`, `BoneRevenantEnemy extends MeleeEnemy`): Ghoul-like tree (Sprite, CollisionShape2D 12x30, Hurtbox 16x32, AttackPivot/Hitbox+Slash, StatusComponent) + `Pile` (Sprite2D, hidden). 36 HP / 8 dmg melee. First death -> `collapsed` bone pile (no loot/kill, no `died`), reassembles after `reassemble_time` 3 s with `reassemble_hp_ratio` 0.5 (once, `reassembled`). Killing blow that is heavy (`DamageInfo.is_heavy`) or the player's ground slam (`is_final_blow()`) destroys it for good; light hits on the pile do nothing, heavy/slam smash it. Kind `bone_revenant` in `RoomTemplate.ENEMY_SCENES`, weight 3 in `ossuary.tres`. Sprites `enemies/bone_revenant.png` 16x32, `enemies/bone_pile.png` 16x8.
**Crumbling platform** (`scenes/hazards/crumbling_platform.tscn`, `CrumblingPlatform` StaticBody2D layer 7, group `hazards`; origin = tile top centre): `Sprite` (16x8), `CollisionShape2D` 16x6 one-way, `Sensor` (Area2D mask 2). Player standing on it -> shakes `shake_time` 0.5 s -> falls/fades, collision off -> back after `respawn_time` 4 s.
**Region decorator** (new optional `RegionData.decorator_script`): a RefCounted script with `decorate(level, rooms, rng)`, called by `Level._instantiate` once after all rooms are populated (normal regions too). Ossuary uses `scripts/level/decorators/crumble_decorator.gd` (`CrumbleDecorator`): replaces a random `Balance.crumble_ratio` (0.3, group "Ossuary") share of the one-way platform tiles (atlas x 2) in NORMAL rooms with crumbling platforms (holder `Crumbling` under the room, tile erased). Test: `tools/tests/test_r3.gd`.

## R4 – Frozen Ramparts
**Frost Archer** (`scenes/enemies/frost_archer.tscn`, `FrostArcherEnemy extends ArcherEnemy`): same tree as Archer (Sprite 16x32 pale blue, CollisionShape2D 10x18, Hurtbox 12x18, Muzzle, StatusComponent). 24 HP / 7 dmg. Arrows = shared `projectile.tscn`, tinted `arrow_tint`, apply `arrow_status` (`data/statuses/freeze.tres`, 1 stack). Every `volley_every` (3rd) shot is a fan of `volley_count` (3) arrows over `volley_spread_deg` (24). `ArcherEnemy` now fires via overridable `_release(dir)` / `_spawn_arrow(dir) -> Projectile`. Kind `frost_archer` in `RoomTemplate.ENEMY_SCENES`.
**Ice floor** (`scenes/hazards/ice_floor.tscn`, `IceFloor extends IcePatch`): Area2D (mask 2, origin = floor surface) > Sprite (16x8 tile repeated to 48x8) + CollisionShape2D 48x8. `lifetime` 0 = permanent (IcePatch now supports 0); uses B3's `Player.ice_contacts` / `ICE_MULT`. `width_tiles` 3 -> placer needs 3 flat floor tiles.
**Ceiling icicle** (`scenes/hazards/ceiling_icicle.tscn`, `CeilingIcicle`, group `hazards`): Node2D (origin = ceiling surface) > Sprite (8x16, hangs below), Flakes (CPUParticles2D), Trigger (Area2D mask 2, auto-sized down to the floor). Player below -> shakes `shake_time` 0.45 s -> drops a B3 `Icicle` (`scenes/combat/icicle.tscn`, freeze, `damage` 10, `fall_speed`) -> regrows after `regrow_time` 6 s. `var placement := "ceiling"`.
**HazardPlacer ceiling mode**: hazards with `placement == "ceiling"` go to `ceiling_cells()` (solid tile, 3 free cells below in all rooms, interior, over the walk span, never above an exit/spawn column) at `ceiling_spot()`; floor hazards with `width_tiles > 1` use `wide_cells()`. Region: `data/regions/frozen_ramparts.tres` (frost_archer weight 2, hazards ice floor + icicle). Test: `tools/tests/test_r4.gd`.

## R5 – Clock Tower
**Clockwork Sentry** (`scenes/enemies/clockwork_sentry.tscn`, `ClockworkSentryEnemy extends Enemy`): CharacterBody2D (layer 3) > Sprite 16x16, CollisionShape2D 16x16, Hurtbox 16x16, `Head` (Node2D, rotates) > `Barrel` (8x4) + `Muzzle`, StatusComponent. Stationary (move_speed 0, knockback_resist 1), 30 HP / 7 dmg. Aggroed + in sight -> Head turns (`turn_speed`); every `attack_cooldown` 2.5 s: glow `telegraph_time` 0.6 s, then `burst_count` 3 bolts (shared `projectile.tscn`, tinted) `burst_interval` apart. Only heavy hits interrupt -> burst cancelled + `heavy_stun_time` 1.5 s. Kind `clockwork_sentry` in `RoomTemplate.ENEMY_SCENES`, weight 2 in `clock_tower.tres`.
**Gear platform** (`scenes/hazards/gear_platform.tscn`, `GearPlatform` AnimatableBody2D layer 7, sync_to_physics, groups `hazards`/`gear_platforms`; origin = tile top centre): `Cog` (16x16, spins), `Strip` (16x8 repeated to `width_tiles`), CollisionShape2D one-way (resized at runtime). Ping-pongs `travel` px from `home` at `speed`, `end_pause` at ends; carries the player.
**GearDecorator** (`scripts/level/decorators/gear_decorator.gd`, `RegionData.decorator_script` of Clock Tower): in NORMAL rooms replaces `Balance.gear_ratio` (0.25, group "Clock Tower") of the platform RUNS (<= 5 tiles) with gear platforms (holder `Gears`), travel 3–5 tiles L/R/U/D. A run is used only if its swept path + 2 tiles head room is empty in all rooms, inside the interior, away from exit openings and UP/DOWN exit columns, with no marker/enemy/pickup on it; the platform always returns home.
**Pendulum** (`scenes/hazards/pendulum.tscn`, `Pendulum`, group `hazards`, `placement = "ceiling"`): Node2D (origin = ceiling surface) > `Arm` (rotates) > Rod (4x32), Blade (16x16), PlayerHitbox (layer 5) + EnemyHitbox (layer 4) circle r7 at `length` 34; `Mount` 16x8. Swings ±`amplitude_deg` 60 (shrunk on the first frame until the blade clears walls), `period` 2.4 s, `damage` 12. At each end of the swing: sfx `clock_tick` + blade flash (signal `ticked`). Region hazards: pendulum. Test: `tools/tests/test_r5.gd`.
## R6 – Throne of Ash
**Ember Knight** (`scenes/enemies/ember_knight.tscn`, `EmberKnightEnemy extends MeleeEnemy`): Sprite 16x32, `Shield` (Sprite2D 4x16, x mirrors with facing), CollisionShape2D 12x30, Hurtbox 16x32, AttackPivot/Hitbox 24x30 + Slash, StatusComponent. 70 HP / 14 dmg, slow (28), `knockback_resist` 0.9, not interruptible (heavy still staggers). Shield: LIGHT hits whose origin is in front are blocked (signal `blocked`, spark + shield flash); heavy hits, hazards/explosions and hits from behind go through. Turns only after the target stayed behind it for `turn_delay` 0.6 s. Attack = overhead slam: `windup` 0.8 s (sprite lifts + glows), applies `slam_status` (burn) and leaves a short `FloorFire` (B6 `floor_fire.tscn`, `fire_width` 32, `fire_time` 1.2 s) in front if there is floor. Kind `ember_knight` in `RoomTemplate.ENEMY_SCENES`. Ash King phase-2 summons now use it (`ash_king.tscn` `ember_scene`, `ember_tint` white).
**Fire vent** (`scenes/hazards/fire_vent.tscn`, `FireVent`, group `hazards`; floor mode of HazardPlacer, origin = floor surface): Sprite (16x4 grate), Column (Sprite2D 16x32, scaled to `column_height`), Smoke + Flames (CPUParticles2D), PlayerHitbox (layer 5) + EnemyHitbox (layer 4), 12x`column_height`, one hit per eruption. Cycle `idle_time` 2.5 s -> `warning_time` 0.6 s smoke -> `flame_time` 1 s column (`column_height` 32 = 2 tiles), `damage` 10 + `status` burn, hurts enemies too (no aggro). `random_start` desyncs vents. Region: `data/regions/throne_of_ash.tres` (ember_knight weight 2, hazard fire vent). Test: `tools/tests/test_r6.gd`.

## B1 – Act route
`RouteData` (`scripts/level/route_data.gd`, `data/run/route.tres`) holds one `ActRoute` per act: `first_region`, `normal_pool`, `hard_region`, `boss_scene` (placeholder Keeper). `GameState`: `region_id`, `next_region_id`, `visited_regions` (cleared each act), `hard_taken`, `region_hard`; `enter_region(id)`; `start_new_run(hard)`. Level exits offer 2 unvisited pool regions (`RouteData.exit_options`); the boss exit offers the next act's 2 options plus its hard region (skull door, prompt `"[E] ☠ " + ROUTE_HARD`, `data/text/route.csv`). Taking a hard region makes it the act's only normal level (`advance_level` skips to the boss). Hard regions scale `Balance.hard_region_scaling_levels` deeper. Hub HardPortal -> `start_run(true)` -> Sunken Catacombs when MetaState flag `hard_act1_unlocked` (set on reaching the Act 1 boss). Level: `region_id`, `exit_options`, signal `route_exit_entered(id)`; BossArena: `exit_doors` (3 `ExitDoor`s spaced 28 px around `LevelExit`). Hard-region twists are not built yet.

## M4 – Blacksmith (perm upgrades)
- `PermUpgradeData` (`scripts/meta/perm_upgrade_data.gd`): id, name_key, desc_key, icon, max_level, costs (shards per level), effect_per_level, amount_per_level. Content = `data/perm_upgrades/*.tres` (auto-loaded by `load_all()`). Level in `MetaState.perm_upgrades`.
- `PermEffects.apply_run_start()` (called from `GameState.start_new_run`): max_hp (via `upgrades`), start_coins, starting_relic (random common), sets `GameState.shop_free_reroll` (TODO: shop has no reroll yet). shard_keep / flask_charges / flask_heal are read by M1/M7.
- `scenes/hub/blacksmith.tscn` (inherits Npc, script `Blacksmith`; instanced in hub at BlacksmithSpot) -> opens `scenes/ui/blacksmith_menu.tscn` (CanvasLayer, pauses; Root/Box/{Title, ShardsLabel, Scroll/List rows (label + buy Button), CloseButton}). Texts: `data/text/blacksmith.csv`. Placeholder sprite reuses old_keeper.png; perm upgrade icons unset.

## K2 – Skill pack A
- Skills (`data/skills/*.tres` + `scenes/skills/*.tscn` + `scripts/skills/*_skill.gd`), all numbers `@export` on the scene root:
  - **Fire Bomb** (COMMON, cd 8): `Node2D[Hitbox r40, Sprite2D]`; arcs in facing direction (`throw_speed`, `gravity`), ray-checks World+Enemies, explodes on contact or after `fuse` 1.2 s: 20 dmg + burn.
  - **Bear Trap** (COMMON, cd 10): `Node2D[Hitbox rect, Sprite2D]`; placed at feet, arms after 0.3 s, first hit: 15 dmg + `root` + `bleed`, one-shot; expires after 15 s.
  - **Frost Nova** (RARE, cd 12): `Node2D[Hitbox r56, Ring Sprite2D]`; 10 dmg + 2 freeze stacks.
- New status `data/statuses/root.tres` (3 s, `stuns = true`, no damage).
- `SkillData.lootable` (default true); `test_pulse` = false; `ItemDB.random_skill` skips non-lootable.
- Effects (one-shot `BurstEffect`): `scenes/effects/fire_bomb_explosion|bear_trap_snap|frost_nova_burst.tscn`.
- Assets: `assets/sprites/skills/fire_bomb|bear_trap|frost_nova.png` 16x16 placeholders (pulse_ring.png reused for the nova ring).

## B3 – Frost Colossus (Act 2 boss) + B4 phase 2
`scenes/enemies/frost_colossus.tscn` (`FrostColossus extends BossEnemy`, same node tree as keeper.tscn, 1100 HP, sprite `assets/sprites/bosses/frost_colossus.png` 64x64). Attacks: `charge` (base), `ice_slam` (0.6 s telegraph, shockwaves both ways + 3 `IcePatch`es per side), `icicle_rain` (5 `Icicle`s, 7 in phase 2, one always on the player); exports `icicle_scene`, `ice_patch_scene`, `patch_offsets`. Phase 2 (<50% HP): faster, rain 3x as likely, base "summon" calls flyers. `BossEnemy._extra_options(dist)` = new hook for subclass attacks.
`scenes/hazards/ice_patch.tscn` (`IcePatch` Area2D, Mask 2, 32x8, `lifetime` 3 s): raises `Player.ice_contacts`; Player accel/friction x`ICE_MULT` (0.2) on the floor while > 0. `scenes/combat/icicle.tscn` (`Icicle extends Projectile`): warning line, falls, applies freeze (2 stacks). Boss name: `tr("BOSS_FROST_COLOSSUS")` (`data/text/bosses.csv`, registered in project.godot). `BossArena` now spawns `RouteData.act_route(act).boss_scene` in BOSS rooms (act 2 = Frost Colossus, acts 1/3 Keeper). Test: tools/tests/test_b3.gd. Phase 2 / arena / drops: see B4.

## W3 - Shield
```
Shield (Node2D, scripts/weapons/shield.gd, extends OffHand)
└─ ReflectArea (Area2D, mask 5 EnemyAttack) ── CollisionShape2D 16x28 + Sprite2D (shield.png 16x16)
```
`scenes/weapons/shield.tscn` is shared by `data/weapons/wooden_shield.tres` (COMMON) and `iron_shield.tres` (RARE: uses the `rare_*` exports). Hold `offhand` = frontal damage x`front_mult` (0.3), player speed x`held_speed_mult` (0.6, via new `OffHand.speed_mult()` read in player.gd). First `parry_window` (0.15 s): frontal hit negated (Player._on_hurt returns when amount <= 0), attacker `stun_time` = `stun_seconds` (1.5), `Player.next_hit_crit` set (consumed by `_roll_crit()`), enemy Projectiles in ReflectArea flip to layer 4 and fly back (x`reflect_damage_mult`). Flash: `scenes/effects/parry_flash.tscn`. Test: tools/tests/test_w3.gd.

## W4 – Parry dagger (off-hand)
```
ParryDagger (Node2D, scripts/weapons/parry_dagger.gd, extends OffHand)
└─ Pivot (Node2D, scale.x = facing)
   ├─ RiposteHitbox (Hitbox, layer 4)
   └─ StabHitbox (Hitbox, layer 4)
```
`data/weapons/parry_dagger.tres` (RARE). Tap `offhand`: 0.25 s parry window; a hit in it is negated (amount 0, Player._on_hurt returns early), attacker gets stun 1 s, player i-frames 0.4 s, riposte hitbox (x3 damage stat, crit) + `scenes/effects/riposte_flash.tscn`. No hit: stab (0.6x) at the window's end. Cooldown 0.6 s. All numbers `@export` on the scene root. Test: tools/tests/test_w4.gd.

## W5 – Projectiles + Bow
```
Player
└─ BowHandler (Node2D, scripts/weapons/bow_handler.gd, scenes/weapons/bow_handler.tscn)
   └─ ChargeBar (Node2D, charge_bar.gd – placeholder bar above head)
Projectile (Area2D/Hitbox, scenes/combat/projectile.tscn, scripts/combat/projectile.gd)
```
`projectile.tscn` (was arrow.tscn) is shared: default layer 16 (EnemyAttack, archer); BowHandler sets layer 8 (PlayerAttack). `max_hits` = Hurtboxes hit before it vanishes. Bow = `WeaponData.Type.RANGED` (counts as two-handed); `player.gd` skips melee while `bow.is_active()`. Hold `attack` to charge (0.25/0.5/0.8 s = x0.6/1.0/1.6, release before 0.25 s cancels), full charge pierces 2 enemies (max_hits 3 counts one stop); `heavy_attack` = 3-arrow spread. Aim = held direction (left/right/down/`jump`=up, 8 dirs), default facing. All tunables are @export on BowHandler. Test: tools/tests/test_w5.gd.

## K6 – MP
- `GameState.get_max_mp()` = `Balance.max_mp` (50) + stat `max_mp` + 10 x perm level `max_mp`. Refilled on new run and each `advance_level()`; kept on loop. Balance group "MP": `max_mp`, `mp_regen_per_sec` (4), `mp_on_hit` (1 per melee/heavy hit).
- Player child `ManaRegen` (`scripts/player/mana_regen.gd`) regens each frame during a run (not paused), scaled by stat `mp_regen` (default 1.0).
- `SkillData.mp_cost`; `SkillCaster.cast` needs cooldown ready AND `spend_mp(cost)`, else emits `GameState.mp_denied`.
- HUD widget `scenes/ui/hud_widgets/40_mp.tscn` (HBox > Bar, Label; flashes red on `mp_denied`).
- Content: upgrades `max_mp_0_15_0`, `mp_regen_0_0_25`; perm upgrade `max_mp` (3 levels, texts in `data/text/k6.csv`).

## U4 – HUD v2 (Blasphemous-style)
All elements are own scenes in `scenes/ui/hud/` (scripts `scripts/ui/hud/`); frames are NinePatchRects with pow2 placeholder textures (`assets/sprites/ui/`), repaint-safe.
```
HUD (CanvasLayer, hud.tscn)
├─ TopLeft (VBox)
│  ├─ Vitals (vitals.tscn: PortraitFrame>Portrait 32x32, HPFrame>HPBar>HPLabel, MPFrame>MPBar, FlaskRow)
│  │   └─ FlaskRow (flask_row.tscn: Bottles[TextureRect 8x12 per max charge], Prompt=InputPrompt "flask")
│  ├─ RelicRow (relic_row.tscn: relic_icon.tscn 12x12 = Fallback ColorRect + Icon; uses ItemData `icon` if present)
│  └─ Widgets (HBox, auto-filled from scenes/ui/hud_widgets/, may be empty)
├─ CurrencyPanel (top-right, currency_panel.tscn: Frame, Row[Coins, Shards, Keys = currency_entry.tscn], Info "Act X · Region")
├─ SlotBar (bottom-right, slot_bar.tscn: MainHand, OffHand, Skill1, Skill2 = slot.tscn)
│  └─ Slot: Frame(NinePatch 24x24)>Content[Fallback, Icon, Initial, Cooldown], Cross (two-hander), MpCost; Prompt=InputPrompt(action)
└─ DefensePanel, BossPanel, Toast, Fade (unchanged)
```
Skill MP cost: `SkillData.get("mp_cost")`, hidden if null/0. Off-hand slot is greyed + crossed while a two-handed/ranged main hand is equipped. Old `hud_widgets/10_flask, 20_shards, 30_skills` removed. Test: tools/tests/test_u4.gd.

## M5 – Collector (blueprints)
- `ItemData`/`WeaponData`/`SkillData` got `unlocked_by_default` (true) + `unlock_cost`. Locked: relics blade_of_ages, wings_of_dawn, vampire_fang; weapons iron_shield, parry_dagger, hunting_bow; skill frost_nova (60-140 shards). `ItemDB` pools (`random_relic`/`random_weapon`/`random_skill`) use `ItemDB.is_available(item)` = default OR `MetaState.is_unlocked(id)`. Ids: `ItemDB.item_id()` (relic = file name).
- `scenes/items/blueprint_pickup.tscn` (`BlueprintPickup` Area2D, layer 32/mask 2: Icon (item icon, blueprint-tinted), CollisionShape2D, Label). `BlueprintPickup.maybe_drop(parent,pos,chance)` for a random locked item without found blueprint: elites 5% (`elite_modifier.gd`), mini-bosses/bosses 35% (`boss_arena.gd`); Balance group "Blueprints". Pickup sets MetaState flag `blueprint_<id>` + HUD toast (HUD now in group "hud").
- `scenes/hub/collector.tscn` (inherits Npc, script `Collector`; hub at CollectorSpot) -> `scenes/ui/collector_menu.tscn` (same layout as blacksmith menu; `CollectorMenu.try_unlock(id)` = spend_shards + unlock). Texts: `data/text/collector.csv`. Test: tools/tests/test_m5.gd.

## W6 – Off-hand ranged (throwing knives, hand crossbow)
```
ThrowingKnives (Node2D, scenes/weapons/throwing_knives.tscn, scripts/weapons/throwing_knives.gd, extends OffHandLauncher)
HandCrossbow (Node2D, scenes/weapons/hand_crossbow.tscn, scripts/weapons/hand_crossbow.gd, extends OffHandLauncher)
└─ Pivot (Node2D, scale.x = facing) └─ Sprite (hand_crossbow.png, dimmed while reloading)
ThrowingKnife / CrossbowBolt (Area2D + Projectile script, scenes/weapons/throwing_knife.tscn / crossbow_bolt.tscn, layer 4 PlayerAttack, mask 1)
└─ Sprite, CollisionShape2D
KnivesWidget (HBox, scenes/ui/hud_widgets/50_knives.tscn, scripts/ui/hud_widgets/knives_widget.gd)
├─ Label "HUD_KNIVES", Pips (HBox, one knife_pip.png per max charge, built at runtime), Regen (ProgressBar 16x4)
```
`OffHandLauncher` (scripts/weapons/offhand_launcher.gd, extends OffHand) = shared base: `launch(player, dir)` spawns `projectile_scene` toward `facing` with damage = stat damage x`damage_mult`, `projectile_knockback`, `heavy`, `fire_sfx`. Data: `data/weapons/throwing_knives.tres` (common, 75) and `hand_crossbow.tres` (rare, 110), both lootable (shop/vault/drops via ItemDB auto-load).
- Knives: tap `offhand` = throw (x0.5, 320 px/s, 0.15 s cooldown); 3 charges, one regenerates every 2.5 s (`charges_changed` signal, `regen_progress()`). Joins group `offhand_charges` – the widget polls that group (shown only while knives are equipped).
- Crossbow: tap = heavy bolt (x1.5, 380 px/s, knockback 260, `heavy` = staggers), 1.6 s reload (`is_loaded()`), 0.12 s recoil (`is_busy`).
- Sfx: `knife_throw`, `knife_regen`, `crossbow_shot`, `crossbow_reload`. Text: `data/text/w6.csv`. All numbers are @export on the scene roots. Test: tools/tests/test_w6.gd.

## W7 – Weapon + skill loot (incl. K4)
```
EquipmentPickup (Area2D, scenes/items/equipment_pickup.tscn, scripts/items/equipment_pickup.gd; layer 6, mask 2)
├─ Glow, Icon (Sprite2D), CollisionShape2D, SellRing (Node2D), Prompt (Label: name, rarity, stats)
```
`equipment` = WeaponData or SkillData. Tap E = take (swap; replaced gear drops as new pickups), hold E = sell. Weapons by type to main/off-hand (2H also drops the off-hand; off-hand refused while 2H). Skills: first empty slot, else slot 1 (Q) is replaced. Static helpers: `EquipmentPickup.spawn/equip/roll/stats_text`. Shop pedestals roll weapon/skill (`Balance` group "Loot": shop_weapon_chance 0.25, shop_skill_chance 0.2); vaults (vault_equipment_chance) and mini bosses (miniboss_equipment_chance) drop them too. Inventory panel lists main hand, off-hand, skills Q/R. Shields, bow, dagger now lootable. Test: tools/tests/test_w7.gd.

## W8 – Weapon packs (W8 1H, W9 2H, W10 status)
Data only in `data/weapons/` (rarity / price / locked = Collector unlock cost):
| id | type | rarity | price | notes |
|---|---|---|---|---|
| broadsword | 1H | common | 60 | balanced, 30x22 box |
| hand_axe | 1H | common | 65 | 3rd hit + heavy apply bleed |
| rapier | 1H | rare | 110 | 4-hit fast thrusts, crit_bonus 0.2-0.4, lunge heavy; locked 80 |
| mace | 1H | rare | 100 | big knockback, heavy 35% stun |
| greatsword | 2H | rare | 140 | slow, 48x34 / 64x44 arcs |
| war_hammer | 2H | legendary | 220 | heavy = stun + shockwave; locked 140 |
| spear | 2H | common | 90 | 52-64 px thrusts, lunges |
| ember_blade | 1H | rare | 120 | burn on every hit |
| venom_dagger | off-hand | rare | 95 | quick poison stab; locked 80 |
| frost_spear | 2H | legendary | 200 | freeze stacks, long reach; locked 120 |
| serrated_bow | ranged | rare | 110 | bow with bleed arrows (BowHandler uses weapon statuses) |

New generic `AttackData` fields (used by `player.gd`): `status_chance` (0..1, the attack's own statuses; weapon statuses always apply), `crit_bonus` (added to crit_chance; `_roll_crit(bonus)`), `spawn_scene` (spawned at the heavy hit, `setup(source, damage, statuses)`).
```
HammerShockwave (Node2D, scenes/weapons/hammer_shockwave.tscn, AttackShockwave: damage_mult 0.5, radius 36, knockback, duration 0.25, burst_fx dust_puff)
├─ Hitbox (layer 4 PlayerAttack, CircleShape2D r36 at (0,-6), heavy)
└─ Ring (Sprite2D 32x16, scale/alpha tween, then queue_free)
VenomDagger (scenes/weapons/venom_dagger.tscn = parry_dagger.tscn with VenomDagger extends ParryDagger: parry_window 0.06, stab 0.8x, cooldown 0.35, hit_statuses [poison] on Stab/Riposte hitboxes)
```
Fix: `OffHandUser` is now a Node2D (was Node, so off-hand hitboxes sat at world 0,0 and never hit enemies). `test_m5` locked count is now `>= 7`. Test: `tools/tests/test_w8.gd`.

## R9 – Sunken Catacombs (darkness)
```
Level
├─ Twist (darkness_twist.gd = RegionData.twist_script)
├─ CanvasModulate (very dark)
├─ Player/PointLight2D (r~90, soft 128px texture, group "light_sources")
└─ Room/Lantern* (scenes/level/lantern.tscn: Area2D + Sprite + InputPrompt "interact"; E adds PointLight2D r~140, group "light_sources")
Lurker (scenes/enemies/lurker.tscn, lurker_enemy.gd extends MeleeEnemy): 34 HP, fast; Sprite alpha 0 unless inside any enabled "light_sources" light.
```
1-2 lanterns per room on floor spots (HazardPlacer cells). Lights are only created when lit, so <= ~12 active. `lurker` added to RoomTemplate.ENEMY_SCENES. Test: tools/tests/test_r9.gd.

## R10 – Collapsing Mine
- `CollapseTwist` (`scripts/level/twists/collapse_twist.gd`, Node, set as `collapsing_mine.tres` `twist_script`): `critical_path(rooms)` = BFS start -> nearest END over rooms whose connected exits share a door position; spawns the front.
- `scenes/level/collapse_front.tscn` (`CollapseFront` Node2D: Wall Polygon2D, Embers CPUParticles2D, child `CollapseWarning`): starts after `delay` (Balance `collapse_delay` 6 s), moves along room centres at `collapse_speed` 38 px/s; each room it reaches gets `collapse_zone.tscn` (`CollapseZone` Node2D: Hitbox layer 5 re-armed every `collapse_tick` 0.5 s for `collapse_damage` 25, source in group `hazards`; `Rocks` + `Dust` CPUParticles2D). Falling rocks (`scenes/hazards/falling_rock.tscn`) drop near the player in rooms ahead of the front.
- `scenes/ui/collapse_warning.tscn` (own CanvasLayer 90, red vignette shader + `player.shake` pulses within 200 px of the front).
- Sapper (`scenes/enemies/sapper.tscn`, `SapperEnemy extends Enemy`, 28 HP): chases, `plant_bomb()` -> `scenes/hazards/sapper_bomb.tscn` (`SapperBomb`, PlayerHitbox layer 5 + EnemyHitbox layer 4, fuse 1.2 s, radius 40). Kind `sapper` in `RoomTemplate.ENEMY_SCENES`, weight 3 in the region. Balance group "Collapse". Test: `tools/tests/test_r10.gd`.

## R11 – Cursed Cathedral (hard)
- `data/regions/cursed_cathedral.tres` → `twist_script = scripts/level/twists/curse_twist.gd` (child "Twist" of the level, `setup(level)`): sets `GameState.force_elite`, `no_health_orbs`, `flask_disabled`; makes already-spawned enemies elite (random affix); adds `scenes/effects/curse_motes.tscn` (CPUParticles2D, follows camera).
- Flags are cleared in `GameState.enter_region()` / `start_new_run()`. Shards x`Balance.curse_shard_mult` (3.0) in `GameState.add_shards` when `region_id == "cursed_cathedral"`.
- `scenes/enemies/penitent.tscn` (`PenitentEnemy` extends Enemy): CharacterBody2D > Sprite, CollisionShape2D, Hurtbox, StatusComponent. 40 HP, slow walker; on death spawns `PenitentBlast` (Node2D, 0.6 s telegraph, r=48, 25 dmg to player + enemies). Placeholder sprite `assets/sprites/enemies/penitent.png` 16x32 (copy of ghoul).

## R8b – Small dense room pack
- 14 new NORMAL templates in `scenes/rooms/templates/` (generated from `tools/room_layouts.json`, weight 1.5): `warren`(+`_b`) 24x16, `climb_shaft`(+`_b`) 14x24, `burrow`(+`_b`) 26x14, `crypt_steps`(+`_b`) 22x18, `broken_stair`(+`_b`) 28x16, `cistern` 20x20, `tight_cross` 22x20, `ratline` 18x12, `well_shaft` 14x24. `_b` = mirrored. Each: 2–4 exits, several floor levels, short platforms, pillars/low nooks, a drop-through shortcut, 5–8 EnemySpawns (1–2 AIR), ≥3 tiles apart and ≥3 tiles from exit holes. Same node tree as every room template.
- Big open rooms are rarer: `great_hall`, `twin_level`, `twin_level_b`, `pit_room`, `junction`, `junction_b` weight 0.4 (`long_hall` already 0.4).
- Test `tools/tests/test_r8b.gd`: size/exits/markers per new room, exit-to-exit reachability (BFS over standable 1x2 cells, jump 3 up / 5 across, drop-through platforms, UP/DOWN passages as added by `RoomExit.open_passage`), 100 generator seeds. Reuse its BFS when adding rooms (add the name to `NEW_ROOMS`).
- Note: rebuilding from the JSON rewrites every starter template's unique_ids; only commit the files you actually changed.

## R8 – Region room pack
- 18 NORMAL templates (weight 1.5) in `scenes/rooms/templates/`, generated from `tools/room_layouts.json`, 3 per normal region: Prison Depths `pd_cell_block`, `pd_oubliette`, `pd_chain_gallery`; Toxic Sewers `ts_sluice`, `ts_pipe_maze`, `ts_drain_shaft`; Ossuary `os_bone_niches`, `os_charnel_steps`, `os_skull_well`; Frozen Ramparts `fr_battlement`, `fr_ice_chimney`, `fr_watch_steps`; Clock Tower `ct_gear_loft`, `ct_pendulum_hall`, `ct_bell_climb`; Throne of Ash `ta_cinder_stair`, `ta_ash_vault`, `ta_brazier_pit`. Compact (14x24 shafts or 22-28 x 16-20), 3-4 exits, 3-row step tiers, 6-8 EnemySpawns (2 AIR). Same node tree as every room template.
- New `RoomTemplate.regions` (`PackedStringArray` of `RegionData.id`, empty = every region); `RoomLibrary` meta `regions`; `Level._filter` skips templates of other regions (so hard regions never get them). JSON layouts take an optional `"regions": [...]`.
- `build_room_templates.tscn` takes `-- --only=name1,name2` to rebuild just those layouts (other templates keep their unique_ids).
- Test `tools/tests/test_r8.gd` (extends test_r8b: same per-room checks incl. exit reachability), 3 rooms per normal region, 20 seeds x every region: complete levels, rooms only in their own region.

## U2 – Keybind remapping
- `scripts/ui/keybinds.gd` (`Keybinds`, static): `ACTIONS` (15 gameplay actions), `rebind(action, event)` replaces the action's primary keyboard key / gamepad input (the one InputPrompt shows); if another gameplay action used it, that action gets the old input (swap, returns its name). Defaults = `ProjectSettings "input/<action>"`, so `ui_*` (menu E/Q) are never changed. Saved as `MetaState.settings["keybinds"]` = {action: [{t:key|mouse|pad|axis,...}]} (only actions differing from default); `apply_saved()` (called by `SettingsMenu.apply_saved`), `reset_to_defaults()`. After every change all InputPrompts (group `input_prompts`, new `refresh()`) update.
- Settings menu: new `ControlsButton` (S_CONTROLS) above Back opens the child `Keybinds` (keybind_menu.tscn); settings' MenuInput is gated while it's open.
```
KeybindMenu (Control, keybind_menu.gd, process ALWAYS; signal closed; open())
├─ Dim (ColorRect)
└─ Box (VBox): Title, Header (Action/Keyboard/Gamepad labels), Scroll (follow_focus) > Rows (VBox, rows added in code),
   Status (Label: "press a key…" / swap warning), ResetButton, BackButton
KeybindRow (HBox, keybind_row.gd; signal rebind_requested(action, pad)): Name (Label), Key (Button), Pad (Button)
```
- Keys: W/S rows, A/D keyboard ↔ gamepad column, E = capture ("…"), next key (keyboard column) or pad button / trigger (gamepad column) binds; Esc / Q cancel the capture (so Q itself can't be captured; reset restores it), Q/Esc otherwise = back. Text: `data/text/settings.csv` (S_KB_*, S_ACT_*).
- Test: `tools/tests/test_u2.gd`.

## U9 – Keyboard-only menus (Dark Souls style)
- `project.godot` overrides `ui_accept` (E, Enter, KP Enter, Space, pad A), `ui_cancel` (Q, Esc, pad B), `ui_up/down/left/right` (W/S/A/D, arrows, D-pad, left stick). E/Q only act on focused controls; menus pause the game and HUD has no focusable controls (tested).
- `scripts/ui/menu_nav.gd` (`MenuNav`, static): `focus_first`, `focus_index`, `link` (wrapping neighbours), `make_lr_adjustable` (A/D toggles CheckButtons / cycles OptionButtons; sliders do it natively).
- `scripts/ui/menu_input.gd` (`MenuInput`, Node added by `MenuInput.attach(host, focus_root, on_back, gate)`): Esc backs on press, Q / pad B back on **release** (so the press can't also fire skill_1 / dash after unpausing); refocuses the first button if focus got lost; adds the prompt bar. Buttons fire on release too (Godot default), so E can't re-trigger `interact` pickups.
- `scenes/ui/menu_prompts.tscn` (`MenuPrompts`, HBoxContainer bottom-right): `Confirm`, `Back` = `input_prompt.tscn` (actions ui_accept / ui_cancel) → "[E] Confirm  [Q] Back" (pad: [A]/[B]). Text: `data/text/menu_nav.csv`.
- Wired: main menu, pause (+ inventory panel rows: W/S rows, A/D inside a row, focus kept after sell/drop), settings, game over, ending, inventory/swap screen, upgrade choice (A/D, no back), Blacksmith, Collector (first affordable row focused, scroll follows focus), dialog (W/S choices, E picks; `Hint/NextPrompt`), map (Q closes).
- Gold focus frame: `resources/ui_theme.tres` (project theme) `focus` styles for Button / CheckButton / OptionButton / HSlider.
- Test: `tools/tests/test_u9.gd` (real key events via `Input.parse_input_event`).

## B10 – Warden rework
Mini boss `scenes/enemies/warden.tscn` now uses `scripts/enemies/warden_boss.gd` (`WardenBoss extends BossEnemy`). Base HP = `Balance.warden_hp` (550, group "Bosses"); arena level/loop scaling on top. Drops unchanged.
- Attacks: slash, charge (base) + shield_bash (short knockback + 0.6 s stun), leap_slam (lands on the player's spot, small shockwaves both ways), chain_sweep (wide low swipe – jump it). Every telegraph 0.4–0.7 s (`min_windup`) = color flash + lean-back pose.
- Choice: `close_weights` / `far_weights` (by `close_range`), never 3× the same (`BossEnemy._choose_attack` hook). Phase 2 (50 %): faster, adds `combo` (2 slashes), roars once → 2 walkers (`roar_summons`).
```
Warden (CharacterBody2D, WardenBoss) ... as before, plus
  AttackPivot/ShieldBash  (warden_shield_bash.tscn: Hitbox L5 26x32 + Shield sprite)
  AttackPivot/ChainSweep  (warden_chain_sweep.tscn: Hitbox L5 112x10 at ground + Chain sprite = ground telegraph)
shockwave_scene = scenes/combat/warden_shockwave.tscn (small, short-lived Projectile)
```

## B5 – The Ash King (Act 3 final boss, phase 1)
`scenes/enemies/ash_king.tscn` (`AshKing extends BossEnemy`, same node tree as frost_colossus.tscn, 1500 HP, sprite `assets/sprites/bosses/ash_king.png` 64x64, base `attacks` empty). Attacks via `_extra_options`: `sword_combo` (3 telegraphed swings, last one 1.4x damage + forward lunge), `fire_pillars` (4-6 `FirePillar`s across the arena, one under the player, erupt after 0.8 s), `dive` (vanishes up, `DiveShadow` follows the player 1 s, slams down at the shadow, shockwaves both ways). Phase 2 (<50% HP, base): faster, `fire_pillars` extra entry (twice as often). Full phases 2/3 = B6.
`scenes/hazards/fire_pillar.tscn` (`FirePillar extends Hitbox`, layer 16, `telegraph` 0.8, `eruption_time` 0.45, applies `data/statuses/burn.tres`), `scenes/hazards/dive_shadow.tscn` (`DiveShadow` Node2D, drawn ellipse). Exports on the boss: `fire_pillar_scene`, `dive_shadow_scene`, `pillar_count`, `dive_height`, `dive_follow_time`. Act 3 boss in `data/run/route.tres`; name key `BOSS_ASH_KING` in `data/text/bosses.csv`. Test: tools/tests/test_b5.gd.

## B6 – Ash King phases 2/3 + death, B7 – Ending + loop
- `AshKing` (`scripts/enemies/ash_king.gd`, `phase2_ratio` 0.6, `phase3_ratio` 0.25): each phase change = `_roar()` (cancels attack, `invulnerable` for `roar_time`, glow, `player.shake`). Phase 2: summons `ember_count` Embers (`ember_scene` = walker.tscn tinted orange, burning hits, group `ember_summons`), new options `burning_floor` (arena floor in `floor_sections`, every other one burns, then the rest), `summon_embers` (when none alive). Phase 3: faster (`phase3_speed`), both arena edges burn until death, `fire_wave`. Arena floor span is raycast (layer 1) at fight start (`arena_span()`), fallback home ± `arena_half_width`. Death: `dying` → slow-mo (`death_slowmo_scale` for `death_slowmo_time` real s) with `ember_burst` pulses, own hazards removed, then normal death → BossArena drops shards + legendary.
```
FloorFire (Area2D, scenes/hazards/floor_fire.tscn, FloorFire extends Hitbox; layer 5, group hazards/floor_fires)
├─ CollisionShape2D (width = FloorFire.width), Flames (CPUParticles2D, rect emission)
FireWave (Area2D, scenes/hazards/fire_wave.tscn, FireWave extends Hitbox; layer 5, group hazards/fire_waves; launch(dir, speed, travel))
├─ CollisionShape2D 12x24 (jumpable), Visual > Sprite (fire_wave.png 16x32), Flames
EmberBurst (CPUParticles2D one-shot, scenes/effects/ember_burst.tscn)
EndingScreen (CanvasLayer 100, scenes/ui/ending_screen.tscn, EndingScreen)
└─ Root > Background, Box[Title, Text (typewriter), Prompt (InputPrompt interact), Stats, LoopLabel, Buttons[ContinueButton, HubButton]]
```
- Ending: lines `line_keys` (LORE_ENDING_1..3 from `data/text/lore.csv`), E/accept/attack = finish line → next line → choices. "Continue to Loop N" = `GameState.start_next_loop()` (inventory kept); "Return to hub" = `GameState.end_run(false)` (all run shards kept) → `Run.hub_requested` → Main shows hub.
- `GameState.loop_start_msec`, `clear_loop()` → `MetaState.record_clear(loop, time)` (stats `clears`, `fastest_clear`); `start_next_loop()` → `MetaState.record_loop(n)` (`best_loop`). HUD: currency panel already shows "Act X · Loop N" when loop > 0. Texts: `data/text/run.csv` (END_*). Test: `tools/tests/test_b6.gd`.

## U7 – Tutorial
- `scenes/tutorial/tutorial.tscn` (`Tutorial`, `scripts/tutorial/tutorial.gd`): 5 hand-built rooms in one TileMapLayer (1 move/jump + drop-through, 2 jump+dash over a pit, 3 light/heavy on dummies, 4 off-hand + skill + flask, 5 relic pickup + coins + shop pedestal). Gives a tutorial loadout (`offhand_id` wooden shield, `skill_id` fire bomb); room 4 `RefillZone` keeps MP/flask full and lowers HP to `refill_hp_pct`; `PitResets` teleport back. `finish(completed)` sets `MetaState` flag `tutorial_done` (also on skip), resets the run state, emits `finished(completed)`.
- Skippable: `SkipPortal` next to the spawn, or pause menu → abandon. Started by main menu Start Run while the flag is unset (first run), by the main menu `TutorialButton` (right of Start, A/D), and by the hub `TutorialPortal`.
- Layout is (re)generated by `tools/build_tutorial.tscn` (overwrites the scene; edit in the editor afterwards).
```
Tutorial (Node2D, tutorial.gd)
├─ Tiles (TileMapLayer), PlayerSpawn (Marker2D), Player, SkipPortal / ExitPortal (portal.tscn)
├─ Signs (Node2D) > SignMove, SignDrop, SignDash, SignAttack, SignHeavy, SignOffhand, SignSkill, SignFlask, SignRelic, SignCoins, SignShop
├─ Dummies (Node2D) > Dummy1..3 (training_dummy.tscn)
├─ PitResets (Node2D) > DashPit (Area2D mask 2) > Respawn (Marker2D)
├─ RefillZone (Area2D mask 2), Pickups (Node2D) > Relic (item_pickup), Coin1..6, ShopPedestal
└─ HUD, PauseMenu
TutorialSign (Area2D layer 0 mask 2, tutorial_sign.gd; text_key, actions, joiner): Sprite, CollisionShape2D,
   Panel (VBox, shown while the player is inside) > Text (Label), Prompts (HBox, one InputPrompt per action → shows the current rebound key)
TrainingDummy (StaticBody2D layer 3 mask 0, training_dummy.gd; signal hit; never dies): Sprite, CollisionShape2D, Hurtbox (mask 4)
```
- Main: `main.gd` `show_play()` (tutorial if flag unset, else hub), `show_tutorial()`; `MainMenu.tutorial_pressed`, `Hub.tutorial_requested`. Text: `data/text/tutorial.csv` (TUT_*, MENU_TUTORIAL, HUB_PORTAL_TUTORIAL).
- Test: `tools/tests/test_u7.gd`.
## B9 – Boss presentation (shared)
`scenes/ui/boss_presentation.tscn` (`BossPresentation`), started by `BossArena.start_fight()` with one call: instantiate, `add_child`, `play(boss, music_id)`. Works for every `BossEnemy` (Warden, Keeper, region bosses, Ash King).
BossPresentation (Node, boss_presentation.gd) -> Card (CanvasLayer, layer 20) -> Root (Control, full rect, mouse ignore)
  -> Band (ColorRect) -> Name (Label), Title (Label)
(+ a temporary Camera2D child during the intro)
- Name card: `BossEnemy.name_key` / `epithet_key` (text in `data/text/boss_presentation.csv`; empty name_key -> `boss_title`).
- Camera: own top-level Camera2D pans/zooms to the boss and back (real time), then the player camera is current again. The player camera is never modified; player input is never locked.
- Music: `Audio.music(id)` – `BossEnemy.music_id` wins, else arena default (`miniboss` / `boss` / `final_boss`). On death the previous track comes back.
- Death: `Engine.time_scale = slowmo_scale` for `slowmo_time` real seconds (held against hit-stop, restored on free). `BossEnemy.presentation_slowmo = false` skips it (Ash King has its own).
- Tunables: exports on the scene root (card fade/hold, camera times/zoom, slow-mo scale/time).

## M6 – Codex screen, L2 – Lore notes
`scenes/ui/codex_screen.tscn` (`CodexScreen`), opened with `CodexScreen.open(any_node)` (pauses, restores the pause state on close). Entry points: main menu `CodexButton` (in QuitRow: Quit → D → Credits → D → Codex), pause menu `CodexButton` (between Settings and Abandon, so Abandon stays last), hub `CodexLectern` (E).
```
CodexScreen (CanvasLayer, layer 25, process always, codex_screen.gd)
└─ Root (Control) > Dim (ColorRect), Box (VBox)
   ├─ Title, TabRow (HBox: Weapons, Relics, Skills, Lore, Stats, Regions Labels), CountLabel
   ├─ Body (HBox) > Scroll > List (VBox, one Button per entry) | Detail (VBox) > IconFrame (ColorRect) > Icon (TextureRect), NameLabel, DescLabel
   └─ Hint   (+ MenuInput / MenuPrompts added at runtime)
CodexLectern (hub, inherits npc.tscn, codex_lectern.gd): talk() opens the codex
LoreNote (Area2D layer 6 mask 2, lore_note_pickup.gd `LoreNotePickup`) > Icon (Sprite2D), CollisionShape2D
```
- Keys: W/S entries, A/D tabs (wraps), E select, Q/Esc close. Unseen items/regions/notes = "???" + black silhouette of the icon, no text.
- Data: `CodexScreen.entries_for(tab)`; progress in `CodexBook` (static, `scripts/meta/codex_book.gd`) = arrays in `MetaState.flags`: `codex_seen`, `lore_notes`, `regions_visited`. Hooks (one line each in GameState): `item_picked_up`, `equip_weapon`, `equip_skill`, start weapon, `enter_region`.
- Lore notes: `LoreNoteData` .tres in `data/lore_notes/` (auto-loaded; id, order, title_key, body_key, optional region_id = preferred region). 20 notes, text in `data/text/lore_notes.csv`. Level calls `LoreNotePickup.place_in_level()` after the scrolls: chance `Balance.lore_note_chance` (0.35) / `lore_note_chance_hard` (0.75), one uncollected note on a normal-room spot.
- Text: `data/text/codex.csv` (CX_*). Tests: `tools/tests/test_m6.gd`, `test_l2.gd`.

## U6 – Main menu v2 + credits + pause polish
- Main menu: `Background` = `scenes/ui/menu_background.tscn` (dark base, radial glow, rising embers, vignette – all generated, no files), title with outline/shadow + gold line, `VersionLabel` bottom-left (`application/config/version`, else `MainMenu.fallback_version` "0.1.0-dev"), `CreditsButton` right of Quit (A/D; W/S from it act like from Quit; vertical Start/Settings/Quit order unchanged).
- `scenes/ui/credits_screen.tscn` (`CreditsScreen`, `scripts/ui/credits_screen.gd`): reads `credits_path` (default `res://data/text/credits.txt`; `# Heading` (tr()'d), `## comment`, empty line = spacer). Auto-scrolls (`auto_scroll_speed`), W/S hold to scroll (`manual_scroll_speed`, auto resumes after `auto_resume_delay`), E on Back / Q / Esc closes (`closed` signal). Export note: add `*.txt` to the export include filter.
- `scenes/ui/confirm_box.tscn` (`ConfirmBox`, reusable): `ask(text)`, signals `confirmed` / `cancelled`; No focused first, A/D switch, Q/Esc = No.
- Pause menu: framed panel + gold title; Abandon opens `ConfirmAbandon` (ConfirmBox) before `abandon_requested`.
- Text: `data/text/u6.csv` (MENU_CREDITS, MENU_VERSION, CREDITS_*, PAUSE_CONFIRM_ABANDON, CONFIRM_YES/NO).
```
MainMenu (Control, main_menu.gd)
├─ Background (menu_background.tscn), Box (VBox) > Title, TitleLine, Subtitle, Spacer,
│     StartRow > StartButton, TutorialButton; SettingsButton; QuitRow > QuitButton, CreditsButton; BestLabel
├─ VersionLabel, Settings (settings_menu.tscn), Credits (credits_screen.tscn), MenuInput, MenuPrompts
MenuBackground (Control, mouse ignore) > Base (ColorRect), Glow (TextureRect), Embers (Node2D) > Particles (CPUParticles2D), Vignette (TextureRect)
CreditsScreen (Control, always) > Dim, Box (VBox) > Title, Scroll (ScrollContainer, bar hidden) > Lines (VBox, built from file), BackButton
ConfirmBox (Control, always) > Dim, Panel (PanelContainer) > VBox > Message, Buttons > NoButton, YesButton
PauseMenu (CanvasLayer) > Dim, Frame (Panel), Box > Title, TitleLine, Resume/Settings/AbandonButton; Inventory, Settings, ConfirmAbandon
- Test: `tools/tests/test_u6.gd`.

## Q1 – Content validation
`tools/tests/test_q1.gd` (no scene) scans the project and fails once per problem:
- every `data/**/*.tres` loads; weapons/skills/regions/perm_upgrades have an `icon` whose file exists; `name_key`/`desc_key`/`effect_per_level` resolve in a `data/text/*.csv` with non-empty `en` + `de`; display names non-empty; `id` = file name.
- dialog JSON keys and `tr("KEY")` literals resolve the same way; every CSV's `.en/.de.translation` is in `project.godot`, no stale `.translation` without CSV.
- every `sound_bank.json` entry has its file; every id from `Audio.sfx/music("x")`, `*_sfx`/`music_id` values (scripts, .tscn, .tres) and region music is registered.
- every PNG under `assets/` is pow2; every room template (not `_*`) is a `RoomTemplate` with tiles, exits inside the room and the markers its type needs (START PlayerSpawn, END LevelExit, DEFENSE RelicSpawn, SHOP ShopSlots+Merchant, boss BossSpawn(+LevelExit)).
- regions: unique ids, enemy kinds exist in `RoomTemplate.ENEMY_SCENES`; route: 3 acts, known regions, hard/normal flags match, boss scenes exist, every region reachable.
- Allowlist (`ICON_FIELD_MISSING`): relics, upgrades, statuses have no icon field yet (G3).
## K3 – Skill pack B
All numbers are `@export` on the scene roots (`scripts/skills/*_skill.gd`); data in `data/skills/*.tres`; sfx `skill_turret_shot`, `skill_barrier`, `skill_barrier_break`, `skill_shadow_step`; text keys `data/text/skills_k3.csv`.
CrossbowTurret (Node2D, crossbow_turret_skill.gd)   RARE, cd 16, 25 MP
├─ Sprite2D (crossbow_turret.png, feet at 0)
└─ Muzzle (Marker2D, 0,-11)
RelicBarrier (Node2D, relic_barrier_skill.gd)       COMMON, cd 14, 15 MP
└─ Bubble (Sprite2D, pulse_ring.png x0.5)
ShadowStep (Node2D, shadow_step_skill.gd)           COMMON, cd 6, 10 MP
- **Crossbow Turret:** placed at the feet, `lifetime` 8 s; every `fire_interval` 0.8 s shoots a `projectile.tscn` bolt (layer PlayerAttack, `bolt_damage` 6, texture `crossbow_bolt.png`) at the nearest living enemy in `shot_range` 160 with line of sight (World only).
- **Relic Barrier:** follows the player, joins group `player_barrier`; `Player._on_hurt` calls `absorb(amount) -> int` on every barrier (hook after the parry check). Absorbs `absorb_amount` 30, breaks when used up or after `max_duration` 12 s. A new cast replaces the old barrier.
- **Shadow Step:** teleports `distance` 72 px in facing direction (World ray, stops `wall_margin` before walls), short i-frames, sets `Player.next_hit_crit`.
- Effects: `scenes/effects/shadow_step_puff.tscn`, `relic_barrier_break.tscn`. Test: `tools/tests/test_k3.gd`.
## K5 – Synergy content
New stats in `GameState.BASE_STATS` (all 0 = off; usable by relics, upgrades, weapons): `status_damage` (StatusComponent tick on enemies x(1+v)), `block_power` (shield-blocked hits x(1-v), max 0.9), `dmg_vs_burning` (Enemy._on_hurt, player-sourced hits on burning enemies x(1+v)), `parry_heal` (HP healed in Player._on_hurt when the off-hand negated a hit), `flask_heal` (already read by `flask_heal_pct()`). `skill_cooldown` existed.
- Relics (`data/relics/`): Plague Censer (+30% status dmg), Tower Buckle (blocks -40%), Sage Beads (skills -15% cd), Alchemist's Vial (flask +15%), Cinder Idol (RARE, +20% vs burning), Duelist's Mark (RARE, parry heals 10), Archmage Sigil (LEGENDARY, -30% skill cd, +50% status dmg, -15 max HP).
- Upgrades (`data/upgrades/`): status_damage 15%/35%, block_power 15%, skill_cooldown -8%/-18%, dmg_vs_burning 20%, parry_heal 5, flask_heal 10%/20%.
- Test: `tools/tests/test_k5.gd`.

## U5 – Inventory v2
- `scenes/ui/inventory_entry.tscn` (`InventoryEntry`, HBoxContainer): `Select` Button > `Content` HBox > `Icon` (TextureRect 16×16, shows `item.icon` if the resource has one, else hidden) + `Name` Label; `Actions` HBox (Drop / Sell / ...). Focus or hover emits `hovered`.
- `scenes/ui/item_tooltip.tscn` (`ItemTooltip`, top_level PanelContainer) > `VBox` > `Name`, `Kind`, `Desc`, `Vs`, `Stats`. `show_for(res, ref)`; static `compare(res, ref)` gives per-stat deltas (`better` 1/-1; cooldowns + MP cost: lower is better).
- `InventoryPanel`: sections WEAPONS / SKILLS / RELICS / BACKPACK / UPGRADES, one shared tooltip. Compare: weapon/skill = none (equipped), relic slot vs backpack relic, swap mode: slots vs the new relic.
- Text: `data/text/u5.csv` (`INV_SKILLS`, `INV_SLOT_*`, `TT_*`, `TT_STAT_<STAT>`).
## U8 – Map v2 (route tab)
- Map screen (M / Tab) has two tabs, switched with A / D (`ui_left`/`ui_right`): **Rooms** (old room map, `View`) and **Route**. `map_screen.tscn` adds `Tabs` (HBox: Rooms, RouteTab labels) and `Route` (instance of `scenes/ui/route_map.tscn`); `MapScreen.show_tab(Tab.ROOMS|ROUTE)`.
- `scenes/ui/route_map.tscn`: RouteMap (Control, `route_map.gd`, class `RouteMap`) → LoopLabel (Label), Columns (HBoxContainer). `refresh()` builds one VBox per act (Header, then per level `Entry_<id>` [Icon, Name] + `Doors` row of `Door_<id>` labels; chosen door green with ">", hard = ☠ + red; unreached act "???"). Only the current loop is shown.
- Region icons: `RouteMap.region_icon(region_id, hard)` returns a colored placeholder square – swap that one function for real icons.
- `GameState.route_log` (cleared in `start_new_run`): one dict per level `{loop, act, level, region, hard, doors}`, appended by `enter_region()`; `set_route_doors(ids)` (called by Run after computing exit options) stores the offered doors. Texts: `data/text/map_route.csv`. Test: `tools/tests/test_u8.gd`.
## A1 – SFX hooks
No new nodes. One-line `Audio.sfx("id", global_position)` hooks in player, flask, shield/parry dagger, Enemy, Hitbox/Projectile (enemy attacks), BossEnemy, boss/defense rooms, pickups, shop pedestal, gate, exit door, portal, MenuInput, pause menu. The Audio autoload connects `SceneTree.node_added` and gives every `BaseButton` (`pressed` -> `ui_confirm`, `focus_entered` -> `ui_move`) and `Slider` (focus) UI sounds automatically. New signal `Audio.sfx_played(id)` (tests/debug). Id list: `docs/ASSETS.md` (A1). Test: `tools/tests/test_a1.gd` (all ids load, all `Audio.sfx("literal")` ids exist, key events play).
## B4 – Frost Colossus phase 2 + arena + drops
Phase 2 at `phase2_ratio` (50%): invulnerable roar (`frost_colossus_roar_time`, blue flashing + shake, cancels the current attack) -> `freeze_arena()`: permanent `IcePatch`es (lifetime 0, group `frozen_edges`) over `frozen_edge_width` px at both arena walls + a `FrostBlizzard`. New phase-2 attacks: `ice_spikes` (line of floor spikes running towards the player) and `frost_nova` (ring around the boss, then freezing burst). Boss-spawned hazards are freed on death. All tunables + HP in `Balance` group "Frost Colossus (B4)".
Drops: `BossEnemy.drop_shards` / `drop_blueprint_chance` (-1 = Balance default) are read by `BossArena`; the Colossus sets them from Balance (35 shards, blueprint 100%) + the arena's normal legendary + 2 health orbs.
- `scenes/hazards/ice_spike.tscn` (`IceSpike extends Hitbox`, group `ice_spikes`): Area2D (Layer 5, Mask 0, origin = floor) > Sprite (16x32, shown on eruption) + CollisionShape2D 12x28. Draws a floor marker for `telegraph`, then active `eruption_time`, freeze 1 stack.
- `scenes/combat/frost_nova.tscn` (`FrostNova extends Hitbox`, group `frost_novas`): Area2D (Layer 5, Mask 0) > Sprite (64x64 ring, scaled to `radius`) + CollisionShape2D (circle, radius set in code). Draws a growing ring for `telegraph`, then active `active_time`, freeze `status_stacks`, spawns `frost_nova_burst` effect.
- `scenes/hazards/frost_blizzard.tscn` (`FrostBlizzard`, groups `hazards`, `blizzards`): Node2D (origin = arena floor center) > Snow (CPUParticles2D placeholder). Every `interval` s `drop_wave()`: `count` telegraphed B3 Icicles inside `span`, first one on the player.
- FrostColossus exports (Phase 2 group): `ice_spike_scene`, `frost_nova_scene`, `blizzard_scene`, `patch_width`. Test: tools/tests/test_b4.gd.

## L3 – Dialog content
Text: `data/text/l3_dialog.csv` (78 keys, en + de). Dialogs/barks: `data/text/dialog/*.json`, resolved by `scripts/npc/dialog_picker.gd` (`DialogPicker`, static).
- Dialog file (old format still works): top-level `lines`/`choices` = fallback; `"speaker"` default; `"variants": [{"if", "lines", "random", "choices", "set_flag"}]` – first matching variant wins, `random` adds one random line. Lines may be plain keys.
- Bark file: `{"barks": [{"if", "lines": [keys], "set_flag"}]}` -> `DialogPicker.pick_bark(id)` returns one random key.
- Conditions (`if`): `flag`, `not_flag`, `min/max_runs`, `min/max_deaths`, `min/max_clears` (MetaState), `min/max_loop` (GameState.loop), `min_best_loop`, `chance`.
- Npc: new export `bark_id` + node `BarkLabel` (Label above the head, shown on approach). `Npc.talk()` opens `DialogPicker.pick(dialog)`.
  Old Keeper `old_keeper_intro` (first meeting, after first clear, hard portal unlocked, loops, deaths, 9 hints), Blacksmith `blacksmith_barks`, Collector `collector_barks`.
- Shopkeeper (`merchant.gd`): `bark_id = "shopkeeper_barks"`, `greet()`.
- Boss intros: `BossPresentation` card got `Band/Line` (Label); file `intro_<name_key lowercased>.json` (e.g. `intro_boss_keeper`). New boss = add that file, no scene edit. `card_hold` 1.8 -> 2.6.
- Ending: `EndingScreen.dialog_id = "ending"` (lines by loop), `loop_bark_id = "ending_loop"` (loop label, keys contain `%d`).
- Flags set: `l3_met_old_keeper`, `l3_ok_clear_told`, `l3_ok_hard_told`, `l3_met_blacksmith`, `l3_met_collector`, `l3_met_shopkeeper`, `l3_met_<boss>`.
Test: `tools/tests/test_l3.gd`.

## W11 – Weapon acquisition + falling drops
- Shops: `shop_weapons_min..max` (balance) random slots always hold a weapon pedestal; other slots roll as before.
- Price: `GameState.weapon_price(w)` = `weapon_price_base * w.power_score() * weapon_price_rarity_mult[rarity] * depth scaling`. `WeaponData.power_score()` (Rusty Sword ≈ 1) uses DPS, attack speed, reach, hitbox height, statuses, 2H; weapons without melee attacks use `price` as designer value. `EquipmentPickup.shop_price()/sell_price()` use it.
- Drops: `Enemy.can_drop_weapon` (off for bosses) → `EquipmentPickup.maybe_drop_weapon()` (normal/elite chances + rarities in balance). Only unlocked weapons roll (`ItemDB.random_weapon`).
- `DropFall` (scripts/items/drop_fall.gd) – child Node of a pickup; ray-cast gravity, bounce, one-way platforms only from above, pops out of walls, stays put if no floor below. Added to:
```
HealthOrb (Area2D)          EquipmentPickup / ItemPickup / BlueprintPickup (Area2D)
├─ Sprite (bobs once landed) └─ … + DropFall (Node, foot_offset 0)
├─ CollisionShape2D
└─ DropFall (Node, foot_offset 4)
```
## G3 – Icons + pickup visuals
- `Icons` (scripts/data/icons.gd, static): `get_icon(kind, id)`, `of(res)`, `rarity_color(res)`, `ids(kind)`, `icon_path(kind, id)`, `fallback()`. Kinds = data folders + `pickups`. Paths/regeneration: docs/ASSETS.md "Icons (G3)".
- `icon: Texture2D` added to ItemData, UpgradeData, StatusData; every data `.tres` points at its icon (tools/make_icons.tscn patches new ones).
- `scenes/items/pickup_visual.tscn` – `PickupVisual` (Sprite2D, outline ShaderMaterial local-to-scene, script pickup_visual.gd)
  - Glow (Sprite2D, show_behind_parent, radial GradientTexture2D)
  Used as node `Icon` in item_pickup / equipment_pickup / blueprint_pickup / shop_pedestal, `Crystal` in defense_relic, `Sprite` in shard / key_pickup. API: `show_content(res)`, `show_icon(tex, color)`; exports world_size, bob_amplitude, bob_speed, glow_alpha, outline_color.
- ExitDoor: new child `RegionIcon` (Sprite2D, hidden) + `set_region_icon(tex)`; Level route doors show the target region icon.
- HUD widget `scenes/ui/hud_widgets/60_statuses.tscn` (HBoxContainer, status_widget.gd): one 12x12 icon per status on the player.

## S1 – Start kits + visible weapons
- **Start kits:** `data/run/start_kits.tres` (`StartKits` → `kits: Array[StartKit]`, each `id`, `weight`, `main_pool`, `off_pool`). `Main.start_run()` calls `GameState.apply_start_kit()` after `start_new_run()`: weighted kit, one random weapon per pool (off-hand skipped with a 2H). Kits: `shield_1h` (1H + Worn Shield), `two_handed` (2H), `ranged_offhand` (1H + Worn Throwing Knives / Worn Hand Crossbow). Tutorial doesn't call it (keeps Rusty Sword + shield). `GameState.start_kits_enabled` (test runner sets false so old tests keep the Rusty Sword start), `GameState.start_kit_id`.
- **Worn weapons** (`data/weapons/worn_*.tres`): common, `lootable = false`, price 10-15, no statuses, damage scaled down from their base weapon (≈ Rusty Sword DPS). Off-hand variants: `scenes/weapons/worn_throwing_knives.tscn` / `worn_hand_crossbow.tscn` (inherited scenes, weaker numbers); Worn Shield uses `shield.tscn`.
- **Held weapons:** `scenes/player/held_weapons.tscn` (`HeldWeapons`, Node2D, first child of `Player/AttackPivot` → flips with facing) > `OffHand` (Sprite2D, z -1, behind body), `MainHand` (Sprite2D). Texture = `held_dir + id + ".png"` else type fallback (exports). Melee main hands rotate: windup raise → swing on the active frame (reads `player.slash/heavy_slash.visible`, combo hit 2 swings upward) → back to idle. Rotations are exports. `shield.gd`: its own sprite now only shows while blocking.
- **HUD:** `scenes/ui/hud_widgets/60_weapons.tscn` (VBox > `Main`, `Off` Labels, rarity-colored) + "Picked up: <weapon>" toast on `GameState.weapon_equipped` (new signal, emitted by `equip_weapon()`). Text: `data/text/s1.csv`.
- **Drop sim:** `godot --headless --path . res://tools/qa/weapon_drop_sim.tscn -- --seeds=10 [--unlock_all]` counts weapons per run (vaults, shops, simulated mini-boss rolls).
- Test: `tools/tests/test_s1.gd`.
## Q2 – Generator stress test
- `tools/qa/gen_stress.tscn` (Node `GenStress`, `tools/qa/gen_stress.gd`), slow, not in the suite:
  `godot --headless --path . --fixed-fps 60 res://tools/qa/gen_stress.tscn -- --seeds=200 [--from=0]` (split with `--from` to run 2 in parallel). Prints `PROBLEM …` lines + `GEN STRESS DONE levels=… problems=…`, exit code 1 on problems.
- Per seed: every region (normal + hard) at loop 0 and 1, plus each act's boss stage, built like `Run._build_next_level`. Checks: no errors logged (Logger hook), START + END/BOSS present, a door for every route option, every connected exit meets another room, all rooms joined to START, every exit door on a floor and reachable from the spawn (tile walk/jump model, `jump_tiles` 7, locked gates = walls), shop/mini boss/relic rooms reachable, ≥1 key per key gate and every guarded key not in a wall + reachable, collapse path START→END joined room by room and not through a locked room.
- `tools/tests/test_q2.gd`: same checks, 5 seeds. Fixed: route doors in boss arenas (3 doors) were placed inside the wall → `Level._door_offsets()` keeps all doors inside the room (`DOOR_SPACING`, `DOOR_WALL_MARGIN`).
## G2 – Character sprites + animations
- `EnemyAnimator` (scripts/enemies/enemy_animator.gd, Node child `Animator`): read-only, maps the parent's existing state to animations (dead/dying/collapsed → death; attacking/shooting/busy/sentry `state`/flyer swoop → telegraph until the strike (attack hitbox active, Slash visible, `windup` elapsed or windup glow ended) → attack; hit → hurt; moving → walk/fly; NPC dialog/bark/speech → talk; else idle). No AI changes; hurt flash / telegraph tints still go to `sprite.(self_)modulate`.
- `Enemy.sprite` is now `AnimatedSprite2D` (node `Sprite`, flipped by `facing` as before). Every enemy/boss scene:
```
Enemy (CharacterBody2D)
├─ Sprite (AnimatedSprite2D, sprite_frames = assets/sprites/<enemies|bosses>/<id>.tres, feet = body bottom)
├─ … (CollisionShape2D, Hurtbox, AttackPivot … unchanged)
└─ Animator (Node, enemy_animator.gd)
```
- `npc.tscn`: new `Sprite` (AnimatedSprite2D, frames set by old_keeper / blacksmith / collector) + `Animator`; the old `Sprite2D` (static `texture`) stays for non-character NPCs (codex lectern).
- `merchant.tscn`: `Stall` (instance of `scenes/items/merchant_stall.tscn`: Node2D + Sprite2D, decorative, no collision, drawn behind) + `Sprite` (AnimatedSprite2D, 64x64 frames) + `Animator`; speech label moved up.
- Art: `python3 tools/gen_sprites.py [ids]` (docs/ASSETS.md "G2"). `test_qa_geometry` now measures frame 0 of `idle` for AnimatedSprite2Ds.
## FIX3 – Off-hand aim, boss intro, K3 texts, export, Q0
- W6 `OffHandLauncher.aim_dir()`: 8 directions from held input (left/right, `jump` = up, `move_down` = down), else facing.
- B9 `BossArena.start_fight()`: `boss.hold_for_intro()` (idle, `hurtbox.invincible`) until `BossPresentation.intro_finished`, then `boss.activate()`.
- K3 skills store text keys in `skill_name`/`description`; names shown via `tr()` (`EquipmentPickup.equip_name`, `ItemDB.item_name_of`, slot bar).
- `export_presets.cfg`: "Windows Desktop" -> `build/windows/RelicKeep.exe`, include filter `*.txt` (credits).
- Q0: `GameState.fixed_seed` (0 = random). The core play test pins it + `seed()` and uses its own `user://test_core_meta_<pid>.json`; guarded keys are tracked from the first frame (magnet could take one before tracking began).

## G4 – VFX + game feel
- `Effects.spawn_id(id, world_pos, flip_x, tint)` loads `scenes/effects/<id>.tscn` (cached); all one-shots join group `vfx`, capped by `Balance.fx_max_active`. Ids: docs/ASSETS.md.
- New one-shot scenes (CPUParticles2D root + burst_effect.gd, additive material `resources/fx_additive.tres`): `status_pop`, `status_tick`, `skill_cast`, `elite_spawn`, `collapse_dust` (not additive).
- Hooks: StatusComponent apply/tick, SkillCaster.cast, EliteModifier.make_elite, CollapseFront.collapse_room, FallingRock impact (dust), shield / parry-dagger parry (hit-stop + shake).
- Balance group "VFX / game feel (G4)": `hitstop_enabled/scale/max/parry`, `shake_scale/parry`, `fx_max_active`, `fx_max_particles`, `fx_status_pops`. Settings key `hitstop` (bool, default true, no UI yet) also disables hit-stop.
## G1 – Player animations
- `Player/Sprite` is now an `AnimatedSprite2D` (position (0,-16), feet on the body bottom, `sprite_frames` = `assets/sprites/player/player.tres`). `player.gd` only changed the `sprite` var type; it still sets modulate (dash/heavy/slam tints), visible (i-frame blink), scale (squash) and flip_h.
- `Player/Animator` (Node, `scripts/player/player_animator.gd`, `PlayerAnimator`): read-only; `pick_animation()` maps player state -> animation (priority: death, hurt, drink, slam, dash, heavy_windup/heavy, attack_1..3, parry/block from the off-hand, jump/fall, land, run, idle). Attacks restart on every swing.
- Art: `python3 tools/gen_sprites.py player` (spec `PLAYER`, poses `player_poses`); front hand at ~(5,-8) from the feet = `HeldWeapons/MainHand` grip.
## R7 – Region tilesets + parallax backgrounds
- `RegionData.tileset` (render-only TileSet, `assets/tiles/regions/<id>.tres`) + `RegionData.background_scene` (`scenes/backgrounds/<id>.tscn`): swap a region's look = change one field.
- Collision is untouched: every room keeps its logical `Tiles` layer (`assets/tiles/tileset.tres`, atlas x 0/1 solid, 2 platform, 3 ledge); `Level` hides it and adds `RegionTiles.attach()` next to it.
```
Room
├─ Tiles (TileMapLayer, logical, hidden, collision; script TileChangeNotifier set at runtime -> cells_changed)
└─ TilesVisual (TileMapLayer, region_tiles.gd, region TileSet, no physics; auto-tiles from Tiles, re-tiles changed cells deferred)
Level
└─ Background (first child, Node2D z_index -100 absolute)
   ├─ Far (Parallax2D scroll (0.1, 0), repeat x) └─ Sprite (512x256, y 104 = bottom of the 640x360 screen)
   ├─ Mid (Parallax2D scroll (0.3, 0.3), repeat x+y) └─ Sprite (512x256)
   └─ Fog (Parallax2D scroll (0.5, 0), autoscroll) └─ Sprite (512x256, god rays + ground fog)
```
- Auto-tiling: own 4-neighbour mask (no Terrain sets, cheaper), inner corners, deep fill, deterministic decorations (cell hash, no level RNG). Tunables `@export` on `RegionTiles`.
- Art: `python3 tools/gen_tilesets.py [region ids]` (layout in docs/ASSETS.md "R7"). Hub/tutorial: see R12.
## FIX4 – HUD weapon names, hub/door sprites, keeper advice, route map fit, weapon power
- **HUD:** `scenes/ui/hud_widgets/90_weapons.tscn` (was 60_weapons; 60 was shared with 60_statuses) – `WeaponsWidget` (VBoxContainer, `top_level`, anchored bottom-right, ends 4 px above the `SlotBar`) > `Main`, `Off` (Labels, right-aligned, ellipsis). Takes no space in `TopLeft/Widgets`. Slot tooltips (`HudSlotBar`) show weapon/skill names.
- **Hub portal** `scenes/hub/portal.tscn`: Portal (Area2D) > `Sprite` (swirl sheet, hframes 4, tinted `tint`), `Arch` (stone archway, untinted), CollisionShape2D, Label, InputPrompt. Locked = dark swirl + grey arch.
- **Exit door** `scenes/rooms/exit_door.tscn`: ExitDoor > `Sprite` (glow sheet, hframes 4, tinted by lock state), `Frame` (stone frame), RegionIcon, CollisionShape2D, Prompt.
- **Codex lectern:** new art only (`assets/sprites/npcs/codex_lectern.png`). Art: `tools/gen_hub_props.py`.
- **Old Keeper:** `scenes/npc/old_keeper.tscn` now uses `scripts/npc/old_keeper.gd` (`OldKeeper extends Npc`); the choice "Show me your wares" (did nothing) became "Any advice?" (`advice`) → a one-line dialog with a random hint from `advice_keys`.
- **Route map (U8):** door names one per line; door/region names fill the act column, end in "…" and show the full name as tooltip.
- **Weapon power (W11):** melee adds weighted knockback, control statuses (stun/freeze/root) and AoE (attacks with `spawn_scene`); bows use `weapon_bow_power`; off-hands score themselves via `OffHand.power_score(bal, weapon)` (Shield/TestBuckler: block, ParryDagger/VenomDagger: stab + parry, OffHandLauncher: sustained/burst damage + knockback). `price` is only used if that returns < 0. Factors: Balance group "Weapon power (FIX4)".
- **Settings:** `settings_menu.tscn` Box/Grid > `HitstopLabel` (key `S_HITSTOP`) + `Hitstop` (CheckButton) → `MetaState.settings["hitstop"]` (bool, default true, saved); read with `SettingsMenu.hitstop_enabled()` (G4 reads the key in GameState).
## R12 – Hub + tutorial tiles
- `Hub` / `Tutorial` root exports `tileset` (render-only TileSet, R7 layout) + `background_scene`; `_ready` calls `RegionTiles.dress(root, $Tiles, tileset, background_scene)` (null = old flat look).
```
Hub / Tutorial
├─ Background (added first, scenes/backgrounds/{hub,tutorial}.tscn: Far/Mid/Fog Parallax2D)
├─ Tiles (logical, hidden, collision)
└─ TilesVisual (RegionTiles, runtime)
```
- Art: `python3 tools/gen_tilesets.py hub tutorial` (styles in `EXTRA`; no data/regions file is patched).
## Q3 – Performance pass (Intel UHD 630, Compatibility)
```
Level
└─ PerfCuller (Node, scripts/level/perf_culler.gd, added last by Level._instantiate)
```
- Every `perf_cull_interval` s it compares against the current Camera2D view: idle enemies (no target, not aggroed, no relic, on floor/flying, not a BossEnemy, not busy) more than `perf_enemy_margin` px off-screen stop `_process`/`_physics_process` + `Animator` + `Sprite` (process_mode DISABLED); collision, hurtbox, timers, tweens and statuses keep running, a hit aggroes → wakes. Looping CPUParticles2D (not one-shot / "vfx") pause while their reach is off-screen; PointLight2Ds in "light_sources" hide while off-screen. No camera = no culling. Stats in `PerfCuller.stats`.
- Catacombs (`DarknessTwist`): the parallax `Background` gets `light_mask = 0` unless `perf_light_background` (lit full-screen layers were the main fill-rate cost).
- Tunables: Balance group "Performance (Q3)". Perf report: `godot --headless --path . --fixed-fps 60 res://tools/perf/perf_report.tscn -- [--regions=a,b] [--frames=N] [--no-cull] [--no-lights]` (with GPU: `xvfb-run -a godot --path . --rendering-driver opengl3 ...`, `--shot=dir`). Prints `PERF <region> frame … ms, draws, nodes, enemies asleep, emitters off, lights`.

## FIX6 – Keeper advice, flask sip VFX, sewer background lines, key wall guard
- **Old Keeper "Any advice?":** `DialogPicker.pick()` – a variant without its own `"choices"` now keeps the file's top-level choices (before, the always-matching last variant had none, so the advice choice never showed).
- **Flask sip:** `Flask` spawns `scenes/effects/flask_sip.tscn` (CPUParticles2D + burst_effect.gd, green droplets) at `sip_offset` (mirrored with facing) at drink start and every `Balance.flask_sip_interval` (group "FIX6") while drinking; `Flask.sips` counts them.
- **Toxic Sewers green lines:** cause = bright 2×22 px slime lines baked into the Mid parallax layer (`toxic_sewers_mid.png`), much brighter than the dark pipe they hung from, so they read as green bars floating in the room. `tools/gen_tilesets.py` now draws outlet stubs with a short dim trickle instead.
- **Keys in walls:** `LootPickup` (keys, coins, shards) – the magnet only starts with a clear line of sight (`solid_mask`), lets go when the player is dead or more than `magnet_range * magnet_release_mult` away, and `_guard_solid()` moves a pickup found inside a solid tile back to its last free position (or the nearest free spot, `unstick_steps` × 8 px).
