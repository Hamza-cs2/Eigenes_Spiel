extends HBoxContainer
## HUD widget (K6): MP bar, flashes red when a skill is denied for lack of MP.

@onready var bar: ProgressBar = $Bar
@onready var label: Label = $Label
var _tween: Tween


func _ready() -> void:
	GameState.mp_changed.connect(_on_mp)
	GameState.mp_denied.connect(_on_denied)
	_on_mp(GameState.mp, GameState.get_max_mp())


func _on_mp(mp: float, max_mp: float) -> void:
	bar.max_value = max_mp
	bar.value = mp
	label.text = "MP %d/%d" % [int(mp), int(max_mp)]


func _on_denied() -> void:
	if _tween:
		_tween.kill()
	modulate = Color(1, 0.3, 0.3)
	_tween = create_tween()
	_tween.tween_property(self, "modulate", Color.WHITE, 0.4)
