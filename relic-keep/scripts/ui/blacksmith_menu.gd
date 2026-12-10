class_name BlacksmithMenu
extends CanvasLayer
## Perm-upgrade shop. Pauses the game while open; rows are built from PermUpgradeData.load_all().

signal closed

@onready var shards_label: Label = %ShardsLabel
@onready var list: VBoxContainer = %List
@onready var close_button: Button = %CloseButton

var buttons: Dictionary = {} # id -> Button
var _was_paused := false


func _ready() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	close_button.pressed.connect(close)
	refresh()
	close_button.grab_focus()


func refresh() -> void:
	shards_label.text = tr("BS_SHARDS") % MetaState.shards
	for c in list.get_children():
		c.queue_free()
		list.remove_child(c)
	buttons.clear()
	for u in PermUpgradeData.load_all():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		if u.icon:
			var tr_icon := TextureRect.new()
			tr_icon.texture = u.icon
			tr_icon.custom_minimum_size = Vector2(16, 16)
			row.add_child(tr_icon)
		var info := Label.new()
		info.text = "%s  %s\n%s - %s" % [tr(u.name_key), tr("BS_LEVEL") % [u.level(), u.max_level], tr(u.desc_key), tr(u.effect_per_level)]
		info.add_theme_font_size_override("font_size", 8)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var b := Button.new()
		b.custom_minimum_size = Vector2(90, 0)
		b.text = tr("BS_MAX") if u.is_maxed() else tr("BS_BUY") % u.next_cost()
		b.disabled = not u.can_buy()
		b.pressed.connect(_buy.bind(u))
		row.add_child(b)
		list.add_child(row)
		buttons[u.id] = b


func _buy(u: PermUpgradeData) -> void:
	if u.buy():
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	get_tree().paused = _was_paused
	closed.emit()
	queue_free()
