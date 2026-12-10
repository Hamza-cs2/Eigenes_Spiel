class_name ShadowStepSkill
extends Skill
## Short teleport in the facing direction (stops before walls); the player's next melee hit crits.

@export var distance := 72.0
## Half the player's width + margin, kept free from walls.
@export var wall_margin := 8.0
@export var iframes := 0.25
## Ray height above the feet (World only).
@export var ray_height := 10.0
@export_flags_2d_physics var wall_mask := 1
@export var puff_fx: PackedScene


func activate(player: Node2D) -> void:
	var dir := float(player.get("facing") if "facing" in player else 1)
	var start := player.global_position
	var from := start + Vector2(0, -ray_height)
	var dist := distance
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(dir * (distance + wall_margin), 0), wall_mask)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		dist = maxf(0.0, absf((hit["position"] as Vector2).x - from.x) - wall_margin)
	if puff_fx:
		Effects.spawn(puff_fx, start + Vector2(0, -10))
	player.global_position = start + Vector2(dir * dist, 0)
	if puff_fx:
		Effects.spawn(puff_fx, player.global_position + Vector2(0, -10))
	if "next_hit_crit" in player:
		player.set("next_hit_crit", true)
	var inv = player.get("invincible_timer")
	if inv is Timer and iframes > 0.0:
		(inv as Timer).start(maxf(iframes, (inv as Timer).time_left))
	Audio.sfx("skill_shadow_step", player.global_position)
	finished.emit()
