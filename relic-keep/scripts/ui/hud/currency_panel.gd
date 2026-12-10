class_name HudCurrencyPanel
extends Control
## Top-right framed panel: coins, shards, keys + "Act X · Region" line.

@onready var coins: HudCurrencyEntry = %Coins
@onready var shards: HudCurrencyEntry = %Shards
@onready var keys: HudCurrencyEntry = %Keys
@onready var info: Label = %Info

var _region := ""


func _ready() -> void:
	GameState.coins_changed.connect(coins.set_value)
	GameState.shards_changed.connect(shards.set_value)
	GameState.keys_changed.connect(keys.set_value)
	coins.set_value(GameState.coins)
	shards.set_value(GameState.run_shards)
	keys.set_value(GameState.keys)


func set_region(text: String) -> void:
	_region = text
	refresh()


func refresh() -> void:
	var line := tr("HUD_ACT_LOOP") % [GameState.act, GameState.loop] if GameState.loop > 0 else tr("HUD_ACT") % GameState.act
	info.text = line + " · " + _region
