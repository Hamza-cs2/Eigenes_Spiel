class_name LoreNotePickup
extends Area2D
## L2: lore note lying in the level. Touch -> CodexBook.collect_note (MetaState), toast. Layer 6, mask 2.
## Placed by Level via place_in_level() (chance per level from Balance, higher in hard regions).

const SCENE_PATH := "res://scenes/items/lore_note.tscn"

var note_id := ""
var _taken := false
var _time := 0.0

@onready var icon: Sprite2D = $Icon


## Rolls the per-level chance and puts one uncollected note on a random item/enemy spot of a normal room.
static func place_in_level(rooms: Array, rd: RegionData, rng: RandomNumberGenerator) -> LoreNotePickup:
	var b := Balance.get_default()
	var chance := b.lore_note_chance_hard if rd != null and rd.is_hard else b.lore_note_chance
	if rng.randf() >= chance:
		return null
	var note := LoreNoteData.pick_uncollected(rd.id if rd else "", rng)
	if note == null:
		return null
	var spots: Array = []
	for room: RoomTemplate in rooms:
		if room.room_type != RoomTemplate.RoomType.NORMAL:
			continue
		for m in room.get_markers("ItemSpawns") + room.get_markers("EnemySpawns"):
			if not (m is EnemySpawn and m.kind == EnemySpawn.Kind.AIR):
				spots.append([room, m.position])
	if spots.is_empty():
		return null
	var spot: Array = spots[rng.randi_range(0, spots.size() - 1)]
	return spawn(spot[0], spot[1] + Vector2(-10, 0), note.id)


static func spawn(parent: Node, pos: Vector2, id: String) -> LoreNotePickup:
	var p: LoreNotePickup = (load(SCENE_PATH) as PackedScene).instantiate()
	p.note_id = id
	p.position = pos
	parent.add_child(p)
	return p


func _ready() -> void:
	body_entered.connect(func(body: Node2D) -> void:
		if body is Player:
			collect())


func collect() -> void:
	if _taken:
		return
	_taken = true
	CodexBook.collect_note(StringName(note_id))
	Audio.sfx("pickup")
	var note := LoreNoteData.by_id(note_id)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast(tr("CX_NOTE_FOUND") % (tr(note.title_key) if note else note_id))
	queue_free()


func _process(delta: float) -> void:
	_time += delta
	icon.position.y = -8.0 + sin(_time * 3.0) * 1.5
