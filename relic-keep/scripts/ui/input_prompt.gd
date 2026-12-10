class_name InputPrompt
extends HBoxContainer
## Shows the key/button bound to `action` for the last used device, e.g. "Press [E] to talk".

const PAD_BUTTONS: Dictionary = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad Up", JOY_BUTTON_DPAD_DOWN: "D-pad Down",
	JOY_BUTTON_DPAD_LEFT: "D-pad Left", JOY_BUTTON_DPAD_RIGHT: "D-pad Right",
}
const MOUSE_BUTTONS: Dictionary = {
	MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB",
}

@export var action: StringName = &"interact":
	set(v):
		action = v
		_refresh()
@export var text_before: String = "":
	set(v):
		text_before = v
		_refresh()
@export var text_after: String = "":
	set(v):
		text_after = v
		_refresh()
## Future glyphs: label text (e.g. "E", "A") -> Texture2D (pow2 size). Missing entries fall back to text.
@export var glyphs: Dictionary = {}

@onready var _device: InputDevice = $InputDevice
@onready var _before: Label = $Before
@onready var _glyph: TextureRect = $Glyph
@onready var _key: Label = $Key
@onready var _after: Label = $After


func _ready() -> void:
	add_to_group(&"input_prompts") # U2: Keybinds.refresh_prompts() after a rebind
	_device.device_changed.connect(func(_g: bool) -> void: _refresh())
	_refresh()


## Current label for the action ("" if nothing bound for the active device).
func get_key_text() -> String:
	return label_for(action, InputDevice.gamepad)


static func label_for(act: StringName, use_gamepad: bool) -> String:
	if not InputMap.has_action(act):
		return ""
	for ev: InputEvent in InputMap.action_get_events(act):
		if use_gamepad:
			if ev is InputEventJoypadButton:
				var b: int = (ev as InputEventJoypadButton).button_index
				return PAD_BUTTONS.get(b, "Btn %d" % b)
			if ev is InputEventJoypadMotion:
				return _axis_label(ev as InputEventJoypadMotion)
		else:
			if ev is InputEventKey:
				var k: InputEventKey = ev
				return OS.get_keycode_string(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
			if ev is InputEventMouseButton:
				var m: int = (ev as InputEventMouseButton).button_index
				return MOUSE_BUTTONS.get(m, "Mouse %d" % m)
	return ""


static func _axis_label(ev: InputEventJoypadMotion) -> String:
	var side: String = "L" if ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] else "R"
	match ev.axis:
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
	return side + " Stick"


## Re-reads the binding (called by Keybinds after rebinding).
func refresh() -> void:
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	var t: String = get_key_text()
	_before.text = text_before
	_before.visible = text_before != ""
	_after.text = text_after
	_after.visible = text_after != ""
	var tex: Texture2D = glyphs.get(t) as Texture2D
	_glyph.texture = tex
	_glyph.visible = tex != null
	_key.text = "[%s]" % t if t != "" else ""
	_key.visible = tex == null and t != ""
