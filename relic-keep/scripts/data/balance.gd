class_name Balance
extends Resource
## All gameplay tunables in one place (data/balance.tres). Read via Balance.get_default().

const DEFAULT_PATH := "res://data/balance.tres"
static var _default: Balance


static func get_default() -> Balance:
	if _default == null:
		_default = load(DEFAULT_PATH) as Balance
		if _default == null:
			_default = Balance.new()
	return _default


@export_group("Enemy scaling")
## HP multiplier added per level beyond the first.
@export var enemy_hp_per_depth := 0.3
## Damage multiplier added per level beyond the first.
@export var enemy_dmg_per_depth := 0.2
## HP multiplier per loop (compounding).
@export var loop_hp_mult := 1.5
## Damage multiplier per loop (compounding).
@export var loop_dmg_mult := 1.3
## Extra loop-like scaling levels for hard regions (placeholder).
@export var hard_region_scaling_levels := 1

@export_group("Economy")
## Base shop price per rarity (common, rare, legendary).
@export var price_base: Array[int] = [60, 140, 300]
## Price increase per level beyond the first (0.15 = +15%).
@export var price_per_level := 0.15
## Share of the shop price paid when selling a relic.
@export var sell_share := 0.4
## Vault coin cost on level 1.
@export var vault_cost_base := 100
## Vault coin cost increase per level beyond the first.
@export var vault_cost_per_level := 25

@export_group("Rooms")
## Enemies in BRANCH rooms (min, max).
@export var branch_enemies_min := 0
@export var branch_enemies_max := 2
## END rooms: min enemies, extra max per 2 levels.
@export var end_enemies_min := 2
## Normal rooms: base min/max enemies (level_index / 2 added to min, level_index to max).
@export var room_enemies_min := 2
@export var room_enemies_max := 4
## Chance that a treasure side room is locked (vault).
@export_range(0.0, 1.0) var vault_chance := 0.7

@export_group("Elites")
@export_range(0.0, 1.0) var elite_chance := 0.05
@export var elite_chance_per_depth := 0.02
@export var elite_chance_per_loop := 0.05
@export var elite_hp_mult := 2.5
## Visual size of elites. Playtest 3: 1.0 (a non-whole scale like 1.25 distorts the pixel art); use 2.0 for big ones.
@export var elite_scale_mult := 1.0
@export var elite_fast_mult := 1.4
@export var elite_shield_hits := 3
@export var elite_coin_mult := 3
@export_range(0.0, 1.0) var elite_key_chance := 0.25
@export var elite_split_count := 2

@export_group("Drops")
## Chance an enemy drops a health orb.
@export_range(0.0, 1.0) var health_orb_chance := 0.04
## Chance a normal enemy drops a key.
@export_range(0.0, 1.0) var enemy_key_chance := 0.03
## Upgrade roll weight growth per level * rarity.
@export var upgrade_weight_per_level := 0.25

@export_group("Defense room")
## Relic durability = base + level_index * per_level.
@export var defense_durability_base := 120
@export var defense_durability_per_level := 20
@export var defense_waves_base := 2
@export var defense_waves_min := 3
@export var defense_waves_max := 6

@export_group("Flask (placeholder)")
@export var flask_charges := 2
## Fraction of max HP healed per flask.
@export var flask_heal := 0.4

@export_group("Shards (placeholder)")
@export var shard_keep_base := 0.5
@export var shard_keep_per_level := 0.1
@export var shard_keep_max := 0.9

@export_group("Flask M7")
@export var flask_drink_time := 0.8
@export var flask_drink_speed := 0.4
@export_group("Shards")
@export var shards_elite := 3
@export var shards_miniboss := 10
@export var shards_boss := 25
@export var hard_region_shard_mult := 2.0

@export_group("MP")
@export var max_mp := 50.0
@export var mp_regen_per_sec := 4.0
## MP gained per melee hit landed.
@export var mp_on_hit := 1.0
@export_group("Blueprints")
@export var blueprint_chance_elite := 0.05
@export var blueprint_chance_boss := 0.35
@export_group("Loot")
@export_range(0.0, 1.0) var shop_weapon_chance := 0.25
@export_range(0.0, 1.0) var shop_skill_chance := 0.2
## Chance per vault item slot to hold a weapon/skill instead of a relic.
@export_range(0.0, 1.0) var vault_equipment_chance := 0.35
## Chance that a mini boss additionally drops a weapon/skill.
@export_range(0.0, 1.0) var miniboss_equipment_chance := 0.6
@export_group("Collapse")
@export var collapse_delay := 6.0
@export var collapse_speed := 38.0
@export var collapse_damage := 25
@export var collapse_tick := 0.5
@export_group("Curse")
@export var curse_shard_mult := 3.0

@export_group("Density")
## Multiplies every random room enemy count (normal/branch/end rooms), randomly rounded. 0.85 = playtest.
@export var enemy_count_mult := 0.85
## Extra enemies per room tile (w*h) in normal rooms, added to the base count (0.006 ≈ +5 in a 40x22 room).
@export var enemies_per_tile := 0.006
## Hard cap of enemies in one normal room.
@export var room_enemies_cap := 12
## Template choice: room area (tiles) that keeps its normal weight; smaller rooms are picked more often.
@export var small_room_area := 600.0
## Strength of the small-room preference (0 = off, 1 = weight ∝ small_room_area / area).
@export var room_size_bias := 1.0

@export_group("Bosses")
## B10: Warden mini boss base HP (level/loop scaling is applied on top by the arena).
@export var warden_hp := 550
@export_group("Ossuary")
## Share of one-way platform tiles in Ossuary normal rooms replaced by crumbling platforms.
@export var crumble_ratio := 0.3
@export_group("Clock Tower")
## R5: share of one-way platform runs in Clock Tower normal rooms replaced by moving gear platforms.
@export var gear_ratio := 0.25
@export_group("Lore notes")
## L2: chance per level that one uncollected lore note is placed (normal / hard regions).
@export var lore_note_chance := 0.35
@export var lore_note_chance_hard := 0.75
@export_group("Frost Colossus (B4)")
## Act 2 boss base HP (level/loop scaling on top).
@export var frost_colossus_hp := 1100
## Phase 2 transition: invulnerable roar (s).
@export var frost_colossus_roar_time := 1.2
## Boss drops: shards (instead of shards_boss) and blueprint chance (instead of blueprint_chance_boss).
@export var frost_colossus_shards := 35
@export_range(0.0, 1.0) var frost_colossus_blueprint_chance := 1.0
## Ice spikes: count, spacing (px), delay between spikes (s), telegraph (s), damage share of attack_damage.
@export var ice_spike_count := 6
@export var ice_spike_spacing := 26.0
@export var ice_spike_step := 0.09
@export var ice_spike_telegraph := 0.7
@export var ice_spike_damage_mult := 0.7
## Frost nova: radius (px), telegraph (s), damage share, freeze stacks.
@export var frost_nova_radius := 84.0
@export var frost_nova_telegraph := 0.9
@export var frost_nova_damage_mult := 0.9
@export var frost_nova_freeze_stacks := 2
## Phase 2 arena: blizzard drops `blizzard_icicles` telegraphed icicles every `blizzard_interval` s; arena edges freeze.
@export var blizzard_interval := 4.0
@export var blizzard_icicles := 2
@export var blizzard_damage := 10
@export var blizzard_telegraph := 0.9
## Width (px) of permanent ice at each arena edge in phase 2.
@export var frozen_edge_width := 96.0
@export_group("Weapon acquisition (W11)")
## Every shop has this many guaranteed weapon pedestals (random in range, capped by slot count).
@export var shop_weapons_min := 1
@export var shop_weapons_max := 2
## Weapon price = weapon_price_base * power * weapon_price_rarity_mult[rarity] * depth scaling (price_per_level).
## power = 1.0 for the Rusty Sword; see GameState.weapon_price().
@export var weapon_price_base := 60.0
@export var weapon_price_rarity_mult: Array[float] = [1.0, 2.0, 4.0]
## DPS (damage_mult per second at attack speed 1) that counts as power 1.0. Light combo weighs light_share, heavy the rest.
@export var weapon_ref_dps := 4.0
@export_range(0.0, 1.0) var weapon_light_share := 0.75
## Reach (hitbox front edge, px) and hitbox height that count as 1.0, and how strongly they change power.
@export var weapon_ref_reach := 30.0
@export var weapon_reach_weight := 0.5
@export var weapon_ref_height := 20.0
@export var weapon_height_weight := 0.25
## Extra power per attack-speed point above 1 (DPS already includes speed; this is the "feel" bonus).
@export var weapon_speed_weight := 0.2
## Added power per status effect (weapon-wide; attack statuses count by status_chance and share of attacks).
@export var weapon_status_value := 0.25
## Two-handed / ranged weapons block the off-hand.
@export var weapon_two_handed_mult := 0.85
## Weapons without melee attacks (off-hands, bows): power = their `price` / (this * rarity mult) (designer value).
@export var weapon_fallback_ref_price := 60.0
@export var weapon_power_min := 0.4
@export var weapon_power_max := 3.0
## Enemy weapon drops (bosses/mini bosses excluded; they have their own drops).
@export_range(0.0, 1.0) var enemy_weapon_drop_chance := 0.01
@export_range(0.0, 1.0) var elite_weapon_drop_chance := 0.12
## Rarity of dropped weapons: chance for rare / legendary (elites roll with elite_* values).
@export_range(0.0, 1.0) var weapon_drop_rare_chance := 0.2
@export_range(0.0, 1.0) var weapon_drop_legendary_chance := 0.03
@export_range(0.0, 1.0) var elite_weapon_drop_rare_chance := 0.5
@export_range(0.0, 1.0) var elite_weapon_drop_legendary_chance := 0.15
@export_group("Drop physics (W11)")
## Health orbs, dropped weapons/relics/blueprints fall onto the floor (DropFall component).
@export var drop_gravity := 900.0
@export var drop_max_fall_speed := 420.0
## Share of the landing speed kept as upward bounce; below drop_min_bounce_speed it settles.
@export var drop_bounce := 0.35
@export var drop_min_bounce_speed := 60.0
## Drops spawned with no floor below within this distance stay where they are.
@export var drop_max_fall_distance := 600.0
@export_group("VFX / game feel (G4)")
## Hit-stop (freeze frame) on hits/parries. Off = no hit-stop at all. Settings key "hitstop" (bool) can also turn it off.
@export var hitstop_enabled := true
## Multiplies every hit-stop duration; the result is capped at hitstop_max seconds.
@export var hitstop_scale := 1.0
@export var hitstop_max := 0.12
@export var hitstop_parry := 0.08
## Multiplies every camera shake (on top of the settings slider). 0 = no shake.
@export var shake_scale := 1.0
@export var shake_parry := 3.0
## Max one-shot effects (group "vfx") alive at once; Effects.spawn skips new ones above this.
@export var fx_max_active := 48
## Max `amount` of one effect scene (checked by test_g4; keep particle counts low for iGPUs).
@export var fx_max_particles := 64
## Small pops on status apply / damage-over-time ticks.
@export var fx_status_pops := true
@export_group("Weapon power (FIX4)")
## Melee: weighted knockback (light share / heavy share) that counts as 1.0 (Rusty Sword ≈ 145);
## power += weight * clamp(kb / ref - 1, -cap, cap).
@export var weapon_ref_knockback := 145.0
@export var weapon_knockback_weight := 0.15
@export var weapon_knockback_cap := 2.0
## Statuses that take control of the enemy; each adds weapon_control_value (weighted by attack share * chance
## for attack statuses, fully for weapon-wide ones) on top of weapon_status_value.
@export var weapon_control_statuses: Array[String] = ["stun", "freeze", "root"]
@export var weapon_control_value := 0.2
## Attacks with a spawn_scene (shockwave / slam AoE), weighted by attack share.
@export var weapon_aoe_value := 1.4
## Bows (RANGED main hands without melee data): base power (then attack speed, statuses, two-handed mult).
@export var weapon_bow_power := 1.15
## Off-hand launchers (knives, crossbow): base + sustained dmg/s * w + burst dmg * w (dmg = damage_mult)
## + knockback bonus (projectile_knockback vs weapon_ref_knockback, same weight/cap as melee).
@export var offhand_launcher_base := 0.3
@export var offhand_sustained_weight := 0.4
@export var offhand_burst_weight := 0.3
## Shields: (1 - front damage mult) * w + held move speed * w + parry window (s) * w + stun (s) * w + reflect mult * w.
@export var offhand_block_weight := 0.4
@export var offhand_move_weight := 0.2
@export var offhand_parry_window_weight := 1.0
@export var offhand_stun_weight := 0.08
@export var offhand_reflect_weight := 0.05
## Parry daggers: stab dmg/s / weapon_ref_dps * w + parry window * parry_window_weight + riposte mult * w
## + stun * offhand_stun_weight + i-frames (s) * w; hit statuses add weapon_status_value each.
@export var offhand_stab_weight := 0.6
@export var offhand_riposte_weight := 0.1
@export var offhand_iframes_weight := 0.3
@export_group("Performance (Q3)")
## Off-screen culling (scripts/level/perf_culler.gd, child "PerfCuller" of every Level). Off = nothing is paused.
@export var perf_cull_enabled := true
## Seconds between visibility checks (lower = wakes sooner, costs a bit more).
@export var perf_cull_interval := 0.15
## Idle (not aggroed, not defending/attacking a relic) enemies further than this many px outside the camera
## view stop their AI/physics/animation until they come back into range. Bigger than every aggro range.
@export var perf_enemy_margin := 224.0
## Looping particle emitters (hazards, auras) stop simulating when their reach is this many px outside the view.
@export var perf_particle_margin := 64.0
## PointLight2Ds (Catacombs lanterns) are hidden when their circle is this many px outside the view.
@export var perf_light_margin := 32.0
## Catacombs (DarknessTwist): lights also shade the parallax background. Off = background layers get
## light_mask 0 (they stay dark under the CanvasModulate; ~40% cheaper frames with the player light on).
@export var perf_light_background := false

@export_group("FIX6")
## Seconds between flask sip droplet effects while drinking (first one at drink start).
@export var flask_sip_interval := 0.3

@export_group("Dash strike")
## Attack during a dash = dash strike, only inside the timing window: from this fraction of the dash
## (0 = right away, 1 = only at the end) until dash_strike_late s after it. Too early = no strike this dash.
@export_range(0.0, 1.0) var dash_strike_window_start := 0.4
@export var dash_strike_late := 0.12

@export_group("Scrolls")
## Playtest 4 (like Dead Cells): every Scroll of Power gives its 1 chosen effect PLUS extra max HP:
## scroll_hp_percent of the current max HP + scroll_hp_flat, and heals that much. 0 + 0 = no HP.
@export_range(0.0, 1.0) var scroll_hp_percent := 0.15
@export var scroll_hp_flat := 0
## Also shown on the scroll cards ("+X max HP").

@export_group("Low HP pulse")
## Red pulsing screen edges at or below this HP fraction (0 = never). Strength 0 = off.
@export_range(0.0, 1.0) var low_hp_threshold := 0.3
@export_range(0.0, 1.0) var low_hp_max_alpha := 0.5
## Pulses per second at the threshold (doubles near 0 HP).
@export var low_hp_pulse_speed := 1.2

@export_group("Juice")
## Enemy sprite squash on hit (0 = off): x grows, y shrinks by this much, springs back.
@export var hit_squash := 0.25
## Player squash-and-stretch on jump/land/dash. Off by default: non-uniform scaling of pixel art
## makes some pixels wider than others, which reads as a blurry character.
@export var player_squash := false
## Extra freeze frame + camera shake when the player kills an enemy.
@export var kill_hitstop := 0.05
@export var kill_shake := 2.0
## Crits/heavy hits: shake multiplier and the golden streak burst.
@export var crit_shake_mult := 1.6
## Parry: short slow-motion after the freeze frame (time scale, real seconds). 0 s = off.
@export var parry_slowmo_scale := 0.35
@export var parry_slowmo_time := 0.25
## Full-screen flash strength (alpha) and fade time. 0 = no flashes.
@export var screen_flash_alpha := 0.35
@export var screen_flash_time := 0.18
## Dash afterimages: seconds between ghosts and their fade time. 0 interval = off.
@export var afterimage_interval := 0.03
@export var afterimage_fade := 0.2
## Coin pickups in quick succession rise in pitch: +step per coin, up to max, streak ends after window s.
@export var coin_streak_step := 0.05
@export var coin_streak_max := 1.6
@export var coin_streak_window := 0.6
## Landing after a long fall: shake when the fall speed was above this (px/s).
@export var hard_land_speed := 420.0
@export var hard_land_shake := 2.5
## Impact frames: black/white silhouette frames on really strong hits (heavy, crits, slam, boss hits).
## Count = rendered frames (0 = off). Also off when hit-stop is disabled in the settings.
@export_range(0, 3) var impact_frames := 2
## Player damage taken that counts as a "really strong" hit (boss hits always do).
@export var impact_frame_hurt_min := 25
## Rounded screen-edge vignette (0 = off), where it starts (0 center .. 1 edge) and corner shape.
@export_range(0.0, 1.0) var vignette_strength := 0.6
@export_range(0.0, 1.0) var vignette_inner := 0.45
@export_range(1.0, 8.0) var vignette_roundness := 3.0
