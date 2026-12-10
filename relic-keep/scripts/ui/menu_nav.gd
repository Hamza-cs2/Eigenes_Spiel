class_name MenuNav
extends RefCounted
## U9: static helpers for keyboard/gamepad-only menus (focus order, first focus, A/D on toggles).
## Keys come from the ui_* actions in project.godot (WASD/arrows/D-pad/left stick, E/Enter/A, Q/Esc/B).


## Focusable, visible controls under `root` in tree order.
static func focusables(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	if root == null:
		return out
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if c.focus_mode != Control.FOCUS_NONE and c.is_visible_in_tree():
			out.append(c)
	return out


## Focuses the first enabled focusable control under `root` (falls back to the first disabled one).
static func focus_first(root: Node) -> Control:
	var all := focusables(root)
	for c in all:
		if not (c is BaseButton and (c as BaseButton).disabled):
			c.grab_focus()
			return c
	if not all.is_empty():
		all[0].grab_focus()
		return all[0]
	return null


## Focuses entry `index` of focusables(root) (clamped), e.g. to restore focus after a list rebuild.
static func focus_index(root: Node, index: int) -> Control:
	var all := focusables(root)
	if all.is_empty():
		return null
	var c := all[clampi(index, 0, all.size() - 1)]
	c.grab_focus()
	return c


## Index of the focused control among focusables(root) (-1 if focus is elsewhere).
static func focused_index(root: Node) -> int:
	if root == null or not root.is_inside_tree():
		return -1
	var f := root.get_viewport().gui_get_focus_owner()
	return focusables(root).find(f) if f else -1


## Up/down (or left/right) neighbours along `list`, wrapping at the ends.
static func link(list: Array, vertical := true, wrap := true) -> void:
	var n := list.size()
	for i in n:
		var c: Control = list[i]
		var prev: Control = list[(i - 1 + n) % n] if (wrap or i > 0) else c
		var next: Control = list[(i + 1) % n] if (wrap or i < n - 1) else c
		if vertical:
			c.focus_neighbor_top = c.get_path_to(prev)
			c.focus_neighbor_bottom = c.get_path_to(next)
		else:
			c.focus_neighbor_left = c.get_path_to(prev)
			c.focus_neighbor_right = c.get_path_to(next)
		c.focus_previous = c.get_path_to(prev)
		c.focus_next = c.get_path_to(next)


## Lets ui_left / ui_right (A/D, arrows, D-pad) change CheckButtons (toggle) and OptionButtons (cycle).
## Sliders already react to ui_left / ui_right by themselves.
static func make_lr_adjustable(c: Control) -> void:
	c.gui_input.connect(func(event: InputEvent) -> void:
		var dir := 0
		if event.is_action_pressed(&"ui_left", true):
			dir = -1
		elif event.is_action_pressed(&"ui_right", true):
			dir = 1
		if dir == 0:
			return
		c.accept_event()
		if c is OptionButton:
			var o := c as OptionButton
			if o.item_count > 0:
				var i := posmod(o.selected + dir, o.item_count)
				o.select(i)
				o.item_selected.emit(i)
		elif c is CheckButton or c is CheckBox:
			(c as BaseButton).button_pressed = not (c as BaseButton).button_pressed)
