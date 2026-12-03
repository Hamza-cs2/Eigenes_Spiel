extends Label
## HUD widget: shards found this run.


func _ready() -> void:
	GameState.shards_changed.connect(_update)
	_update(GameState.run_shards)


func _update(n: int) -> void:
	text = tr("HUD_SHARDS") % n
