class_name InventoryPanel
extends VBoxContainer
## Reusable inventory list: weapons (coming later), relics (max 3), backpack (1 spare relic) and
## upgrades. Used by the inventory screen (I) and the pause menu (Esc) - one scene, two places.
##
## Normal mode: relics can be dropped, sold, or swapped with the backpack.
## Swap mode (show_swap): you're standing on a relic with all slots full -> each slot gets a
## "Replace" button. The replaced relic is left lying where the new one was.

## Emitted when swap mode is finished (replaced or cancelled) - the screen closes itself.
signal swap_finished(replaced: bool)

const ITEM_PICKUP := preload("res://scenes/items/item_pickup.tscn")
const DIM := Color(0.5, 0.5, 0.5)

## The pickup we're swapping with (swap mode only).
var _swap_pickup: ItemPickup = null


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
		remove_child(c)
		c.queue_free()
	if is_swapping():
		var new_item := _swap_pickup.item
		_header(tr("INV_NEW_RELIC"))
		_item_row(new_item, [])
	_header(tr("INV_WEAPONS"))
	_equip_row("Main hand", GameState.main_hand)
	_equip_row("Off-hand", GameState.off_hand)
	_equip_row("Skill Q", GameState.skills[0])
	_equip_row("Skill R", GameState.skills[1])
	_header(tr("INV_RELICS") % [GameState.items.size(), GameState.MAX_RELICS])
	for i in GameState.MAX_RELICS:
		if i < GameState.items.size():
			var item: ItemData = GameState.items[i]
			if is_swapping():
				_item_row(item, [[tr("INV_REPLACE"), _replace.bind(i)]])
			else:
				_item_row(item, [[tr("INV_DROP"), _drop.bind(i)], [tr("INV_TO_BACKPACK"), _swap.bind(i)],
						[tr("INV_SELL") % GameState.sell_value(item), _sell.bind(i)]])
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
		_item_row(GameState.backpack, actions)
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
		if c is Button:
			rows.append([c])
		elif c is HBoxContainer:
			var r: Array = []
			for b in c.get_children():
				if b is Button:
					r.append(b)
			if not r.is_empty():
				rows.append(r)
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


func _equip_row(slot: String, res: Resource) -> void:
	if res == null:
		_text("  %s: -" % slot, DIM)
		return
	_text("  %s: %s (%s) | %s" % [slot, EquipmentPickup.equip_name(res), EquipmentPickup.rarity_label(res),
			EquipmentPickup.stats_text(res)], EquipmentPickup.rarity_color(res))


func _item_row(item: ItemData, actions: Array) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var l := Label.new()
	l.text = "  %s - %s" % [item.item_name, item.description]
	l.add_theme_color_override("font_color", item.rarity_color())
	l.add_theme_font_size_override("font_size", 8)
	l.custom_minimum_size.x = 260
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	for a in actions:
		row.add_child(_button(a[0], a[1]))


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
