extends CanvasLayer
## Pause menu that opens when you pick up a Scroll of Power: choose 1 of 3 upgrades.
## Lives in run.tscn (group "upgrade_choice"). process_mode = Always so it works while paused.

signal chosen(upgrade: UpgradeData)

const OPTIONS := 3
const RARITY_NAMES := ["UPG_COMMON", "UPG_RARE", "UPG_LEGENDARY"]
const RARITY_COLORS := [Color(0.85, 0.85, 0.85), Color(0.4, 0.65, 1.0), Color(1.0, 0.65, 0.2)]

@onready var options_box: HBoxContainer = %Options


func _ready() -> void:
	add_to_group("upgrade_choice")
	visible = false
	MenuInput.attach(self) # U9: focus recovery + "[E] Confirm" prompt; no back (you must pick one)


## Shows OPTIONS different random upgrades (weighted by rarity, GameState.roll_upgrade_options)
## and pauses the game.
func open() -> void:
	for c in options_box.get_children():
		options_box.remove_child(c)
		c.queue_free()
	var first: Button = null
	for up in GameState.roll_upgrade_options(OPTIONS):
		var b := Button.new()
		var rarity: int = up.rarity
		b.text = "%s
%s" % [tr(RARITY_NAMES[rarity]), up.description]
		var hp_bonus := GameState.scroll_hp_bonus()
		if hp_bonus > 0:
			b.text += "\n+%d max HP" % hp_bonus
		b.custom_minimum_size = Vector2(150, 70)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", RARITY_COLORS[rarity])
		b.add_theme_color_override("font_focus_color", RARITY_COLORS[rarity].lightened(0.4))
		b.add_theme_color_override("font_hover_color", RARITY_COLORS[rarity].lightened(0.4))
		b.pressed.connect(_pick.bind(up))
		options_box.add_child(b)
		if first == null:
			first = b
	visible = true
	get_tree().paused = true
	MenuNav.link(options_box.get_children(), false) # U9: A/D cycles the 3 cards
	first.grab_focus()


func _pick(up: UpgradeData) -> void:
	GameState.apply_scroll(up)
	visible = false
	get_tree().paused = false
	chosen.emit(up)
