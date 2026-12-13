# Relic Keep – Roadmap & Agent Task List (v4, 2026-12-03)

Every task below is sized for ONE Sonnet agent (medium effort) in a fresh context.
Agents follow `docs/AGENT_RULES.md` (project copy: `claude/agent_rules.md`).
Tasks in the same wave run in parallel; a wave starts when the previous one is merged + tested.
Status: `[ ]` open · `[~]` running · `[x]` merged · `[!]` failed/needs redo.

## Design decisions (user, 2026-12-03)
- **Run = 3 acts**, each ends with a boss: Act 1 → Keeper of Relics, Act 2 → Boss 2, Act 3 → final boss. Killing the final boss → ending text → back to the start as **Loop +1 (NG+)**: only difficulty goes up, **nothing is removed** (items, weapons, skills, upgrades, coins, keys all kept). Endless.
- **No fixed route.** Inside an act you either take the **normal route** (2 levels, each exit offers 2 regions from the act pool) or the act's **hard twist region** (1 level, much harder, unique twist, better loot, then straight to the boss). Normal full run = 9 stages, all shortcuts = 6 stages.
- **Healing flask:** yes, upgradable at the Blacksmith (charges + heal %).
- **Meta:** walkable **hub**. **Shards** (meta currency) drop from elites, mini-bosses, bosses (×2 in hard regions) and are spent at the Blacksmith (permanent upgrades) and Collector (blueprint unlocks). **On death you keep a percentage** of the run's Shards (base 50%); the keep % is itself a permanent Blacksmith upgrade.
- **Combat:** main hand (1H melee, 2H melee, 2H bow) + off-hand (shield, parry dagger, throwing knives, hand crossbow); 2H blocks the off-hand. 2 skill slots. Statuses: burn, poison, bleed, freeze, stun.
- **MP (2026-12-10):** skills cost MP (mana), MP regenerates over time; shown as a blue bar under HP.
- **HUD (2026-12-10):** style like Blasphemous (user reference): top-left HP/MP bars + flask bottles + relics, top-right coins/shards/keys, bottom-right framed weapon + skill slots.
- **Extras:** settings + keybinds, tutorial, region enemies/hazards/tiles, sound + music, dialog/lore/NPCs.
- **Assets:** all art/sound/text is placeholder, swappable by replacing a file with the same name. **All textures: width and height are powers of 2.** Text in CSV, sounds by ID, tunables in data files.

## Route (default data in `data/run/route.tres`, editable)
| Act | Normal pool (2 levels, exits offer 2 unvisited regions) | Hard twist region (1 level) | Boss |
|---|---|---|---|
| 1 | L1 Prison Depths (fixed) → Toxic Sewers / Ossuary | **Sunken Catacombs** – darkness (small light radius, lanterns) | Keeper of Relics |
| 2 | Ossuary / Toxic Sewers / Frozen Ramparts / Clock Tower | **Collapsing Mine** – the level collapses behind you (chasing wall) | Frost Colossus* |
| 3 | Frozen Ramparts / Clock Tower / Throne of Ash | **Cursed Cathedral** – every enemy elite, no health orbs, no flask | The Ash King* |
- Entry to a hard region: Act 1 = second hub portal (unlocked after reaching the Keeper once); Acts 2–3 = skull door in the previous boss arena next to the normal doors.
- Hard region: enemy scaling +1 level, guaranteed legendary relic or weapon at its exit, ×2 Shards.
- *Boss names are placeholders.

## Defaults (tune after playtest)
- Keys (provisional, user tests first): off-hand F, skills Q / R, flask V; all remappable (U2).
- Flask: 2 charges, heals 40% max HP, 0.8 s drink (interruptible), refills at each level exit.
- Shard keep %: base 50%, Blacksmith +10% per level, max 90%.

## Wave 7 (2026-12-10, user feedback)
- [x] D1 **Feel/density (coordinator):** player z_index above world objects, longer jumps (AIR_SPEED_MULT 1.3 + floaty apex), enemy count scales with room area + generated spawn points on real floor, template weights favour small rooms (Balance "Density"), hazards/spawns only inside rooms between exits, run dust from the trailing foot.
- [x] FIX1 **Close enemy spawns in generated corridors** (core test "no enemies spawn inside each other").
- [x] U9 **Keyboard-only menus (Dark Souls style):** every menu navigable with WASD/arrows (+ D-pad), E = confirm, Q = back (+ gamepad A/B), first button focused on open, no Enter/mouse needed.
- [x] B10 **Warden rework:** more HP and attack variety (user: too little HP, too few attacks).
- [x] R8b **Small dense room pack:** many small, complex rooms with verticality and plenty of spawn markers. (14 rooms, 6 open rooms → weight 0.4)
- [x] FIX4 **Polish fixes:** HUD weapon names moved above the slot bar (90_weapons, top-level, no overlaps; slot tooltips), hub portals/exit doors = stone arch + tinted animated swirl sprites, codex lectern art, Old Keeper "wares" -> "Any advice?" (random hint), test_q1 requires relic/upgrade/status icons, route map door names fit (one per line, ellipsis + tooltip), weapon power counts knockback/stun/AoE and scores bows/off-hands from their stats; settings toggle "Hit-stop / screen shake" (`settings.hitstop`).

## Wave 0 – Setup (coordinator, no agents)
- [x] S0.1 Clone GitHub repo, install Godot 4.7.2 headless, run tests. Found + fixed 2 failures (`Enemy._can_interrupt` hook missing in `enemy.gd` → archer shot was cancelled by normal hits).
- [x] S0.2 Deleted the 6 old placeholder files; test runner now also runs every `tools/tests/test_*.gd` (`TestCase`), `-- --only=` filter; added `.gitignore` (`.godot/`), `docs/AGENT_RULES.md`, `docs/ROADMAP.md`.

## Wave 1 – Foundations (parallel)
- [x] F1 **Asset pipeline:** folders `assets/sprites/{player,enemies,bosses,weapons,items,skills,status,tiles,backgrounds,ui,effects}`, `assets/audio/{sfx,music}`; move existing PNGs + fix refs; pad non-pow2 textures; `tools/make_placeholder.gd` (labeled colored PNG / sprite sheet, pow2 only); test: every PNG under `assets/` is pow2; `docs/ASSETS.md` (path, size, frame size, animation names). (partial: PNGs not moved into category folders yet; existing sprites padded centered to pow2)
- [x] F2 **Audio autoload:** `Audio.sfx(id, world_pos := null)`, `Audio.music(id, fade := 1.0)`, `Audio.stop_music()`; buses Master/Music/SFX/UI; `data/audio/sound_bank.json` (id → file, volume_db, pitch_rand); missing file = one warning + silence; `tools/gen_placeholder_sfx.py` (synth → wav). No gameplay hooks yet.
- [x] F3 **Damage pipeline:** `DamageInfo` (amount, crit, is_heavy, knockback, source, statuses, element). Hitbox builds it, hurtbox emits `hit(info)`; player, enemies, defense relic take `DamageInfo`. Behaviour identical, tests updated.
- [x] F4 **Data-driven items:** `RelicData` + `UpgradeData` resources in `data/relics/*.tres`, `data/upgrades/*.tres`; `ItemDB` autoload loads folders; remove `ITEM_POOL`/`UPGRADE_TYPES` from GameState. Behaviour identical. (ItemData reused as relic resource)
- [x] F5 **Text system:** translation CSVs in `data/text/` (columns `keys,en,de`), one CSV per feature; all hardcoded UI strings → `tr("KEY")`. (UI only; item/relic/upgrade names + run toasts still plain text)

## Wave 2 – Core systems (parallel; C3 runs last, alone)
- [x] C1 **Status effects:** `StatusData` resources (burn DoT, poison stacking DoT, bleed DoT while moving, freeze = slow → frozen at 3 stacks, stun); `StatusComponent` on player + enemies, applied from `DamageInfo.statuses`; tint + placeholder particle per status; immunities; boss resistances.
- [x] C2 **MetaState + save v2:** autoload `MetaState` (shards, unlocked ids, perm-upgrade levels, lifetime stats, settings, flags) → `user://meta.json` with version + migration of best level from `save.cfg`. (not wired into game over/run yet)
- [x] C4 **Acts + loop:** `GameState.act`, `act_level`, `loop`; run = 3 acts ending in a boss (acts 2/3 temporarily reuse the Keeper); after the final boss → placeholder ending → Act 1 with loop+1, keeping the whole inventory/state; only loop scaling multipliers change. HUD shows "Act X – Region". (ending screen placeholder; LOOP_*_MULT consts → C3)
- [x] C5 **Weapon data framework:** `WeaponData` (id, type 1H/2H/OFFHAND/RANGED, icon, sprite, light combo `AttackData[]`, heavy `AttackData`, statuses, price, rarity) + `AttackData` (windup, active, recovery, damage_mult, hitbox rect, lunge, anim); GameState slots `main_hand`, `off_hand`; "Rusty Sword" .tres = current combo. No player changes yet.
- [x] C3 **Balance config:** `data/balance.tres` with all tunables (scaling per level + loop + hard region, prices, sell %, drop chances, boss HP, enemies per room, upgrade weights, flask, shard keep %); replace constants. After C1/C2/C4/C5.

## Wave 3 – Weapons (W1 first, then W2–W6, then W7–W10)
- [x] W1 **Player uses weapons:** attacks read from equipped `WeaponData`; weapon sprite on AttackPivot; Rusty Sword default; old tests pass. (weapon sprite on AttackPivot done in S1)
- [x] W2 **Off-hand slot:** input `offhand`; 2H locks off-hand; equip/swap rules + tests. (test_buckler off-hand only, not lootable)
- [x] W3 **Shield:** hold = front block (−70% dmg, slower), first 0.15 s = parry (negate, stun attacker 1.5 s, next hit crits, reflect projectiles).
- [x] W4 **Parry dagger:** tap = 0.25 s parry window → riposte (×3 crit) + short i-frames; miss = quick stab.
- [x] W5 **Projectiles + Bow (2H):** reusable `projectile.tscn`; hold-to-charge (3 levels, full charge pierces), aim with held direction. (bow not lootable until W7)
- [x] W6 **Off-hand ranged:** throwing knives (3 charges, regen), hand crossbow (slow, heavy bolt, knockback).
- [x] W7 **Weapon loot integration:** `WeaponPickup` (tap take / hold sell), shop pedestals roll weapons, vault + mini-boss drops, swap menu, inventory weapon section with stat compare. (+K4; full skill swap always replaces Q)
- [x] W8 **1H pack:** Broadsword, Hand Axe (bleed), Rapier (fast, crit), Mace (stun chance).
- [x] W9 **2H pack:** Greatsword (wide arc), War Hammer (heavy slam, stun), Spear (long reach, lunge).
- [x] W10 **Status pack:** Ember Blade (burn), Venom Dagger off-hand (poison), Frost Spear (freeze), Serrated Bow (bleed).
- [x] W11 **Weapon acquisition + falling drops:** every shop has 1–2 guaranteed weapon pedestals; weapon price = power score (DPS, speed, reach, statuses, 2H) × rarity × depth (`GameState.weapon_price`, balance group "Weapon acquisition"); rare enemy weapon drops (more for elites, blueprint-gated); health orbs, weapon/relic/blueprint pickups fall to the floor (`DropFall`), orbs bob on the ground.
- [x] S1 **Start kits + visible weapons:** random start kit per run (shield+1H / 2H / 1H+knives or hand crossbow) from `data/run/start_kits.tres` with weak `worn_*` weapons; held main/off-hand sprites on AttackPivot with swing; HUD weapon names + "Picked up" toast; weapon drop sim (`tools/qa/weapon_drop_sim.tscn`).

## Wave 4 – Skills + flask (K1 first, then rest)
- [x] K1 **Skill framework:** `SkillData` + skill base scene, 2 slots (`skill_1`, `skill_2`), cooldowns (stat `skill_cooldown`), HUD skill widget with cooldown overlay.
- [x] K2 **Skill pack A:** Fire Bomb (burn AoE), Bear Trap (root 3 s + bleed), Frost Nova (freeze around player).
- [x] K3 **Skill pack B:** Crossbow Turret (8 s), Relic Barrier (absorbs 30 dmg), Shadow Step (teleport, next hit crits).
- [x] K4 **Skill loot integration:** `SkillPickup`, shop/drops, inventory section, swap menu. (done in W7)
- [x] K5 **Synergy content (data only):** relics/upgrades for new systems (status dmg, block, skill cooldown, "+20% dmg vs burning", parry heals, flask heal %).
- [x] M7 **Healing flask:** input `flask`, stats `flask_charges` + `flask_heal` (upgradable), drink anim slot, HUD charges widget, refill at level exit, disabled flag for Cursed Cathedral.

## Wave 5 – Route, bosses, elites (B1 first, then parallel; B7 after B5/B6)
- [x] B1 **Act route system:** `RouteData` (`data/run/route.tres`: per act normal pool, fixed first region, hard region, boss scene); level exits offer 2 unvisited regions; boss arenas get exit doors for the next act (normal + skull door); hub portal for Act 1 hard region (flag in MetaState). (acts 2/3 still use the arena's boss until B3–B6)
- [x] B2 **Exit door scene:** shows region name + icon, skull + warning for hard regions, preview on the map. (partial, built in B1: door prompt shows region name, hard = skull + purple tint, exits listed on the map; region icon on the door added in G3)
- [x] B3 **Boss 2 – attacks:** scene + ice slam (slippery floor), icicle rain, charge via BossEnemy exports. (+ B4 phase 2; B4 drops/arena art open)
- [x] B4 **Boss 2 – phase 2 + arena + drops** (shards, blueprint, legendary).
- [x] B5 **Final boss – phase 1:** scene, sword combo, fire pillars, dive.
- [x] B6 **Final boss – phase 2/3:** burning floor sections, summons, desperation attack, death sequence.
- [x] B7 **Ending + Loop polish:** ending screen (CSV text), "Continue to Loop N", loop counter in HUD, best loop + fastest clear in MetaState.
- [x] B8 **Elite enemies:** any enemy may roll elite (×2.5 HP, bigger, aura, 1 affix: fast / shielded / burning / splitting); drop shards; `force_elite` flag for Cursed Cathedral. (shard drop hook empty until M1)
- [x] B9 **Boss presentation (shared):** intro name card, camera zoom, music switch, death slow-mo.

## Wave 6 – Meta & hub (M1–M3 parallel, then M4–M6)
- [x] M1 **Shards:** pickup scene, HUD counter, `GameState.run_shards`; on death `MetaState.shards += floor(run_shards × shard_keep_pct)`; ×2 in hard regions; game-over shows collected / kept.
- [x] M2 **Hub scene:** hand-built walkable camp, run portal + locked hard portal, return here after death/menu, tutorial portal on first visit. (tutorial portal + hub settings/HUD open; hard portal starts a normal run until B1)
- [x] M3 **NPC + dialog system:** `Npc` scene, `DialogBox` UI (typewriter, next, choices), dialogs in `data/text/dialog/*.json` referencing CSV keys.
- [x] M4 **Blacksmith (perm upgrades):** `PermUpgradeData` .tres (levels, cost per level, effect); default set: +max HP, flask charges, flask heal %, shard keep % (+10%/level, max 90%), start coins, shop reroll, starting relic; hub UI; applied at run start. (shop reroll flag unused until the shop has a reroll)
- [x] M5 **Collector (blueprints):** rare blueprint drops; pay shards in hub to unlock; ItemDB filters pools by `MetaState.unlocked`; default-unlocked list in data.
- [x] M6 **Codex screen:** weapons/relics/skills (locked = silhouette), lore notes, lifetime stats, regions visited.

## Wave 7 – Regions (R0 first, then R1–R11 parallel)
- [x] R0 **RegionData:** name key, icon, tileset, background, tint, enemy weights, hazards, music, ambient particles, `is_hard`, twist script; generator uses it instead of color tints; 9 placeholder .tres; template marker `HazardSpawns`. (no tilesets/backgrounds yet; enemy mix now weighted per region)
- [x] R1 **Prison Depths:** Shackled Ghoul (chain pull), timed spike traps.
- [x] R2 **Toxic Sewers:** Sludge Spitter (poison lob), poison pools.
- [x] R3 **Ossuary:** Bone Revenant (reassembles once unless killed by heavy), crumbling platforms.
- [x] R4 **Frozen Ramparts:** Frost Archer (freeze arrows), ice floor.
- [x] R5 **Clock Tower:** Clockwork Sentry (stationary burst turret), moving gear platforms + pendulums.
- [x] R6 **Throne of Ash:** Ember Knight (front shield, burn), fire vents.
- [x] R7 **Tilesets + parallax backgrounds** for all 9 regions: pow2 placeholder sheets, identical atlas layout so artists just repaint.
- [ ] R8 **Room pack:** +3 templates per normal region (18) via `room_layouts.json`.
- [x] R9 **Sunken Catacombs (hard):** darkness (CanvasModulate + player light, Compatibility-safe), lanterns to light with E, Lurker enemy only visible in light, 3 rooms.
- [x] R10 **Collapsing Mine (hard):** collapse wall follows the critical path from start to exit (kill zone + falling rocks), speed from balance, Sapper bomber enemy, 3 rooms.
- [x] R11 **Cursed Cathedral (hard):** forces elites, disables health orbs + flask, Penitent enemy (explodes on death), 3 rooms.

## Wave 8 – UI, menus, tutorial (parallel; U7 after U3)
- [x] U1 **Settings menu:** bus volumes, fullscreen/windowed, vsync, screen shake %, damage numbers, language en/de; saved in MetaState; from main menu, pause, hub. (hub button pending M2)
- [x] U2 **Keybind remapping** (keyboard + gamepad, reset), saved.
- [x] U3 **InputPrompt** label scene showing the current key/button, auto-switches keyboard/gamepad.
- [x] U4 **HUD v2 (Blasphemous-style):** top-left portrait frame + red HP bar + blue MP bar + flask bottle icons (full/empty) + relic icons + status icons; top-right framed coins/shards/keys + act/loop; bottom-right framed main hand / off-hand / skill Q / skill R slots with key prompts + cooldown/MP-cost overlay; all frames = pow2 NinePatch placeholders. (status icons + relic icons pending)
- [x] U5 **Inventory v2:** tooltips with stat compare, weapon + skill sections.
- [x] U6 **Main menu v2 + credits + pause polish** (credits from `data/text/credits.txt`).
- [x] U7 **Tutorial:** 5 hand-built rooms (move/jump, dash, light/heavy, off-hand + skill + flask, pickups + shop), signs with InputPrompt, skippable, flag in MetaState.
- [x] U8 **Map v2:** route overview (acts, visited regions, chosen doors), hard regions marked.

## Wave 9 – Audio (parallel)
- [x] A1 **SFX hooks** everywhere (player, combat, block/parry, flask, enemies, bosses, pickups, shop, UI, doors), every ID in sound_bank with a generated placeholder.
- [x] A2 **Music + ambience:** IDs per region / hard region / boss / hub / menu / ending, crossfade, placeholder loops via `tools/gen_placeholder_music.py`.

## Wave 10 – Lore (L1 first)
- [x] L1 **Story bible** `docs/STORY.md` (premise, Keeper, relics, Ash King, why the loop exists, what the hard regions are) + `data/text/lore.csv`. Draft only, team rewrites. (draft)
- [x] L2 **Lore notes:** pickup (chance per level, more in hard regions), shown in codex, 20 notes.
- [x] L3 **Dialog content:** hub NPCs (Blacksmith, Collector, Old Keeper guide), shopkeeper barks, boss intro lines, ending + loop texts.

## Wave 11 – Animation & placeholder art (parallel)
- [x] G1 **Player animations:** AnimatedSprite2D state machine (idle, run, jump, fall, land, dash, attack_1–3, heavy_windup, heavy, slam, block, parry, drink, hurt, death); 32×32 frames, pow2 sheets; names in ASSETS.md. (hooded ember hero, tools/gen_sprites.py `player` -> assets/sprites/player/player.png 512x512 + .tres; PlayerAnimator reads player state)
- [x] G2 **Enemy + boss animations:** idle, walk, telegraph, attack, hurt, death (32×32; brute/boss 64×64; final boss 128×128). (tools/gen_sprites.py sheets + SpriteFrames for all enemies/bosses/NPCs, EnemyAnimator, 64×64 merchant + merchant_stall.tscn)
- [x] G3 **Icons:** every weapon/relic/skill/status/upgrade/region (16×16 or 32×32), generated by id. (Icons.get_icon + tools/make_icons.tscn; world pickups via PickupVisual; door region icon; HUD status widget)
- [x] G4 **VFX:** particle scenes for statuses, skills, parry, flask, elite auras, collapse dust. (Effects.spawn_id + 5 new scenes, additive glow on bright bursts, status/skill/elite/collapse hooks, hit-stop + shake configurable in Balance, fx caps)

## Wave 12 – QA, balance, release
- [x] Q0 **Known flaky:** core test "killing an enemy drops coins that fly to you" failed once in ~6 full runs; investigate. (FIX3: the play test ran on a random run seed + random global RNG and read the shared user://meta.json (other tests/worktrees write it) -> now fixed seeds (`GameState.fixed_seed`, `seed()`) + own per-process meta save; guarded keys were hooked only after 0.6 s, so a key the magnet took near the spawn counted as missing -> hooked one frame after the build; shop check no longer assumes a relic pedestal (W7).)
- [x] Q0b **QA geometry/placement tests:** every enemy's sprite feet = body bottom and hurtbox covers the sprite (test_qa_geometry); floor hazards only on real floor of the finished level; no floating enemies; elite auras on their enemy (test_qa_placement).
- [x] Q1 **Content validation test:** every .tres has icon + text keys, all sound IDs exist, all PNGs pow2, all templates valid, route data consistent. (fixed: 9 region + 8 perm-upgrade placeholder icons, buckler icon, stale k6 translations; relics/upgrades/statuses icons required since FIX4)
- [x] Q2 **Generator stress test:** 200 seeds × every region incl. hard + loop 1, no errors, exits reachable, collapse path valid.
- [ ] Q3 **Performance pass** for Intel UHD 630 (lights in Catacombs, particle caps, off-screen enemies).
- [ ] Q4 **Playtest + balance** (user plays → coordinator edits balance.tres; review default keys).
- [ ] Q5 **Windows export preset + build script**, version on main menu.

## Wave 13 – Content + polish (parallel)
- [ ] R8 **Room pack:** +3 room templates per normal region (6 normal regions → 18) via the existing room template data; varied, compact, winding rooms with more enemies (user wants small twisty rooms); all must pass Q1/Q2 validation (exits reachable, jump limits: max 3 tiles up).
- [ ] R12 **Hub + tutorial tiles:** give the hub and the tutorial rooms the R7 look (own tileset + Parallax2D background via region_tiles.gd / tools/gen_tilesets.py), no more flat purple boxes; pow2 textures; easy to swap.
- [ ] Q3 **Performance pass** for Intel UHD 630 (Compatibility renderer): lights in Catacombs, particle caps, pause/disable off-screen enemies + their animators, parallax cost; add a perf test/report tool.
- [ ] FIX6 **Open issues:** Old Keeper "Any advice?" never shown (dialog variant always matches first) → make it reachable; flask drink sip VFX; Toxic Sewers green vertical lines floating mid-air (background layer?) → fix; keys pulled into walls (investigate, at least add a guard so keys never end inside solid tiles).

## Coordinator procedure (run in a chat inside this project)
1. Say: "Run wave N of the roadmap."
2. Clone https://github.com/Hamza-cs2/Eigenes_Spiel (Godot project in `relic-keep/`), install Godot 4.7.2 headless, check tests pass.
3. Launch every open task of the wave as a **Sonnet agent, medium effort, git-worktree isolation, background**, max 5 at once. Prompt: *"Relic Keep (Godot 4.7.2, project in relic-keep/). Read relic-keep/docs/AGENT_RULES.md, then do task <ID> from relic-keep/docs/ROADMAP.md. Finish with the report from the rules."*
4. Merge branches one by one into `agents/wave-N`; run all tests after each merge; resolve conflicts or relaunch failed tasks with the failure log.
5. Push `agents/wave-N` to GitHub (needs the user's GitHub account linked) and open a PR, or write back to the PC folder; tick tasks here + in the project copy, update `handover.md`. User pulls / reopens Godot.
