class_name Keybinds
extends RefCounted
## U2: remappable gameplay actions. Each action has one "primary" keyboard key and one primary gamepad
## input (the ones InputPrompt shows); rebinding replaces that event. Defaults come from project.godot
## (ProjectSettings "input/<action>"), so menu actions (ui_accept/ui_cancel/ui_*) are never touched.
## Saved in MetaState.settings["keybinds"] = {action: [event descriptors]} for actions that differ
## from the defaults. Descriptors: {"t":"key","c":physical_keycode} | {"t":"mouse","c":button}
## | {"t":"pad","c":button} | {"t":"axis","a":axis,"v":±1.0}.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_down", &"jump", &"dash", &"attack",
	&"heavy_attack", &"offhand", &"skill_1", &"skill_2", &"flask", &"interact", &"inventory", &"map", &"pause"]
const SETTINGS_KEY := "keybinds"
## Group every InputPrompt joins; refreshed after any rebind.
const PROMPT_GROUP := &"input_prompts"


static func is_kb(ev: InputEvent) -> bool:
	return ev is InputEventKey or ev is InputEventMouseButton


static func is_pad(ev: InputEvent) -> bool:
	return ev is InputEventJoypadButton or ev is InputEventJoypadMotion


## Default events of `action` from project.godot (fresh copies).
static func default_events(action: StringName) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	var d: Variant = ProjectSettings.get_setting("input/" + String(action))
	if d is Dictionary:
		for ev: InputEvent in (d as Dictionary).get("events", []):
			out.append(ev.duplicate())
	return out


## Index of the primary keyboard (pad=false) or gamepad (pad=true) event in the action's InputMap list.
static func primary_index(action: StringName, pad: bool) -> int:
	var evs := InputMap.action_get_events(action)
	for i in evs.size():
		if (is_pad(evs[i]) if pad else is_kb(evs[i])):
			return i
	return -1


static func primary_event(action: StringName, pad: bool) -> InputEvent:
	var i := primary_index(action, pad)
	return InputMap.action_get_events(action)[i] if i >= 0 else null


## Same physical input? (keys by physical keycode, pad buttons by index, axes by axis + sign).
static func same(a: InputEvent, b: InputEvent) -> bool:
	if a == null or b == null:
		return false
	if a is InputEventKey and b is InputEventKey:
		return key_code(a) == key_code(b)
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return a.button_index == b.button_index
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return a.button_index == b.button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return a.axis == b.axis and signf(a.axis_value) == signf(b.axis_value)
	return false


static func key_code(k: InputEventKey) -> Key:
	return k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode


## Clean bindable copy of a captured event (null if it can't be bound).
static func normalize(ev: InputEvent) -> InputEvent:
	if ev is InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = key_code(ev)
		return k
	if ev is InputEventMouseButton:
		var m := InputEventMouseButton.new()
		m.button_index = ev.button_index
		return m
	if ev is InputEventJoypadButton:
		var b := InputEventJoypadButton.new()
		b.button_index = ev.button_index
		return b
	if ev is InputEventJoypadMotion:
		var j := InputEventJoypadMotion.new()
		j.axis = ev.axis
		j.axis_value = 1.0 if ev.axis_value >= 0.0 else -1.0
		return j
	return null


## Rebinds the primary keyboard/pad input of `action` to `ev`. If another gameplay action used `ev`,
## it gets this action's old input (swap). Returns the swapped action ("" if none). Saves + refreshes.
static func rebind(action: StringName, ev: InputEvent, save := true) -> StringName:
	var new_ev := normalize(ev)
	if new_ev == null or not InputMap.has_action(action):
		return &""
	var pad := is_pad(new_ev)
	var old_ev := primary_event(action, pad)
	if same(old_ev, new_ev):
		return &""
	var swapped: StringName = &""
	for other in ACTIONS:
		if other == action or not InputMap.has_action(other):
			continue
		var evs := InputMap.action_get_events(other)
		for i in evs.size():
			if same(evs[i], new_ev):
				var list: Array[InputEvent] = evs.duplicate()
				if old_ev != null and not _has(list, old_ev):
					list[i] = old_ev.duplicate()
				else:
					list.remove_at(i)
				_set_events(other, list)
				swapped = other
				break
	var list: Array[InputEvent] = InputMap.action_get_events(action).duplicate()
	for i in range(list.size() - 1, -1, -1): # drop a secondary that already is the new input
		if same(list[i], new_ev):
			list.remove_at(i)
	var pi := -1
	for i in list.size():
		if (is_pad(list[i]) if pad else is_kb(list[i])):
			pi = i
			break
	if pi >= 0:
		list[pi] = new_ev
	else:
		list.append(new_ev)
	_set_events(action, list)
	if save:
		save_current()
	refresh_prompts()
	return swapped


## Restores all gameplay actions to project.godot defaults and clears the saved binds.
static func reset_to_defaults() -> void:
	for a in ACTIONS:
		if InputMap.has_action(a):
			_set_events(a, default_events(a))
	MetaState.set_setting(SETTINGS_KEY, {})
	refresh_prompts()


## Defaults + MetaState.settings["keybinds"] → InputMap (called by SettingsMenu.apply_saved).
static func apply_saved() -> void:
	var saved: Variant = MetaState.settings.get(SETTINGS_KEY, {})
	if not saved is Dictionary:
		saved = {}
	for a in ACTIONS:
		if not InputMap.has_action(a):
			continue
		var list := default_events(a)
		var entry: Variant = (saved as Dictionary).get(String(a))
		if entry is Array:
			var parsed: Array[InputEvent] = []
			for d: Variant in entry:
				var ev := from_dict(d)
				if ev:
					parsed.append(ev)
			list = parsed
		_set_events(a, list)
	refresh_prompts()


## Writes every action that differs from its default into MetaState (and saves).
static func save_current() -> void:
	var out: Dictionary = {}
	for a in ACTIONS:
		if not InputMap.has_action(a):
			continue
		var cur := _to_dicts(InputMap.action_get_events(a))
		if cur != _to_dicts(default_events(a)):
			out[String(a)] = cur
	MetaState.set_setting(SETTINGS_KEY, out)


static func refresh_prompts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.call_group(PROMPT_GROUP, &"refresh")


static func to_dict(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		return {"t": "key", "c": int(key_code(ev))}
	if ev is InputEventMouseButton:
		return {"t": "mouse", "c": int(ev.button_index)}
	if ev is InputEventJoypadButton:
		return {"t": "pad", "c": int(ev.button_index)}
	if ev is InputEventJoypadMotion:
		return {"t": "axis", "a": int(ev.axis), "v": 1.0 if ev.axis_value >= 0.0 else -1.0}
	return {}


static func from_dict(d: Variant) -> InputEvent:
	if not d is Dictionary:
		return null
	var c := int(d.get("c", 0))
	match str(d.get("t", "")):
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = c as Key
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = c as MouseButton
			return m
		"pad":
			var b := InputEventJoypadButton.new()
			b.button_index = c as JoyButton
			return b
		"axis":
			var j := InputEventJoypadMotion.new()
			j.axis = int(d.get("a", 0)) as JoyAxis
			j.axis_value = float(d.get("v", 1.0))
			return j
	return null


static func _to_dicts(evs: Array) -> Array:
	var out: Array = []
	for ev: InputEvent in evs:
		var d := to_dict(ev)
		if not d.is_empty():
			out.append(d)
	return out


static func _has(list: Array, ev: InputEvent) -> bool:
	for e: InputEvent in list:
		if same(e, ev):
			return true
	return false


static func _set_events(action: StringName, list: Array) -> void:
	InputMap.action_erase_events(action)
	for ev: InputEvent in list:
		InputMap.action_add_event(action, ev)
