class_name Hub
extends Node2D
## Camp between runs. Run portal starts a run (signal), hard portal needs MetaState flag.

signal run_requested(hard: bool)

const HARD_FLAG := &"hard_act1_unlocked"

@onready var player: Player = $Player
@onready var spawn: Marker2D = $PlayerSpawn
@onready var run_portal: Portal = $RunPortal
@onready var hard_portal: Portal = $HardPortal


func _ready() -> void:
	GameState.run_active = false
	player.teleport(spawn.global_position, Rect2(0, 0, 640, 224))
	run_portal.activated.connect(func() -> void: run_requested.emit(false))
	hard_portal.locked = not MetaState.get_flag(HARD_FLAG)
	hard_portal.activated.connect(func() -> void: run_requested.emit(true))
