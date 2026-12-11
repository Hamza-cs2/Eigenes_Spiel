class_name OldKeeper
extends Npc
## FIX4: the Old Keeper sells nothing. His "Any advice?" choice (id `advice_choice`) opens a short
## follow-up dialog with one random hint from `advice_keys` (text keys, see data/text/l3_dialog.csv).

@export var advice_choice := "advice"
@export var advice_keys: PackedStringArray = []

## Last hint key shown (tests / debugging).
var last_advice := ""


func _on_finished(choice_id: String) -> void:
	super._on_finished(choice_id)
	if choice_id == advice_choice:
		give_advice()


## Opens a one-line dialog with a random hint. Returns false if nothing to say or already talking.
func give_advice() -> bool:
	if advice_keys.is_empty() or _is_talking():
		return false
	last_advice = advice_keys[randi() % advice_keys.size()]
	_box = DIALOG_SCENE.instantiate()
	get_tree().root.add_child(_box)
	_box.finished.connect(_on_finished)
	prompt.visible = false
	bark_label.visible = false
	return _box.open_data({"lines": [{"speaker": npc_name, "text": last_advice}], "choices": []})
