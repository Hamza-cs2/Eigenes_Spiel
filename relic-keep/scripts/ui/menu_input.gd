class_name MenuInput
extends Node
## U9: keyboard/gamepad helper for one menu. Add with MenuInput.attach(host, ...).
##  - Back: Esc ("pause") closes on press, Q / gamepad B (other ui_cancel keys) close on RELEASE,
##    so the same press can't also fire skill_1 / dash after the game unpauses.
##  - If nothing inside the menu has focus, any ui_up/down/left/right/accept press focuses the first button.
##  - Adds a MenuPrompts bar ("[E] Confirm  [Q] Back") to the host.
## Active only while the host and `focus_root` are visible, `gate` (if set) returns true and the
## current focus owner (if any) is inside `focus_root`.

signal back_pressed

const PROMPTS_SCENE := preload("res://scenes/ui/menu_prompts.tscn")
const NAV_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept"]

## Node whose focusable children belong to this menu (Control or CanvasLayer).
var focus_root: Node
## Optional extra condition (Callable returning bool), e.g. "settings sub-menu is not open".
var gate: Callable
## False = Q/B do nothing here (menus you can't back out of, e.g. upgrade choice).
var back_enabled := true
var prompts: MenuPrompts

var _armed := false


## Creates the helper as child of `host`. `on_back` is connected to back_pressed (if valid).
static func attach(host: Node, root: Node = null, on_back: Callable = Callable(), gate_cb: Callable = Callable(),
		with_prompts := true) -> MenuInput:
	var m := MenuInput.new()
	m.name = "MenuInput"
	m.focus_root = root if root else host
	m.gate = gate_cb
	m.back_enabled = on_back.is_valid()
	if on_back.is_valid():
		m.back_pressed.connect(on_back)
	host.add_child(m)
	if with_prompts:
		m.prompts = PROMPTS_SCENE.instantiate()
		m.prompts.show_back = m.back_enabled
		host.add_child(m.prompts)
	return m


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_active() -> bool:
	var host := get_parent()
	if host == null or not _node_visible(host) or not _node_visible(focus_root):
		return false
	if gate.is_valid() and not bool(gate.call()):
		return false
	var f := get_viewport().gui_get_focus_owner()
	return f == null or focus_root == f or focus_root.is_ancestor_of(f)


func _unhandled_input(event: InputEvent) -> void:
	if not is_active():
		_armed = false
		return
	if event.is_action(&"ui_cancel") or event.is_action(&"pause"):
		if not back_enabled:
			return
		if event.is_action_pressed(&"pause"):
			_armed = false
			get_viewport().set_input_as_handled()
			Audio.sfx("ui_back")
			back_pressed.emit()
		elif event.is_action_pressed(&"ui_cancel"):
			_armed = true
			get_viewport().set_input_as_handled()
		elif event.is_action_released(&"ui_cancel") and _armed:
			_armed = false
			get_viewport().set_input_as_handled()
			Audio.sfx("ui_back")
			back_pressed.emit()
		return
	var f := get_viewport().gui_get_focus_owner()
	if f != null and (focus_root == f or focus_root.is_ancestor_of(f)):
		return
	for a in NAV_ACTIONS:
		if event.is_action_pressed(a):
			if MenuNav.focus_first(focus_root):
				get_viewport().set_input_as_handled()
			return


static func _node_visible(n: Node) -> bool:
	if n is CanvasItem:
		return (n as CanvasItem).is_visible_in_tree()
	if n is CanvasLayer:
		return (n as CanvasLayer).visible
	return true
