class_name DarknessTwist
extends Node
## Sunken Catacombs twist: the level is very dark. The player carries a small light, lanterns
## (lantern.tscn) can be lit with E. Lit PointLight2Ds are in group "light_sources" (Lurker reads it).

const LIGHT_TEX := preload("res://assets/sprites/level/light_soft.png")
const LANTERN := preload("res://scenes/level/lantern.tscn")

@export var darkness := Color(0.05, 0.06, 0.1)
@export var player_light_radius := 90.0
@export var max_lanterns_per_room := 2
@export var light_energy := 1.0

var modulate_node: CanvasModulate
var player_light: PointLight2D
var lanterns: Array[Node2D] = []


## Radius in px of a PointLight2D using the soft 128px texture.
static func light_radius(l: PointLight2D) -> float:
	return l.texture.get_width() * 0.5 * l.texture_scale


static func make_light(radius: float, energy := 1.0, color := Color(1, 0.9, 0.7)) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = LIGHT_TEX
	l.texture_scale = radius / (LIGHT_TEX.get_width() * 0.5)
	l.energy = energy
	l.color = color
	l.shadow_enabled = false
	return l


func setup(level: Node) -> void:
	modulate_node = CanvasModulate.new()
	modulate_node.color = darkness
	level.add_child(modulate_node)
	# Q3: full-screen parallax layers under a light cost a lot of fill rate on iGPUs and are barely
	# visible in the dark anyway -> they ignore lights unless Balance.perf_light_background.
	var bg := level.get_node_or_null(^"Background")
	if bg and not Balance.get_default().perf_light_background:
		for c in [bg] + bg.find_children("*", "CanvasItem", true, false):
			if c is CanvasItem:
				(c as CanvasItem).light_mask = 0
	# The run's player (the hub may still have its own player in the group).
	var player: Node2D = null
	var holder := level.get_parent()
	while holder != null and player == null:
		if "player" in holder:
			player = holder.get("player") as Node2D
		holder = holder.get_parent()
	if player == null:
		player = level.get_tree().get_first_node_in_group("player") as Node2D
	if player:
		player_light = make_light(player_light_radius, light_energy)
		player_light.add_to_group("light_sources")
		player.add_child(player_light)
	var rooms: Array = level.get("rooms") if "rooms" in level else []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for room: RoomTemplate in rooms:
		place_lanterns(room, rng)


func place_lanterns(room: RoomTemplate, rng: RandomNumberGenerator) -> void:
	var cells := HazardPlacer.candidate_cells(room)
	if cells.is_empty():
		return
	var count := mini(rng.randi_range(1, max_lanterns_per_room), cells.size())
	var used: Array[Vector2] = []
	var tries := 0
	while used.size() < count and tries < 20:
		tries += 1
		var p := HazardPlacer.spot(room.get_tiles(), cells[rng.randi_range(0, cells.size() - 1)])
		if used.any(func(u: Vector2) -> bool: return u.distance_to(p) < 96.0):
			continue
		var lan := LANTERN.instantiate() as Node2D
		lan.position = p
		room.add_child(lan)
		used.append(p)
		lanterns.append(lan)
