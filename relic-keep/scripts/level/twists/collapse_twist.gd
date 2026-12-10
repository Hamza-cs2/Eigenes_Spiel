class_name CollapseTwist
extends Node
## Collapsing Mine twist: a collapse front chases the player along the critical path
## (start room -> nearest level exit). Added as child "Twist" of the Level, setup(level) is deferred.

const FRONT := preload("res://scenes/level/collapse_front.tscn")

var front: CollapseFront
var path: Array[RoomTemplate] = []


func setup(level: Level) -> void:
	path = critical_path(level.rooms)
	if path.size() < 2:
		return
	front = FRONT.instantiate()
	front.set_path(path)
	level.add_child(front)


## BFS over rooms joined by connected exits whose door positions coincide.
## Returns [] if there is no START or END room, or no route.
static func critical_path(rooms: Array[RoomTemplate]) -> Array[RoomTemplate]:
	var start: RoomTemplate = null
	for r in rooms:
		if r.room_type == RoomTemplate.RoomType.START:
			start = r
			break
	var empty: Array[RoomTemplate] = []
	if start == null:
		return empty
	var doors := {} # room -> Array[Vector2]
	for r in rooms:
		var list: Array[Vector2] = []
		for e in r.get_exits():
			if e.connected:
				list.append(r.position + e.position)
		doors[r] = list
	var prev := {start: null}
	var queue: Array[RoomTemplate] = [start]
	var goal: RoomTemplate = null
	while not queue.is_empty():
		var cur: RoomTemplate = queue.pop_front()
		if cur.room_type == RoomTemplate.RoomType.END:
			goal = cur
			break
		for other in rooms:
			if prev.has(other) or not _joined(doors[cur], doors[other]):
				continue
			prev[other] = cur
			queue.append(other)
	if goal == null:
		return empty
	var out: Array[RoomTemplate] = []
	var n: RoomTemplate = goal
	while n != null:
		out.push_front(n)
		n = prev[n]
	return out


static func _joined(a: Array, b: Array) -> bool:
	for p: Vector2 in a:
		for q: Vector2 in b:
			if p.distance_to(q) < 1.0:
				return true
	return false
