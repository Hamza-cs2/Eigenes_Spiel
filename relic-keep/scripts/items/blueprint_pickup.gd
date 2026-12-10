class_name BlueprintPickup
extends Area2D
## Blueprint scroll for a still-locked item. Touch -> MetaState flag "blueprint_<id>" (found, not unlocked);
## the Collector in the hub unlocks it for shards. Layer 6, mask 2.

const SCENE_PATH := "res://scenes/items/blueprint_pickup.tscn"

var item_id: StringName = &""
var _taken := false

@onready var icon: PickupVisual = $Icon
## Outline colour of blueprints (shows the item's icon, tinted like a blueprint).
@export var blueprint_color := Color(0.4, 0.75, 1.0)
@onready var label: Label = $Label


## Rolls `chance`; on success drops a blueprint for a random locked item without a found blueprint.
static func maybe_drop(parent: Node, pos: Vector2, chance: float) -> BlueprintPickup:
	if parent == null or randf() >= chance:
		return null
	return drop(parent, pos)


static func drop(parent: Node, pos: Vector2, id: StringName = &"") -> BlueprintPickup:
	if id == &"":
		var options: Array[Resource] = []
		for it in ItemDB.locked_items():
			if not MetaState.get_flag(flag_name(ItemDB.item_id(it))):
				options.append(it)
		if options.is_empty():
			return null
		id = ItemDB.item_id(options[randi_range(0, options.size() - 1)])
	var b: BlueprintPickup = (load(SCENE_PATH) as PackedScene).instantiate()
	b.item_id = id
	b.position = pos
	parent.add_child.call_deferred(b)
	return b


static func flag_name(id: StringName) -> StringName:
	return StringName("blueprint_%s" % id)


func _ready() -> void:
	var it := ItemDB.item_by_id(item_id)
	label.text = ItemDB.item_name_of(it) if it else String(item_id)
	icon.show_icon(Icons.of(it), blueprint_color)
	icon.self_modulate = Color(0.7, 0.85, 1.0)
	body_entered.connect(func(b: Node2D) -> void:
		if b is Player:
			collect())


func collect() -> void:
	if _taken:
		return
	_taken = true
	MetaState.set_flag(flag_name(item_id))
	Audio.sfx("pickup", global_position)
	var it := ItemDB.item_by_id(item_id)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast(tr("CO_FOUND") % (ItemDB.item_name_of(it) if it else String(item_id)))
	queue_free()
