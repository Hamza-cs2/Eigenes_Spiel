class_name ItemPickup
extends Area2D
## A relic lying in the world. Stand on it and:
##  - TAP "interact" (E): take it. If all relic slots + backpack are full, the swap menu opens
##    (inventory_screen.gd) so you can pick which relic gets replaced - the old one drops here.
##  - HOLD "interact" for SELL_HOLD_TIME: sell it for coins (GameState.sell_value). A ring fills up.
## Area2D: layer 6 (Pickups), mask 2 (Player).

## Seconds you have to hold E to sell.
const SELL_HOLD_TIME := 0.7
## Letting go of E before this counts as a tap (take). Between this and SELL_HOLD_TIME = cancel.
const TAP_TIME := 0.25
const RING_RADIUS := 13.0

@export var item: ItemData

var _player_inside := false
var _time := 0.0
## How long E has been held (-1 = not holding / press didn't start on this pickup).
var _hold := -1.0
var _taken := false
## E state last frame (we detect press/release ourselves, so walking in while holding E does nothing).
var _was_pressed := false

@onready var icon: Sprite2D = $Icon
@onready var glow: Sprite2D = $Glow
@onready var prompt: Label = $Prompt
@onready var sell_ring: Node2D = $SellRing


func _ready() -> void:
	body_entered.connect(func(b: Node2D) -> void: if b is Player: _set_inside(true))
	body_exited.connect(func(b: Node2D) -> void: if b is Player: _set_inside(false))
	set_item(item)
	sell_ring.draw.connect(_draw_ring)
	prompt.visible = false
	# Pop-in
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shows a (new) relic on this pickup. Also used by the swap menu to leave the old relic here.
func set_item(new_item: ItemData) -> void:
	item = new_item
	if item == null or not is_node_ready():
		return
	icon.modulate = item.rarity_color()
	glow.modulate = Color(item.rarity_color(), 0.35)
	_update_prompt()


func _update_prompt() -> void:
	prompt.text = "%s (%s)\n%s\n[E] Take   [Hold E] Sell +%d" % [
			item.item_name, item.rarity_name(), item.description, GameState.sell_value(item)]


func _set_inside(value: bool) -> void:
	_player_inside = value
	prompt.visible = value
	if not value:
		_hold = -1.0
		sell_ring.queue_redraw()
	else:
		_update_prompt()


func _process(delta: float) -> void:
	_time += delta
	icon.position.y = -12.0 + sin(_time * 3.0) * 2.0
	glow.rotation += delta
	var pressed := Input.is_action_pressed("interact")
	var just_pressed := pressed and not _was_pressed
	_was_pressed = pressed
	if not _player_inside or _taken or item == null:
		return
	if just_pressed:
		_hold = 0.0
	elif _hold >= 0.0 and pressed:
		_hold += delta
		if _hold >= SELL_HOLD_TIME:
			_hold = -1.0
			sell()
		sell_ring.queue_redraw()
	elif _hold >= 0.0:
		# Released
		var tapped := _hold < TAP_TIME
		_hold = -1.0
		sell_ring.queue_redraw()
		if tapped:
			take()


## Equip / backpack it. Full -> opens the swap menu. Returns true if it was taken right away.
func take() -> bool:
	if _taken:
		return false
	if GameState.add_item(item):
		_taken = true
		Effects.spawn(Effects.PICKUP_SPARKLE, global_position + Vector2(0, -12), false, item.rarity_color())
		Audio.sfx("pickup", global_position)
		queue_free()
		return true
	var menu := get_tree().get_first_node_in_group("inventory_screen")
	if menu:
		menu.call_deferred("open_swap", self)
	else:
		prompt.text = "Relics + backpack full!\nPress Esc and drop one first."
	return false


## Converts the relic into coins (they burst out and fly to you).
func sell() -> int:
	if _taken:
		return 0
	_taken = true
	var value := GameState.sell_value(item)
	Audio.sfx("sell", global_position)
	Effects.spawn(Effects.GOLD_BURST, global_position + Vector2(0, -12))
	LootPickup.spawn_coins(get_parent(), position + Vector2(0, -14), value)
	GameState.spawn_damage_number(global_position + Vector2(0, -30), value, Color(1, 0.85, 0.3))
	queue_free()
	return value


## Drawn on the SellRing child (z_index 10, so it's in front of the player).
func _draw_ring() -> void:
	if _hold < TAP_TIME:
		return
	var t := clampf((_hold - TAP_TIME) / (SELL_HOLD_TIME - TAP_TIME), 0.0, 1.0)
	sell_ring.draw_arc(Vector2.ZERO, RING_RADIUS, 0.0, TAU, 24, Color(0, 0, 0, 0.6), 3.0)
	sell_ring.draw_arc(Vector2.ZERO, RING_RADIUS, -PI / 2.0, -PI / 2.0 + TAU * t, 24, Color(1, 0.85, 0.3), 2.0)
