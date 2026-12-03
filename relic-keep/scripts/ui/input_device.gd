class_name InputDevice
extends Node
## Tracks the last used input device (keyboard/mouse vs gamepad). Own one per consumer; state is shared (static).
signal device_changed(is_gamepad: bool)

static var gamepad: bool = false

@export var axis_threshold: float = 0.5


func _input(event: InputEvent) -> void:
	var now: bool = gamepad
	if event is InputEventJoypadButton:
		now = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) >= axis_threshold:
			now = true
	elif event is InputEventKey or event is InputEventMouseButton:
		now = false
	if now != gamepad:
		gamepad = now
	if now != _last:
		_last = now
		device_changed.emit(now)


var _last: bool = gamepad
