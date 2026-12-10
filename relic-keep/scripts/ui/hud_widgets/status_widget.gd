extends HBoxContainer
## G3 HUD widget: one icon (Icons.get_icon("statuses", id)) per status currently on the player.
## Polls the player's StatusComponent; hidden when no status is active.

@export var icon_size := Vector2(12, 12)

## Node whose `status` is shown; null = first node in group "player".
var target: Node = null
var _shown: Array[String] = []


func _ready() -> void:
	visible = false


func _process(_delta: float) -> void:
	var active: Array[String] = []
	var p := target if is_instance_valid(target) else get_tree().get_first_node_in_group("player")
	var sc: StatusComponent = p.get("status") if p and "status" in p else null
	if sc:
		for id in Icons.ids("statuses"):
			if sc.has_status(StringName(id)):
				active.append(id)
	if active != _shown:
		_rebuild(active)


func _rebuild(active: Array[String]) -> void:
	_shown = active
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for id in active:
		var t := TextureRect.new()
		t.texture = Icons.get_icon("statuses", id)
		t.custom_minimum_size = icon_size
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.name = id
		var d := Icons.get_data("statuses", id)
		t.tooltip_text = str(d.get("display_name")) if d else id
		add_child(t)
	visible = not active.is_empty()


## Status ids currently shown (for tests).
func shown_ids() -> Array[String]:
	return _shown
