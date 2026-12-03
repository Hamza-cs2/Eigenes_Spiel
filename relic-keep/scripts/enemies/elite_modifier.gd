class_name EliteModifier
extends Node
## Elite enemy logic. Add as child of an Enemy via EliteModifier.make_elite(enemy, affix).
## Affixes: fast, shielded, burning, splitting.

const AURA := preload("res://scenes/effects/elite_aura.tscn")
const WALKER := preload("res://scenes/enemies/walker.tscn")
const ELITE_CHANCE := 0.05
const CHANCE_PER_DEPTH := 0.02
const CHANCE_PER_LOOP := 0.05
const HP_MULT := 2.5
const SCALE_MULT := 1.25
const FAST_MULT := 1.4
const SHIELD_HITS := 3
const COIN_MULT := 3
const KEY_CHANCE := 0.25
const SPLIT_COUNT := 2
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
	m.add_child(aura)
	m._apply()
	return m


func _apply() -> void:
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
	for i in SPLIT_COUNT:
		var w := WALKER.instantiate() as Enemy
		w.position = enemy.position + Vector2((i * 2 - 1) * 10, -4)
		parent.call_deferred("add_child", w)


## TODO: Shards (M1) – drop shards once they exist.
func _drop_shards() -> void:
	pass
