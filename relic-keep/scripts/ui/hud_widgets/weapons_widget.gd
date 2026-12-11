extends VBoxContainer
## S1 HUD widget: names of the equipped main-hand / off-hand weapon, plus a "Picked up: <weapon>"
## toast (HUD group "hud") whenever GameState.equip_weapon() equips something.

@onready var main_label: Label = $Main
@onready var off_label: Label = $Off

var _main: WeaponData
var _off: WeaponData


func _ready() -> void:
	GameState.weapon_equipped.connect(_on_weapon_equipped)
	refresh()


func _process(_delta: float) -> void:
	if GameState.main_hand != _main or GameState.off_hand != _off:
		refresh()


func refresh() -> void:
	_main = GameState.main_hand
	_off = GameState.off_hand
	main_label.visible = _main != null
	off_label.visible = _off != null
	if _main:
		main_label.text = tr("S1_HUD_MAIN") % tr(_main.weapon_name)
		main_label.modulate = EquipmentPickup.rarity_color(_main)
	if _off:
		off_label.text = tr("S1_HUD_OFF") % tr(_off.weapon_name)
		off_label.modulate = EquipmentPickup.rarity_color(_off)


func _on_weapon_equipped(w: WeaponData) -> void:
	var hud: Node = get_parent()
	while hud and not hud.has_method("show_toast"):
		hud = hud.get_parent()
	if hud == null:
		hud = get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast(tr("S1_PICKED_UP") % tr(w.weapon_name), 2.0)
