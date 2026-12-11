class_name StatusData
extends Resource
## One status effect type (burn, poison, bleed, freeze, stun). Content = .tres files in data/statuses/.
## DamageInfo.statuses / Hitbox.statuses hold entries of either form:
##   StatusData                          (1 stack)
##   {"status": StatusData, "stacks": 2} (explicit stacks, default 1)

@export var id: StringName = &""
@export var display_name := ""
## G3: icon (16x16) for the HUD. Lookup with fallback: Icons.get_icon("statuses", id).
@export var icon: Texture2D
## Seconds until it wears off (refreshed on every re-application).
@export var duration := 3.0
## Seconds between damage ticks (0 = no damage over time).
@export var tick_interval := 0.5
## Damage per tick PER STACK.
@export var damage_per_tick := 2
@export var max_stacks := 1
## Move speed lost per stack (0.2 = -20% per stack).
@export_range(0.0, 1.0) var slow_factor := 0.0
## Stack count that triggers a full freeze (0 = off). The freeze lasts `freeze_duration`.
@export var freeze_at_stacks := 0
@export var freeze_duration := 1.5
## true = the owner cannot act or move while it lasts.
@export var stuns := false
## true = only ticks while the owner is moving (bleed).
@export var tick_only_when_moving := false
## Color of the owner's sprite and of the small damage numbers.
@export var tint := Color.WHITE
## Looping particle scene shown while active (placeholder, replace freely).
@export var effect_scene: PackedScene


## Normalizes a DamageInfo.statuses entry to {"status": StatusData, "stacks": int} or {} if invalid.
static func parse_entry(entry: Variant) -> Dictionary:
	if entry is StatusData:
		return {"status": entry, "stacks": 1}
	if entry is Dictionary and entry.get("status") is StatusData:
		return {"status": entry["status"], "stacks": maxi(int(entry.get("stacks", 1)), 1)}
	return {}
