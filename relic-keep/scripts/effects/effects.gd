class_name Effects
extends RefCounted
## Central place to spawn particle effects. Every effect is a separate scene in
## res://scenes/effects/ (CPUParticles2D root + burst_effect.gd).
## Effects are added to GameState.effects_root (the current level), so they stay in the world
## and disappear with it. To change how an effect looks, open its scene and edit the particles.

const HIT_SPARK := preload("res://scenes/effects/hit_spark.tscn")
const HEAVY_HIT_SPARK := preload("res://scenes/effects/heavy_hit_spark.tscn")
const ENEMY_DEATH := preload("res://scenes/effects/enemy_death_burst.tscn")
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
static func spawn(scene: PackedScene, world_pos: Vector2, flip_x := false, tint := Color.WHITE) -> BurstEffect:
	var root := GameState.effects_root
	if not is_instance_valid(root) or not root.is_inside_tree():
		return null
	if root.get_tree().get_node_count_in_group(&"vfx") >= Balance.get_default().fx_max_active:
		return null # G4: cap so big fights never flood the screen / the iGPU
	var fx: BurstEffect = scene.instantiate()
	if flip_x:
		fx.direction.x = -fx.direction.x
	fx.modulate = tint
	# Position BEFORE add_child: the burst emits as soon as it enters the tree.
	fx.position = root.to_local(world_pos) if root is Node2D else world_pos
	root.add_child(fx)
	return fx


## Sparks flying away from the attacker. Heavy hits and crits get the big version.
static func hit(world_pos: Vector2, from: Vector2, big := false) -> void:
	spawn(HEAVY_HIT_SPARK if big else HIT_SPARK, world_pos, world_pos.x < from.x)


static func dust(world_pos: Vector2, tint := Color.WHITE) -> void:
	spawn(DUST_PUFF, world_pos, false, tint)
