class_name Tutorial
extends Node2D
## Hand-built tutorial (5 rooms in one TileMapLayer). Started from the hub portal or on the very first Play.
## Gives a clean tutorial loadout (starter sword + wooden shield + fire bomb). On exit/skip it sets the
## MetaState flag and resets the run state, so nothing from here leaks into the next real run.

## completed = reached the exit portal (false = skipped / left via pause menu).
signal finished(completed: bool)

const FLAG := &"tutorial_done"

@export var offhand_id := "wooden_shield"
@export var skill_id := "fire_bomb"
## Room 4: HP is set to this fraction on entering, so the flask can be tried.
@export_range(0.1, 1.0) var refill_hp_pct := 0.5
@export var background := Color(0.07, 0.06, 0.1)
## R12: render-only tile look (R7 sheet layout; null = old flat logical tiles) and parallax background.
@export var tileset: TileSet
@export var background_scene: PackedScene
@export var music_id := "hub"

var _done := false
var _in_refill := false

@onready var player: Player = $Player
@onready var spawn: Marker2D = $PlayerSpawn
@onready var tiles: TileMapLayer = $Tiles
@onready var skip_portal: Portal = $SkipPortal
@onready var exit_portal: Portal = $ExitPortal
@onready var refill_zone: Area2D = $RefillZone
@onready var pause_menu: CanvasLayer = $PauseMenu


func _ready() -> void:
	Audio.music(music_id)
	RenderingServer.set_default_clear_color(background)
	RegionTiles.dress(self, tiles, tileset, background_scene)
	_setup_state()
	GameState.effects_root = self
	player.teleport(spawn.global_position, bounds())
	skip_portal.activated.connect(func() -> void: finish(false))
	exit_portal.activated.connect(func() -> void: finish(true))
	pause_menu.abandon_requested.connect(func() -> void: finish(false))
	for pit in $PitResets.get_children():
		var area := pit as Area2D
		var respawn := area.get_node("Respawn") as Marker2D
		area.body_entered.connect(func(b: Node2D) -> void:
			if b is Player:
				(b as Player).teleport(respawn.global_position, bounds()))
	refill_zone.body_entered.connect(func(b: Node2D) -> void:
		if b is Player:
			_in_refill = true
			_refill(true))
	refill_zone.body_exited.connect(func(b: Node2D) -> void: if b is Player: _in_refill = false)


## World rect of the whole tutorial (camera limits).
func bounds() -> Rect2:
	var r := tiles.get_used_rect()
	var ts := tiles.tile_set.tile_size
	return Rect2(Vector2(r.position * ts), Vector2(r.size * ts))


func _process(_delta: float) -> void:
	if _in_refill:
		_refill(false)


## Fresh run state + tutorial loadout. run_active stays true while here (MP regen etc.).
func _setup_state() -> void:
	GameState.start_new_run()
	GameState.items.clear()
	GameState.backpack = null
	GameState.coins = 0
	GameState.coins_changed.emit(0)
	GameState.items_changed.emit()
	var shield := ItemDB.weapon_by_id(offhand_id)
	if shield:
		GameState.equip_weapon(shield)
	var bomb := ItemDB.skill_by_id(skill_id)
	if bomb:
		GameState.equip_skill(0, bomb)
	GameState.hp = GameState.get_max_hp()
	GameState.hp_changed.emit(GameState.hp, GameState.get_max_hp())


## Room 4: keeps MP + flask topped up; on entering also lowers HP so the flask can be used.
func _refill(entering: bool) -> void:
	if GameState.mp < GameState.get_max_mp():
		GameState.set_mp(GameState.get_max_mp())
	if GameState.flask_charges < GameState.flask_charges_max():
		GameState.refill_flask()
	if entering:
		var target := int(GameState.get_max_hp() * refill_hp_pct)
		if GameState.hp > target:
			GameState.hp = target
			GameState.hp_changed.emit(GameState.hp, GameState.get_max_hp())


## Ends the tutorial (exit portal = completed, skip portal / pause = not). Sets the flag either way,
## then wipes the tutorial loadout so the hub and the next run start clean.
func finish(completed: bool) -> void:
	if _done:
		return
	_done = true
	MetaState.set_flag(FLAG, true)
	GameState.start_new_run()
	GameState.run_active = false
	finished.emit(completed)
