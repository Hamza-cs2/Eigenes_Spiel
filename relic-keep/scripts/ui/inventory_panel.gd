class_name InventoryPanel
extends VBoxContainer
## Reusable inventory list: weapons, skills (U5), relics (max 3), backpack (1 spare relic) and
## upgrades. Rows = InventoryEntry scenes; focus/hover shows the ItemTooltip (stat compare). Used by the inventory screen (I) and the pause menu (Esc) - one scene, two places.
##
## Normal mode: relics can be dropped, sold, or swapped with the backpack.
## Swap mode (show_swap): you're standing on a relic with all slots full -> each slot gets a
## "Replace" button. The replaced relic is left lying where the new one was.

## Emitted when swap mode is finished (replaced or cancelled) - the screen closes itself.
signal swap_finished(replaced: bool)

const ITEM_PICKUP := preload("res://scenes/items/item_pickup.tscn")
const ENTRY_SCENE := preload("res://scenes/ui/inventory_entry.tscn") # U5
const TOOLTIP_SCENE := preload("res://scenes/ui/item_tooltip.tscn") # U5
const DIM := Color(0.5, 0.5, 0.5)
## Key labels of the skill slots (Q / R).
const SKILL_KEYS: Array[String] = ["Q", "R"]

## The pickup we're swapping with (swap mode only).
var _swap_pickup: ItemPickup = null
## U5: one shared tooltip (top_level, so the VBox doesn't lay it out).
var tooltip: ItemTooltip


func _ready() -> void:
	tooltip = TOOLTIP_SCENE.instantiate()
	add_child(tooltip)
	visibility_changed.connect(func() -> void: if not is_visible_in_tree(): tooltip.visible = false)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Rebuilds the list in normal mode.
func refresh() -> void:
	_swap_pickup = null
	_build()


## Rebuilds the list in swap mode for `pickup`.
func show_swap(pickup: ItemPickup) -> void:
	_swap_pickup = pickup
	_build()


func is_swapping() -> bool:
	return _swap_pickup != null


func _build() -> void:
	var focus_idx := MenuNav.focused_index(self) # U9: keep keyboard focus on the same slot after a rebuild
	for c in get_children():
		if c == tooltip:
			continue
		remove_child(c)
		c.queue_free()
	tooltip.visible = false
	var new_item: ItemData = _swap_pickup.item if is_swapping() else null
	if new_item:
		_header(tr("INV_NEW_RELIC"))
		_entry(new_item, new_item.item_name, new_item.rarity_color(), [])
	# U5: weapons and skills in their own sections; tooltips compare vs the gear in that slot.
	_header(tr("INV_WEAPONS"))
	_equip_row(tr("INV_SLOT_MAIN"), GameState.main_hand)
	_equip_row(tr("INV_SLOT_OFF"), GameState.off_hand)
	_header(tr("INV_SKILLS"))
	for i in GameState.skills.size():
		_equip_row(tr("INV_SLOT_SKILL") % SKILL_KEYS[mini(i, SKILL_KEYS.size() - 1)], GameState.skills[i])
	_header(tr("INV_RELICS") % [GameState.items.size(), GameState.MAX_RELICS])
	# Relic tooltips compare vs the new relic (swap mode) or vs the backpack relic (what a swap would change).
	var relic_ref: ItemData = new_item if new_item else GameState.backpack
	for i in GameState.MAX_RELICS:
		if i < GameState.items.size():
			var item: ItemData = GameState.items[i]
			if is_swapping():
				_entry(item, item.item_name, item.rarity_color(), [[tr("INV_REPLACE"), _replace.bind(i)]], relic_ref)
			else:
				_entry(item, item.item_name, item.rarity_color(), [[tr("INV_DROP"), _drop.bind(i)],
						[tr("INV_TO_BACKPACK"), _swap.bind(i)],
						[tr("INV_SELL") % GameState.sell_value(item), _sell.bind(i)]], relic_ref)
		else:
			_text(tr("INV_EMPTY"), DIM)
	_header(tr("INV_BACKPACK"))
	if GameState.backpack:
		var actions := []
		if is_swapping():
			actions.append([tr("INV_REPLACE"), _replace.bind(-1)])
		else:
			actions.append([tr("INV_DROP"), _drop.bind(-1)])
			if GameState.items.size() < GameState.MAX_RELICS:
				actions.append([tr("INV_EQUIP"), _swap.bind(-1)])
			actions.append([tr("INV_SELL") % GameState.sell_value(GameState.backpack), _sell.bind(-1)])
		var bp := GameState.backpack
		_entry(bp, bp.item_name, bp.rarity_color(), actions, new_item)
	else:
		_text(tr("INV_EMPTY"), DIM)
	if is_swapping():
		var cancel := _button(tr("INV_CANCEL"), _cancel_swap)
		add_child(cancel)
	else:
		_header(tr("INV_UPGRADES") % GameState.upgrade_count)
		if GameState.upgrades.is_empty():
			_text(tr("INV_NO_UPGRADES"), DIM)
		for stat in GameState.upgrades:
			_text("  " + GameState.format_stat(stat, GameState.upgrades[stat]), Color(0.8, 0.65, 1))
	_link_rows()
	if focus_idx >= 0:
		MenuNav.focus_index(self, focus_idx)


## U9: W/S moves between rows (wrapping, keeping the column), A/D moves inside a row.
func _link_rows() -> void:
	var rows: Array = [] # Array of Array[Button]
	for c in get_children():
		if c is InventoryEntry:
			rows.append((c as InventoryEntry).buttons())
		elif c is Button:
			rows.append([c])
	for i in rows.size():
		var row: Array = rows[i]
		var up: Array = rows[(i - 1 + rows.size()) % rows.size()]
		var down: Array = rows[(i + 1) % rows.size()]
		for j in row.size():
			var b: Button = row[j]
			b.focus_neighbor_top = b.get_path_to(up[mini(j, up.size() - 1)])
			b.focus_neighbor_bottom = b.get_path_to(down[mini(j, down.size() - 1)])
			if j > 0:
				b.focus_neighbor_left = b.get_path_to(row[j - 1])
			if j < row.size() - 1:
				b.focus_neighbor_right = b.get_path_to(row[j + 1])


## First button in the list (for keyboard / gamepad focus).
func first_button() -> Button:
	for b in find_children("*", "Button", true, false):
		return b
	return null


## All entries (rows with an item) in list order.
func entries() -> Array[InventoryEntry]:
	var out: Array[InventoryEntry] = []
	for c in get_children():
		if c is InventoryEntry and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _header(t: String) -> void:
	_text(t, Color(1, 0.85, 0.4), 10)


func _text(t: String, col := Color.WHITE, size := 8) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", size)
	add_child(l)
	return l


func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", 8)
	b.pressed.connect(cb)
	return b


## Weapon / skill slot. Tooltip compares vs the gear that slot would hold (itself -> no deltas).
func _equip_row(slot: String, res: Resource) -> void:
	if res == null:
		_text("  %s: -" % slot, DIM)
		return
	_entry(res, "%s: %s" % [slot, EquipmentPickup.equip_name(res)], EquipmentPickup.rarity_color(res), [])


func _entry(res: Resource, text: String, col: Color, actions: Array, ref: Resource = null) -> InventoryEntry:
	var e: InventoryEntry = ENTRY_SCENE.instantiate()
	add_child(e)
	e.setup(res, text, col, actions, ref)
	e.hovered.connect(_show_tooltip)
	return e


## U5: tooltip for the focused / hovered entry.
func _show_tooltip(e: InventoryEntry) -> void:
	if not is_instance_valid(e) or e.is_queued_for_deletion():
		return
	tooltip.show_for(e.item, e.compare_to)
	tooltip.place_near.call_deferred(e)


## Hide the tooltip when focus leaves the entries (e.g. to the pause menu buttons).
func _on_focus_changed(c: Control) -> void:
	if c == null or not is_ancestor_of(c) or _entry_of(c) == null:
		tooltip.visible = false


func _entry_of(c: Control) -> InventoryEntry:
	var n: Node = c
	while n != null and n != self:
		if n is InventoryEntry:
			return n
		n = n.get_parent()
	return null


# ---------------------------------------------------------------- actions

func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _drop(index: int) -> void:
	var item := GameState.remove_item(index)
	var player := _player()
	if item and player and is_instance_valid(GameState.effects_root):
		var p: ItemPickup = ITEM_PICKUP.instantiate()
		p.item = item
		p.position = GameState.effects_root.to_local(player.global_position) + Vector2(-20, 0)
		GameState.effects_root.add_child(p)
	refresh()


func _sell(index: int) -> void:
	var item := GameState.remove_item(index)
	if item:
		GameState.add_coins(GameState.sell_value(item))
	refresh()


func _swap(index: int) -> void:
	if index < 0:
		GameState.swap_backpack(-1)
	elif GameState.backpack:
		GameState.swap_backpack(index)
	else:
		GameState.backpack = GameState.remove_item(index)
		GameState.items_changed.emit()
	refresh()


func _replace(index: int) -> void:
	if not is_instance_valid(_swap_pickup):
		_cancel_swap()
		return
	var old := GameState.replace_item(index, _swap_pickup.item)
	_swap_pickup.set_item(old) # the old relic stays on the ground
	_swap_pickup = null
	swap_finished.emit(true)


func _cancel_swap() -> void:
	_swap_pickup = null
	swap_finished.emit(false)
