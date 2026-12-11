class_name StatusComponent
extends Node2D
## Child of the player and of enemies. Holds active statuses, deals DoT, slows/stuns, tints the sprite.
## Owner needs: `sprite: Sprite2D`, `velocity`, and `apply_status_damage(amount: int, tint: Color)`.
## Owner reads: speed_multiplier(), is_stunned(). Feed it with apply_all(info.statuses).

signal status_applied(id: StringName)
signal status_ended(id: StringName)

## Status ids this owner ignores.
@export var immunities: Array[StringName] = []
## Slow/freeze/stun durations are multiplied by this on bosses (BossEnemy owner).
@export var boss_control_mult := 0.3
@export var particle_offset := Vector2(0, -10)

var _active := {} # id -> {data, stacks, left, tick, frozen, fx}
var _owner_node: Node2D


func _ready() -> void:
	_owner_node = get_parent() as Node2D


func apply_all(entries: Array) -> void:
	for e in entries:
		var p := StatusData.parse_entry(e)
		if not p.is_empty():
			apply(p["status"], p["stacks"])


func apply(data: StatusData, stacks := 1) -> void:
	if data.id in immunities:
		return
	var mult := _control_mult(data)
	var s: Dictionary = _active.get(data.id, {})
	if s.is_empty():
		s = {"data": data, "stacks": 0, "left": 0.0, "tick": data.tick_interval, "frozen": false, "fx": null}
		_active[data.id] = s
		s["fx"] = _make_fx(data)
		if Balance.get_default().fx_status_pops:
			Effects.spawn_id(&"status_pop", global_position + particle_offset, false, data.tint) # G4
	if s["frozen"]:
		return
	s["stacks"] = mini(s["stacks"] + stacks, data.max_stacks)
	s["left"] = data.duration * mult
	if data.freeze_at_stacks > 0 and s["stacks"] >= data.freeze_at_stacks:
		s["frozen"] = true
		s["left"] = data.freeze_duration * mult
	_update_tint()
	status_applied.emit(data.id)


func has_status(id: StringName) -> bool:
	return _active.has(id)


func stacks_of(id: StringName) -> int:
	return _active[id]["stacks"] if _active.has(id) else 0


func is_stunned() -> bool:
	for s in _active.values():
		if s["frozen"] or s["data"].stuns:
			return true
	return false


## 1.0 = normal; lower while slowed.
func speed_multiplier() -> float:
	var m := 1.0
	for s in _active.values():
		m *= 1.0 - s["data"].slow_factor * s["stacks"]
	return clampf(m, 0.0, 1.0)


func clear() -> void:
	for id in _active.keys():
		_end(id)


func _control_mult(data: StatusData) -> float:
	if (data.stuns or data.slow_factor > 0.0 or data.freeze_at_stacks > 0) and _owner_node is BossEnemy:
		return boss_control_mult
	return 1.0


func _physics_process(delta: float) -> void:
	for id in _active.keys():
		var s: Dictionary = _active[id]
		var d: StatusData = s["data"]
		s["left"] -= delta
		if d.tick_interval > 0.0 and d.damage_per_tick > 0 and not s["frozen"]:
			s["tick"] -= delta
			if s["tick"] <= 0.0:
				s["tick"] += d.tick_interval
				if not d.tick_only_when_moving or _is_moving():
					_tick(d, s["stacks"])
		if s["left"] <= 0.0:
			_end(id)
		if not is_instance_valid(_owner_node) or ("dead" in _owner_node and _owner_node.dead):
			clear()
			return


func _is_moving() -> bool:
	return "velocity" in _owner_node and absf(_owner_node.velocity.x) > 5.0


func _tick(d: StatusData, stacks: int) -> void:
	if _owner_node.has_method("apply_status_damage"):
		var dmg := d.damage_per_tick * stacks
		if _owner_node is Enemy:  # K5: player's status damage bonus
			dmg = roundi(dmg * (1.0 + GameState.get_stat("status_damage")))
		_owner_node.apply_status_damage(dmg, d.tint)
		if Balance.get_default().fx_status_pops:
			Effects.spawn_id(&"status_tick", global_position + particle_offset, false, d.tint) # G4


func _end(id: StringName) -> void:
	var s: Dictionary = _active[id]
	_active.erase(id)
	if is_instance_valid(s["fx"]):
		s["fx"].queue_free()
	_update_tint()
	status_ended.emit(id)


func _make_fx(d: StatusData) -> Node:
	if d.effect_scene == null:
		return null
	var fx: Node2D = d.effect_scene.instantiate()
	fx.position = particle_offset
	add_child(fx)
	fx.emitting = true
	return fx


## Tints the OWNER node's rgb (enemy telegraphs use sprite.self_modulate, hit flashes sprite.modulate;
## owner.modulate is only used for alpha fades, which we keep).
func _update_tint() -> void:
	if not is_instance_valid(_owner_node):
		return
	var c := Color.WHITE
	for s in _active.values():
		c = c.lerp(s["data"].tint, 0.6)
	_owner_node.modulate = Color(c.r, c.g, c.b, _owner_node.modulate.a)
