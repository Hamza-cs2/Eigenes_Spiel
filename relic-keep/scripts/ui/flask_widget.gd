extends Label
## HUD widget: "Flask 2/2", greyed out when empty or disabled.

const GREY := Color(0.5, 0.5, 0.5)


func _ready() -> void:
	GameState.flask_changed.connect(_update)
	_update(GameState.flask_charges, GameState.flask_charges_max())


func _update(charges: int, max_charges: int) -> void:
	text = tr("HUD_FLASK") % [charges, max_charges]
	modulate = GREY if charges <= 0 or GameState.flask_disabled else Color.WHITE
