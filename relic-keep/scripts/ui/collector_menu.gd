class_name CollectorMenu
extends CanvasLayer
## Lists found blueprints (MetaState flag "blueprint_<id>") of still-locked items; pay shards to unlock.

signal closed

@onready var shards_label: Label = %ShardsLabel
@onready var list: VBoxContainer = %List
@onready var close_button: Button = %CloseButton

var buttons: Dictionary = {} # id -> Button
var _was_paused := false
var _focus_row := -1


## Pays the cost and unlocks. False if unknown/already unlocked/no blueprint/not enough shards.
static func try_unlock(id: StringName) -> bool:
	var it := ItemDB.item_by_id(id)
	if it == null or ItemDB.is_available(it) or not MetaState.get_flag(BlueprintPickup.flag_name(id)):
		return false
	if not MetaState.spend_shards(ItemDB.unlock_cost_of(it)):
		return false
	MetaState.unlock(id)
	return true


func _ready() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	close_button.pressed.connect(close)
	MenuInput.attach(self, $Root, close) # U9: Q / Esc / B closes
	($Root/Box/Scroll as ScrollContainer).follow_focus = true
	refresh()
	MenuNav.focus_first($Root) # first affordable row, else Close


func refresh() -> void:
	_focus_row = -1
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f is Button:
		_focus_row = buttons.values().find(f)
	shards_label.text = tr("CO_SHARDS") % MetaState.shards
	for c in list.get_children():
		c.queue_free()
		list.remove_child(c)
	buttons.clear()
	for it in ItemDB.locked_items():
		var id := ItemDB.item_id(it)
		if not MetaState.get_flag(BlueprintPickup.flag_name(id)):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var info := Label.new()
		info.text = "%s\n%s" % [ItemDB.item_name_of(it), tr("CO_BLUEPRINT")]
		info.add_theme_font_size_override("font_size", 8)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var b := Button.new()
		b.custom_minimum_size = Vector2(90, 0)
		var cost := ItemDB.unlock_cost_of(it)
		b.text = tr("CO_BUY") % cost
		b.disabled = MetaState.shards < cost
		b.pressed.connect(_buy.bind(id))
		row.add_child(b)
		list.add_child(row)
		buttons[id] = b
	if buttons.is_empty():
		var none := Label.new()
		none.text = tr("CO_NONE")
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(none)
	_link()


## U9: W/S cycles rows + Close (wrapping); keeps focus on the same row after a rebuild.
func _link() -> void:
	var list_buttons: Array = buttons.values()
	list_buttons.append(close_button)
	MenuNav.link(list_buttons)
	if _focus_row >= 0:
		(list_buttons[mini(_focus_row, list_buttons.size() - 1)] as Control).grab_focus()


func _buy(id: StringName) -> void:
	if try_unlock(id):
		var it := ItemDB.item_by_id(id)
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			hud.show_toast(tr("CO_UNLOCKED") % ItemDB.item_name_of(it))
	refresh()


func close() -> void:
	get_tree().paused = _was_paused
	closed.emit()
	queue_free()
