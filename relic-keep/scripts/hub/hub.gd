class_name Hub
extends Node2D
## Camp between runs. Run portal starts a run (signal), hard portal needs MetaState flag.

signal run_requested(hard: bool)
## U7: the Tutorial portal was used.
signal tutorial_requested

const HARD_FLAG := &"hard_act1_unlocked"

@onready var player: Player = $Player
@onready var spawn: Marker2D = $PlayerSpawn
@onready var run_portal: Portal = $RunPortal
@onready var hard_portal: Portal = $HardPortal
@onready var tutorial_portal: Portal = $TutorialPortal


## Background color of the hub (levels set their own from RegionData).
@export var background := Color(0.07, 0.06, 0.1)
## R12: render-only tile look (R7 sheet layout; null = old flat logical tiles) and parallax background.
@export var tileset: TileSet
@export var background_scene: PackedScene


func _ready() -> void:
	Audio.music("hub")
	GameState.run_active = false
	RenderingServer.set_default_clear_color(background)
	RegionTiles.dress(self, $Tiles, tileset, background_scene)
	player.teleport(spawn.global_position, Rect2(0, 0, 640, 224))
	run_portal.activated.connect(func() -> void: run_requested.emit(false))
	hard_portal.locked = not MetaState.get_flag(HARD_FLAG)
	hard_portal.activated.connect(func() -> void: run_requested.emit(true))
	tutorial_portal.activated.connect(func() -> void: tutorial_requested.emit())
