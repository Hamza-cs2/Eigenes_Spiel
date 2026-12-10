extends Node2D
## The shopkeeper. Only for looks: greets you when you come close.
## L3: lines come from data/text/dialog/<bark_id>.json (DialogPicker bark format, keys in data/text/l3.csv).

@export var bark_id := "shopkeeper_barks"

@onready var speech: Label = $Speech
@onready var area: Area2D = $Area


func _ready() -> void:
	speech.visible = false
	area.body_entered.connect(func(b: Node2D) -> void:
		if b is Player:
			greet())
	area.body_exited.connect(func(b: Node2D) -> void: if b is Player: speech.visible = false)


## Shows one bark. Returns its key ("" = none).
func greet() -> String:
	var key := DialogPicker.pick_bark(bark_id)
	speech.text = tr(key)
	speech.visible = key != ""
	return key
