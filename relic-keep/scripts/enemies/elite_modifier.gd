class_name EliteModifier
extends Node
## Elite enemy logic. Add as child of an Enemy via EliteModifier.make_elite(enemy, affix).
## Affixes: fast, shielded, burning, splitting.

const AURA := preload("res://scenes/effects/elite_aura.tscn")
const WALKER := preload("res://scenes/enemies/walker.tscn")
const FLYER := preload("res://scenes/enemies/flyer.tscn")
static var ELITE_CHANCE: float = Balance.get_default().elite_chance
static var CHANCE_PER_DEPTH: float = Balance.get_default().elite_chance_per_depth
static var CHANCE_PER_LOOP: float = Balance.get_default().elite_chance_per_loop
static var HP_MULT: float = Balance.get_default().elite_hp_mult
static var SCALE_MULT: float = Balance.get_default().elite_scale_mult
static var FAST_MULT: float = Balance.get_default().elite_fast_mult
static var SHIELD_HITS: int = Balance.get_default().elite_shield_hits
static var COIN_MULT: int = Balance.get_default().elite_coin_mult
static var KEY_CHANCE: float = Balance.get_default().elite_key_chance
static var SPLIT_COUNT: int = Balance.get_default().elite_split_count
const AFFIXES: Array[StringName] = [&"fast", &"shielded", &"burning", &"splitting"]
const AFFIX_COLORS := {
	&"fast": Color(0.4, 0.9, 1.0), &"shielded": Color(0.6, 0.6, 1.0),
	&"burning": Color(1.0, 0.5, 0.1), &"splitting": Color(0.5, 1.0, 0.4)}

var enemy: Enemy
var affix: StringName = &""
var shield_hits := 0


static func elite_chance(depth: int, loop: int) -> float:
	return ELITE_CHANCE + CHANCE_PER_DEPTH * depth + CHANCE_PER_LOOP * loop


## Roll for one enemy (never bosses). Returns the modifier or null.
static func roll(e: Enemy, rng: RandomNumberGenerator) -> EliteModifier:
	if e is BossEnemy:
		return null
	if not GameState.force_elite and rng.randf() >= elite_chance(GameState.depth, GameState.loop):
		return null
	return make_elite(e, AFFIXES[rng.randi_range(0, AFFIXES.size() - 1)])


static func make_elite(e: Enemy, p_affix: StringName) -> EliteModifier:
	var m := EliteModifier.new()
	m.name = "EliteModifier"
	m.enemy = e
	m.affix = p_affix
	e.max_hp = roundi(e.max_hp * HP_MULT)
	e.hp = e.max_hp
	# Visual only: never scale a physics body (CharacterBody2D) – it breaks collisions (enemies sank into floors).
	var spr := e.get_node_or_null("Sprite") as Node2D
	if spr:
		spr.scale *= SCALE_MULT
		spr.position.y *= SCALE_MULT
	e.coin_drop *= COIN_MULT
	e.key_drop_chance = KEY_CHANCE
	var aura := AURA.instantiate() as CPUParticles2D
	aura.color = AFFIX_COLORS.get(p_affix, Color.WHITE)
	e.add_child(m)
	# The modifier is a plain Node (no transform) -> the aura must hang on the enemy itself,
	# otherwise every aura is drawn at world (0, 0).
	aura.name = "EliteAura"
	aura.position = spr.position if spr else Vector2(0, -12)
	e.add_child(aura)
	m._apply()
	# G4: spawn flash in the affix color (once the enemy is in the world).
	var flash := func() -> void:
		if is_instance_valid(e) and e.is_inside_tree():
			Effects.spawn_id(&"elite_spawn", e.global_position + aura.position, false, aura.color)
	if e.is_inside_tree():
		flash.call_deferred()
	else:
		e.tree_entered.connect(flash.call_deferred, CONNECT_ONE_SHOT)
	return m


func _apply() -> void:
	enemy.died.connect(func(_e: Enemy) -> void: _drop_shards())
	match affix:
		&"fast":
			enemy.move_speed *= FAST_MULT
		&"shielded":
			shield_hits = SHIELD_HITS
			if enemy.hurtbox and enemy.hurtbox.hurt.is_connected(enemy._on_hurt):
				# Run before Enemy._on_hurt so we can zero the damage.
				enemy.hurtbox.hurt.disconnect(enemy._on_hurt)
				enemy.hurtbox.hurt.connect(_on_hurt_first)
				enemy.hurtbox.hurt.connect(enemy._on_hurt)
		&"burning":
			for hb in enemy.find_children("*", "Hitbox", true, false):
				if not &"burn" in hb.statuses:
					hb.statuses.append(&"burn")
		&"splitting":
			enemy.died.connect(_on_died)


func _on_hurt_first(info: DamageInfo) -> void:
	if shield_hits > 0:
		shield_hits -= 1
		info.amount = 0
		info.statuses = []
		enemy.sprite.modulate = Color(0.6, 0.6, 3.0)


func _on_died(_e: Enemy) -> void:
	var parent := enemy.get_parent()
	var space := enemy.get_world_2d().direct_space_state
	# Flyers split into flyers, ground enemies into walkers. Never spawn inside a wall/floor:
	# fall back to the dead enemy's own spot if the side offset is blocked.
	var scene := FLYER if not enemy.uses_gravity else WALKER
	for i in SPLIT_COUNT:
		var w := scene.instantiate() as Enemy
		var pos := enemy.position + Vector2((i * 2 - 1) * 10, -4)
		if _blocked(space, parent, pos):
			pos = enemy.position + Vector2(0, -4)
		w.position = pos
		parent.call_deferred("add_child", w)


## True if a small box (body-sized) at local_pos overlaps world tiles.
func _blocked(space: PhysicsDirectSpaceState2D, parent: Node, local_pos: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(10, 14)
	q.shape = box
	var world_pos: Vector2 = parent.to_global(local_pos) if parent is Node2D else local_pos
	q.transform = Transform2D(0, world_pos + Vector2(0, -9))
	q.collision_mask = 1
	return not space.intersect_shape(q, 1).is_empty()


func _drop_shards() -> void:
	LootPickup.spawn_shards(enemy.get_parent(), enemy.position + Vector2(0, -12), Balance.get_default().shards_elite)
	BlueprintPickup.maybe_drop(enemy.get_parent(), enemy.position + Vector2(0, -12), Balance.get_default().blueprint_chance_elite)
