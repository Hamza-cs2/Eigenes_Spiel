extends Control
## Shown after death. Everything from the run is gone (permadeath).

signal new_run_pressed
signal menu_pressed

@onready var stats_label: Label = %StatsLabel
@onready var new_run_button: Button = %NewRunButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	var r := GameState.last_run
	stats_label.text = tr("GO_STATS") % [
		r.get("depth", 0), tr("GO_NEW_BEST") if r.get("new_best", false) else "",
		r.get("kills", 0),
		r.get("defenses_won", 0), r.get("defenses_lost", 0), r.get("items", 0)]
	stats_label.text += "\n" + tr("GO_SHARDS") % [r.get("shards", 0), r.get("shards_kept", 0)]
	new_run_button.pressed.connect(new_run_pressed.emit)
	menu_button.pressed.connect(menu_pressed.emit)
	MenuNav.link([new_run_button, menu_button])
	MenuInput.attach(self, $Box)
	new_run_button.grab_focus()
