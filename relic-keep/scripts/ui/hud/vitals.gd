class_name HudVitals
extends Control
## HUD v2 (U4): portrait + red HP bar + blue MP bar. Follows GameState signals.

@onready var hp_bar: ProgressBar = %HPBar
@onready var hp_label: Label = %HPLabel
@onready var mp_bar: ProgressBar = %MPBar


func _ready() -> void:
	GameState.hp_changed.connect(_on_hp)
	GameState.mp_changed.connect(_on_mp)
	_on_hp(GameState.hp, GameState.get_max_hp())
	_on_mp(GameState.mp, GameState.get_max_mp())


func _on_hp(hp: int, max_hp: int) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_label.text = "%d/%d" % [hp, max_hp]


func _on_mp(mp: float, max_mp: float) -> void:
	mp_bar.max_value = max_mp
	mp_bar.value = mp
