class_name BossPresentation
extends Node
## B9: shared boss / mini boss presentation. One call from a boss arena (or any boss owner):
##   var p: BossPresentation = BOSS_PRESENTATION.instantiate(); add_child(p); p.play(boss, "boss")
## Does: music switch (Audio.music), name card (boss.name_key / boss.epithet_key, falls back to boss_title),
## short camera pan + zoom onto the boss (own temporary Camera2D, the player's camera is never modified),
## and on the boss's death: slow-mo (Engine.time_scale, always restored) + music back to the previous track.
## Player input is never locked, so nothing can get stuck. Frees itself after the death sequence.
##
## Node tree (boss_presentation.tscn):
## BossPresentation (Node) -> Card (CanvasLayer, layer 20) -> Root (Control, full rect)
##   -> Band (ColorRect) -> Name (Label), Title (Label), Line (Label, L3 intro line)
## L3: intro line = DialogPicker bark from data/text/dialog/intro_<name_key lowercased>.json (none if missing).

signal intro_finished
signal outro_finished

@export_group("Name card")
@export var card_fade := 0.35
@export var card_hold := 2.6
@export_group("Camera")
## Seconds to pan to the boss, stay, and pan back (real time).
@export var cam_in := 0.35
@export var cam_hold := 0.3
@export var cam_out := 0.3
## Zoom factor on top of the player camera's zoom while looking at the boss.
@export var cam_zoom := 1.35
## Look this far above the boss's feet.
@export var cam_look_offset := Vector2(0, -24)
@export_group("Death")
@export_range(0.05, 1.0) var slowmo_scale := 0.3
## Real seconds of slow motion after the boss dies.
@export var slowmo_time := 0.8
@export var music_fade := 1.0

var boss: Enemy
var previous_music := ""
var intro_running := false
var slowmo_active := false
var _cam: Camera2D
var _player_cam: Camera2D
var _card_tween: Tween
var _cam_tween: Tween

@onready var card: CanvasLayer = $Card
@onready var card_root: Control = $Card/Root
@onready var name_label: Label = $Card/Root/Band/Name
@onready var title_label: Label = $Card/Root/Band/Title
@onready var line_label: Label = $Card/Root/Band/Line


func _ready() -> void:
	card_root.modulate.a = 0.0
	card.visible = false


## Starts the presentation for `p_boss`. music_id: track to play ("" = keep the current music;
## the boss's own `music_id` export wins if set).
func play(p_boss: Enemy, music_id := "") -> void:
	boss = p_boss
	previous_music = Audio.current_music
	var mid := str(boss.get("music_id")) if boss.get("music_id") else ""
	if mid == "":
		mid = music_id
	if mid != "":
		Audio.music(mid)
	if not boss.died.is_connected(_on_boss_died):
		boss.died.connect(_on_boss_died)
	intro_running = true
	_show_card()
	if not _camera_intro():
		_end_intro()


## Text for the card: [name, title].
static func card_text(b: Node) -> PackedStringArray:
	var key := str(b.get("name_key")) if b.get("name_key") else ""
	var nm := b.tr(key) if key != "" else str(b.get("boss_title")) if b.get("boss_title") else ""
	var ekey := str(b.get("epithet_key")) if b.get("epithet_key") else ""
	return PackedStringArray([nm, b.tr(ekey) if ekey != "" else ""])


## L3: bark file id of a boss's intro line ("" if it has no name_key).
static func intro_id(b: Node) -> String:
	var key := str(b.get("name_key")) if b.get("name_key") else ""
	return "intro_" + key.to_lower() if key != "" else ""


## L3: picks the intro line key for this boss (conditions: first meeting, deaths, loop...).
static func intro_line_key(b: Node) -> String:
	return DialogPicker.pick_bark(intro_id(b))


func _show_card() -> void:
	var t := card_text(boss)
	name_label.text = t[0]
	title_label.text = t[1]
	title_label.visible = t[1] != ""
	var lk := intro_line_key(boss)
	line_label.text = tr(lk) if lk != "" else ""
	line_label.visible = lk != ""
	card.visible = true
	if _card_tween:
		_card_tween.kill()
	card_root.modulate.a = 0.0
	_card_tween = create_tween().set_ignore_time_scale(true)
	_card_tween.tween_property(card_root, "modulate:a", 1.0, card_fade)
	_card_tween.tween_interval(card_hold)
	_card_tween.tween_property(card_root, "modulate:a", 0.0, card_fade)
	_card_tween.tween_callback(func() -> void: card.visible = false)


## Pan + zoom onto the boss and back in one tween (no coroutine: nothing dangles if this node is freed).
## Returns false if there is no player camera.
func _camera_intro() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_player_cam = player.get_node_or_null("Camera2D") as Camera2D if player else null
	if _player_cam == null or not is_instance_valid(boss):
		return false
	_cam = Camera2D.new()
	_cam.top_level = true
	_cam.limit_left = _player_cam.limit_left
	_cam.limit_top = _player_cam.limit_top
	_cam.limit_right = _player_cam.limit_right
	_cam.limit_bottom = _player_cam.limit_bottom
	_cam.zoom = _player_cam.zoom
	add_child(_cam)
	_cam.global_position = _player_cam.get_screen_center_position()
	_cam.make_current()
	var look := boss.global_position + cam_look_offset
	_cam_tween = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE)
	_cam_tween.tween_property(_cam, "global_position", look, cam_in)
	_cam_tween.parallel().tween_property(_cam, "zoom", _player_cam.zoom * cam_zoom, cam_in)
	_cam_tween.tween_interval(cam_hold)
	_cam_tween.tween_method(_pan_back, 0.0, 1.0, cam_out).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_callback(_end_intro)
	return true


## Back to wherever the player camera is now (the player may have moved).
func _pan_back(t: float) -> void:
	if not is_instance_valid(_cam) or not is_instance_valid(_player_cam):
		return
	if not _cam.has_meta("from"):
		_cam.set_meta("from", [_cam.global_position, _cam.zoom])
	var from: Array = _cam.get_meta("from")
	_cam.global_position = (from[0] as Vector2).lerp(_player_cam.get_screen_center_position(), t)
	_cam.zoom = (from[1] as Vector2).lerp(_player_cam.zoom, t)


## Gives the view back to the player camera. Safe to call any number of times.
func _end_intro() -> void:
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	if is_instance_valid(_player_cam) and _player_cam.is_inside_tree():
		_player_cam.make_current()
	if is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	if intro_running:
		intro_running = false
		intro_finished.emit()


func _on_boss_died(_e: Enemy) -> void:
	_end_intro()
	if _card_tween:
		_card_tween.kill()
	card.visible = false
	if boss.get("presentation_slowmo") == false: # e.g. the Ash King runs its own death slow-mo
		_finish_outro()
		return
	slowmo_active = true
	Engine.time_scale = slowmo_scale
	get_tree().create_timer(slowmo_time, true, false, true).timeout.connect(_finish_outro) # real time


func _process(_delta: float) -> void:
	# Hit-stop elsewhere resets time_scale to 1.0 -> keep the slow-mo until it ends.
	if slowmo_active:
		Engine.time_scale = slowmo_scale


func _finish_outro() -> void:
	_restore_time()
	if previous_music != "":
		Audio.music(previous_music, music_fade)
	outro_finished.emit()
	queue_free()


func _restore_time() -> void:
	if slowmo_active:
		slowmo_active = false
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	_restore_time()
	_end_intro()
