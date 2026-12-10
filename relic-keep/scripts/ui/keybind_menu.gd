class_name KeybindMenu
extends Control
## U2: keybind remapping (opened from SettingsMenu > Controls). W/S rows, A/D keyboard/gamepad column,
## E = "press a key…" capture, Esc/Q cancels the capture, Q/Esc (outside capture) = back.
## Logic lives in Keybinds (static); this is only the UI.

signal closed

const ROW_SCENE := preload("res://scenes/ui/keybind_row.tscn")
## Gamepad triggers count as pressed past this value while capturing.
@export var trigger_threshold: float = 0.6

@onready var rows_box: VBoxContainer = %Rows
@onready var status_label: Label = %Status
@onready var reset_button: Button = %ResetButton
@onready var back_button: Button = %BackButton
@onready var scroll: ScrollContainer = %Scroll

var rows: Array[KeybindRow] = []
## Action waiting for input (&"" = not capturing) and whether a gamepad input is expected.
var capture_action: StringName = &""
var capture_pad := false


func _ready() -> void:
	for a in Keybinds.ACTIONS:
		var r: KeybindRow = ROW_SCENE.instantiate()
		rows_box.add_child(r)
		r.setup(a)
		r.rebind_requested.connect(start_capture)
		rows.append(r)
	reset_button.pressed.connect(_on_reset)
	back_button.pressed.connect(close)
	var pads: Array = []
	var keys: Array = []
	for r in rows:
		pads.append(r.pad_button)
		keys.append(r.key_button)
		MenuNav.link([r.key_button, r.pad_button], false)
	MenuNav.link(pads + [reset_button, back_button])
	MenuNav.link(keys + [reset_button, back_button])
	MenuInput.attach(self, self, close, func() -> bool: return capture_action == &"")


func open() -> void:
	show()
	cancel_capture()
	status_label.text = ""
	refresh()
	if rows.size() > 0:
		rows[0].key_button.grab_focus()


func close() -> void:
	cancel_capture()
	hide()
	closed.emit()


func refresh() -> void:
	for r in rows:
		r.refresh((1 if capture_pad else 0) if r.action == capture_action else -1)


func start_capture(action: StringName, pad: bool) -> void:
	capture_action = action
	capture_pad = pad
	status_label.text = tr("S_KB_PRESS_PAD" if pad else "S_KB_PRESS_KEY")
	refresh()


func cancel_capture() -> void:
	if capture_action == &"":
		return
	capture_action = &""
	status_label.text = ""
	refresh()


func _input(event: InputEvent) -> void:
	if capture_action == &"" or not is_visible_in_tree():
		return
	get_viewport().set_input_as_handled() # the capture owns every input
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	# Esc / Q (keyboard ui_cancel) cancel; pad B cancels only a keyboard capture.
	var cancel := event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")
	if cancel and (event is InputEventKey or not capture_pad):
		cancel_capture()
		return
	if not _accepts(event):
		return
	var act := capture_action
	capture_action = &""
	var swapped := Keybinds.rebind(act, event)
	if swapped != &"":
		var label := InputPrompt.label_for(swapped, capture_pad)
		status_label.text = tr("S_KB_SWAPPED") % [tr("S_ACT_" + String(swapped).to_upper()), label]
	else:
		status_label.text = ""
	refresh()


func _accepts(event: InputEvent) -> bool:
	if not event.is_pressed():
		return false
	if capture_pad:
		if event is InputEventJoypadButton:
			return true
		if event is InputEventJoypadMotion:
			var m := event as InputEventJoypadMotion
			return m.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and m.axis_value >= trigger_threshold
		return false
	return event is InputEventKey


func _on_reset() -> void:
	cancel_capture()
	Keybinds.reset_to_defaults()
	status_label.text = tr("S_KB_RESET_DONE")
	refresh()
