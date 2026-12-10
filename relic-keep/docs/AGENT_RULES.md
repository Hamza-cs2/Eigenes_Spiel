# Relic Keep – Rules for coding agents

You are one of several agents working in parallel on Relic Keep (Godot **4.7.2**, GDScript, Compatibility renderer, 640×360, 16 px tiles). Do ONLY your task from `docs/ROADMAP.md`. Keep context small: read `README.md` and only the files your task needs. Paths below are relative to the Godot project folder `relic-keep/`.

## Code
- Static typing, `class_name` where reused. Every feature = its own scene(s) + script(s). Document each new node tree in `README.md` under a section named after your task ID.
- No circular script refs: player/enemies never reference room/level scripts; don't preload a scene inside its own script.
- Tunables via `@export` or `data/balance.tres` (once it exists) – no magic numbers in logic.
- Content (weapons, relics, skills, upgrades, regions, statuses) = Resource `.tres` files in `data/<kind>/`, auto-loaded. Adding content must never require editing a central list.
- `project.godot` (inputs, autoloads, layers): only append what you need; list it in your report.
- Collision layers: 1 World, 2 Player, 3 Enemies, 4 PlayerAttack, 5 EnemyAttack, 6 Pickups, 7 Platforms, 8 Ledges. Don't add new ones without saying so in the report.
- Don't touch files outside your task unless needed; keep edits to shared files (GameState, player.gd, enemy.gd, level.gd, hud) small and local so parallel merges stay clean.

## Replaceable assets (the team reworks everything later)
- **Textures: width and height must be powers of 2** (16, 32, 64, 128, 256, 512…). Sprite sheets too; frames are pow2.
- Put placeholders in `assets/sprites/<category>/<id>.png` (made with `tools/make_placeholder.gd` once F1 exists). Never hardcode texture paths in logic – reference them from the scene or the data `.tres`.
- Sounds: call `Audio.sfx("id")` / `Audio.music("id")` (once F2 exists); register the id in `data/audio/sound_bank.json` and add a generated placeholder file.
- Text: `tr("KEY")` (once F5 exists); keys go in your feature's own CSV `data/text/<feature>.csv` (columns `keys,en,de`).
- Particles: CPUParticles2D one-shot scenes in `scenes/effects/`, spawned via `Effects.spawn()`.
- List every new asset in `docs/ASSETS.md` (path, size, frame size, animation names).

## Gotchas
- Set `position = parent.to_local(world_pos)` BEFORE `add_child` (projectiles, particles).
- Kill running tweens before resetting colors/modulate.
- Tests of `_unhandled_input`: use `Input.parse_input_event`. `Input.action_press` mid-frame loses `just_pressed`.
- Test in a room away from (0,0).
- Enemies: override `_can_interrupt(hb)` / `_interrupt()` instead of editing `Enemy._on_hurt`.

## Tests & done
- Godot binary: `godot` (4.7.2, on PATH). From `relic-keep/`:
  - import (after adding files): `godot --headless --import`
  - your test only: `godot --headless --path . --fixed-fps 60 res://tools/test_runner.tscn -- --only=test_<id>`
  - everything (must pass before you finish): `godot --headless --path . --fixed-fps 60 res://tools/test_runner.tscn`
- Add `tools/tests/test_<task_id>.gd` (`extends TestCase`, override `run()`, use `check()` / `await wait()`, free what you spawn). See `tools/tests/base_test_case.gd`. Don't edit other tasks' test files; only edit `tools/test_runner.gd` if your change breaks the core run test.
- Done = full test run ends with `failures: 0`, AND the import shows no errors from your files.
- Commit in your worktree: `Task <ID>: <summary>`. Never push.

## Report (your final message, compact)
1. Task ID + status (done / partial / blocked)
2. Files added / changed
3. New node trees (short), inputs, autoloads, layers
4. New assets + sizes
5. Open issues / ideas (max 3 lines)

## Visual QA (optional, for UI/visual tasks)
`xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/qa/qa_tour.tscn -- --out=/tmp/qa --levels=1` starts real runs, saves screenshots to /tmp/qa and prints STUCK enemies / PARTICLES IN WALL. Look at 1–2 screenshots max (they cost tokens).
- Never scale physics bodies (CharacterBody2D/Area2D roots); scale the Sprite. Particles must hang on a Node2D (a plain Node has no position → they render at world 0,0).
- HUD: don't edit hud.tscn/hud.gd. Put your HUD element in its own scene in `scenes/ui/hud_widgets/<nn>_<name>.tscn` (Control root, connects to GameState signals itself) – the HUD auto-loads all of them into `TopLeft/Widgets`.
- Balance: tunables go into `scripts/data/balance.gd` + `data/balance.tres` (`Balance.get_default()`); append new fields at the END of the file in your own `@export_group`.
- Never use `git stash` (the stash is shared between all worktrees/agents).
- MP: use `GameState.mp`, `get_max_mp()`, `set_mp()`, `spend_mp(amount) -> bool`, signal `mp_changed(mp, max_mp)`.
- Hard-region twists: put the twist logic in a Node script set as `RegionData.twist_script`; the level adds it as child "Twist" and calls `setup(level)` deferred. Don't edit level.gd for that.
- New enemy scene: sprite feet must equal the body's bottom and the hurtbox must cover the visible sprite — `test_qa_geometry` checks every scene in scenes/enemies/. Don't copy another enemy's shapes without resizing them to your sprite.
- Damage you deal to enemies from hazards/explosions: put the source node in group "hazards" (enemies don't aggro from it).
