extends HBoxContainer
## W6 HUD widget: shows the charges of the equipped off-hand that is in group "offhand_charges"
## (ThrowingKnives). Hidden when none is equipped. One TextureRect pip per max charge.

@export var pip_texture: Texture2D
@export var full_color := Color.WHITE
@export var empty_color := Color(0.3, 0.3, 0.35, 0.6)

@onready var label: Label = $Label
@onready var pips: HBoxContainer = $Pips
@onready var regen: ProgressBar = $Regen

var source: Node = null


func _ready() -> void:
	visible = false


func _process(_delta: float) -> void:
	var s := get_tree().get_first_node_in_group("offhand_charges")
	if s != source:
		source = s
	visible = source != null
	if not visible:
		return
	var mx: int = source.get("max_charges")
	var cur: int = source.get("charges")
	while pips.get_child_count() < mx:
		var t := TextureRect.new()
		t.texture = pip_texture
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		pips.add_child(t)
	while pips.get_child_count() > mx:
		var c := pips.get_child(pips.get_child_count() - 1)
		pips.remove_child(c)
		c.queue_free()
	for i in pips.get_child_count():
		(pips.get_child(i) as CanvasItem).modulate = full_color if i < cur else empty_color
	regen.value = source.call("regen_progress") if source.has_method("regen_progress") else 0.0
	regen.visible = cur < mx


## Charges currently shown (for tests).
func shown_charges() -> int:
	var n := 0
	for c in pips.get_children():
		if (c as CanvasItem).modulate == full_color:
			n += 1
	return n
