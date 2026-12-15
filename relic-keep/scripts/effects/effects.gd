class_name Effects
extends RefCounted
## Central place to spawn particle effects. Every effect is a separate scene in
## res://scenes/effects/ (CPUParticles2D root + burst_effect.gd).
## Effects are added to GameState.effects_root (the current level), so they stay in the world
## and disappear with it. To change how an effect looks, open its scene and edit the particles.

const HIT_SPARK := preload("res://scenes/effects/hit_spark.tscn")
const HEAVY_HIT_SPARK := preload("res://scenes/effects/heavy_hit_spark.tscn")
const ENEMY_DEATH := preload("res://scenes/effects/enemy_death_burst.tscn")
const ENEMY_DEATH_GORE := preload("res://scenes/effects/enemy_death_gore.tscn")
const ENEMY_DEATH_RING := preload("res://scenes/effects/enemy_death_ring.tscn")
const PLAYER_HURT := preload("res://scenes/effects/player_hurt_burst.tscn")
const DUST_PUFF := preload("res://scenes/effects/dust_puff.tscn")
const GOLD_BURST := preload("res://scenes/effects/gold_burst.tscn")
const SCROLL_BURST := preload("res://scenes/effects/scroll_burst.tscn")
const PICKUP_SPARKLE := preload("res://scenes/effects/pickup_sparkle.tscn")
## G4: effects by id = res://scenes/effects/<id>.tscn (ids listed in docs/ASSETS.md).
const DIR := "res://scenes/effects/"

static var _cache := {}


## Spawns the effect scene `id` (file name without .tscn). Replacing an effect = replacing that file.
static func spawn_id(id: StringName, world_pos: Vector2, flip_x := false, tint := Color.WHITE) -> BurstEffect:
	var scene := scene_of(id)
	return spawn(scene, world_pos, flip_x, tint) if scene else null


## Loads (and caches) the effect scene `id`, or null if it doesn't exist.
static func scene_of(id: StringName) -> PackedScene:
	if not _cache.has(id):
		var path := DIR + String(id) + ".tscn"
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]


## Spawns `scene` at a world position. `flip_x` mirrors the particle direction (for sparks that
## should fly left), `tint` multiplies the particle colors. Returns the effect (or null if there's
## no level).
static func spawn(scene: PackedScene, world_pos: Vector2, flip_x := false, tint := Color.WHITE, amount_mult := 1.0) -> BurstEffect:
	var root := GameState.effects_root
	if not is_instance_valid(root) or not root.is_inside_tree():
		return null
	if root.get_tree().get_node_count_in_group(&"vfx") >= Balance.get_default().fx_max_active:
		return null # G4: cap so big fights never flood the screen / the iGPU
	var fx: BurstEffect = scene.instantiate()
	if flip_x:
		fx.direction.x = -fx.direction.x
	fx.modulate = tint
	if amount_mult != 1.0: # before add_child (changing amount later restarts the burst)
		fx.amount = maxi(1, roundi(fx.amount * amount_mult))
	# Position BEFORE add_child: the burst emits as soon as it enters the tree.
	fx.position = root.to_local(world_pos) if root is Node2D else world_pos
	root.add_child(fx)
	return fx


## Sparks flying away from the attacker. Heavy hits and crits get the big version.
static func hit(world_pos: Vector2, from: Vector2, big := false) -> void:
	spawn(HEAVY_HIT_SPARK if big else HIT_SPARK, world_pos, world_pos.x < from.x)


## Playtest 2: big enemy death = bright ring pop + dark bits + gore splatter (bigger enemies get more).
static func enemy_death(world_pos: Vector2, size_mult := 1.0) -> void:
	spawn(ENEMY_DEATH_RING, world_pos)
	spawn(ENEMY_DEATH, world_pos)
	# Scene amount = the biggest enemies; small ones get fewer bits.
	spawn(ENEMY_DEATH_GORE, world_pos, false, Color.WHITE, clampf(0.3 + 0.28 * size_mult, 0.3, 1.0))


static func dust(world_pos: Vector2, tint := Color.WHITE) -> void:
	spawn(DUST_PUFF, world_pos, false, tint)


# ---------------------------------------------------------------- juice (game feel)
# All tunables live in Balance group "Juice". Every look is its own scene in scenes/effects/.

const SOUL_WISP := preload("res://scenes/effects/soul_wisp.tscn")
const CRIT_BURST := preload("res://scenes/effects/crit_burst.tscn")
const SCREEN_FLASH := preload("res://scenes/effects/sprites/screen_flash.tscn")
const AFTERIMAGE := preload("res://scenes/effects/sprites/afterimage.tscn")
const IMPACT_FRAME := preload("res://scenes/effects/sprites/impact_frame.tscn")

static var _flash: ScreenFlash


## Full-screen flash (parry, getting hurt). Only one at a time; off with Balance.screen_flash_alpha = 0.
static func screen_flash(color: Color, strength := 1.0) -> void:
	var b := Balance.get_default()
	var root := GameState.effects_root
	if b.screen_flash_alpha <= 0.0 or not is_instance_valid(root) or not root.is_inside_tree():
		return
	if is_instance_valid(_flash):
		_flash.queue_free()
	_flash = SCREEN_FLASH.instantiate()
	root.get_tree().root.add_child(_flash)
	_flash.play(color, b.screen_flash_alpha * strength, b.screen_flash_time)


## Fading copy of the current frame of `spr` (dash afterimages). Respects the vfx cap.
static func afterimage(spr: AnimatedSprite2D, tint: Color) -> void:
	var root := GameState.effects_root
	if not is_instance_valid(root) or not root.is_inside_tree() or spr.sprite_frames == null:
		return
	if root.get_tree().get_node_count_in_group(&"vfx") >= Balance.get_default().fx_max_active:
		return
	var ghost: Afterimage = AFTERIMAGE.instantiate()
	ghost.texture = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	ghost.flip_h = spr.flip_h
	ghost.offset = spr.offset
	ghost.centered = spr.centered
	ghost.scale = spr.global_scale
	ghost.position = root.to_local(spr.global_position) if root is Node2D else spr.global_position
	root.add_child(ghost)
	ghost.play(tint, Balance.get_default().afterimage_fade)


static var _impact: ImpactFrame


## 1-3 black/white frames on a really strong hit. Off with Balance.impact_frames = 0 or the hit-stop setting.
static func impact_frame() -> void:
	var b := Balance.get_default()
	var root := GameState.effects_root
	if b.impact_frames <= 0 or not b.hitstop_enabled or not SettingsMenu.hitstop_enabled():
		return
	if not is_instance_valid(root) or not root.is_inside_tree() or is_instance_valid(_impact):
		return
	_impact = IMPACT_FRAME.instantiate()
	root.get_tree().root.add_child(_impact)
	_impact.play(b.impact_frames)
