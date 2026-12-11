class_name CollapseFront
extends Node2D
## Collapse wall: after `delay` s it moves along `path` (room centres) at `speed` px/s.
## Each room on the path collapses (zone + particles) once the front reaches its centre.

signal room_collapsed(room: RoomTemplate)

const ZONE := preload("res://scenes/level/collapse_zone.tscn")
const ROCK := preload("res://scenes/hazards/falling_rock.tscn")
const WARNING := preload("res://scenes/ui/collapse_warning.tscn")

@export var delay: float = Balance.get_default().collapse_delay
@export var speed: float = Balance.get_default().collapse_speed
@export var damage: int = Balance.get_default().collapse_damage
@export var tick: float = Balance.get_default().collapse_tick
@export var rock_interval := 1.6
@export var rock_spread := 160.0

## Rooms along the critical path, start -> exit.
var rooms: Array[RoomTemplate] = []
var collapsed: Array[RoomTemplate] = []
var progress := 0.0 ## px travelled along the path
var elapsed := 0.0
var active := false

var _points := PackedVector2Array()
var _cum := PackedFloat32Array()
var _rock_t := 0.0
var _warning: CollapseWarning


## Call before/after add_child (needs `rooms`). Builds the polyline through the room centres.
func set_path(p_rooms: Array[RoomTemplate]) -> void:
	rooms = p_rooms
	_points.clear()
	_cum.clear()
	var d := 0.0
	for i in rooms.size():
		var c := rooms[i].get_rect_px().get_center()
		if i > 0:
			d += _points[i - 1].distance_to(c)
		_points.append(c)
		_cum.append(d)
	if not _points.is_empty():
		global_position = _points[0]


func _ready() -> void:
	_warning = WARNING.instantiate()
	add_child(_warning)


func total_length() -> float:
	return 0.0 if _cum.is_empty() else _cum[_cum.size() - 1]


func _physics_process(delta: float) -> void:
	if _points.is_empty():
		return
	elapsed += delta
	if not active and elapsed >= delay:
		active = true
	if active:
		progress = minf(progress + speed * delta, total_length())
		global_position = position_at(progress)
		_collapse_reached()
		_drop_rocks(delta)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and active:
		_warning.update_distance(global_position.distance_to(player.global_position), delta)
	else:
		_warning.update_distance(INF, delta)


func position_at(dist: float) -> Vector2:
	for i in range(1, _points.size()):
		if dist <= _cum[i]:
			var seg := _cum[i] - _cum[i - 1]
			return _points[i - 1].lerp(_points[i], 0.0 if seg <= 0.0 else (dist - _cum[i - 1]) / seg)
	return _points[_points.size() - 1]


func _collapse_reached() -> void:
	for i in rooms.size():
		if progress >= _cum[i] and not collapsed.has(rooms[i]):
			collapse_room(rooms[i])


func collapse_room(room: RoomTemplate) -> void:
	collapsed.append(room)
	var zone: CollapseZone = ZONE.instantiate()
	zone.configure(room.get_rect_px().size, damage, tick)
	room.add_child(zone)
	var r := room.get_rect_px()
	Effects.spawn_id(&"collapse_dust", Vector2(clampf(global_position.x, r.position.x, r.end.x), r.position.y + 40.0)) # G4
	room_collapsed.emit(room)


## Rocks fall near the player in a room the front has not reached yet.
func _drop_rocks(delta: float) -> void:
	_rock_t -= delta
	if _rock_t > 0.0:
		return
	_rock_t = rock_interval
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	for room in rooms:
		var rect := room.get_rect_px()
		if rect.has_point(player.global_position) and not collapsed.has(room):
			var rock: FallingRock = ROCK.instantiate()
			var x := clampf(player.global_position.x + randf_range(-rock_spread, rock_spread), rect.position.x + 40.0, rect.end.x - 40.0)
			rock.position = room.to_local(Vector2(x, rect.position.y + 36.0))
			room.add_child(rock)
			return
