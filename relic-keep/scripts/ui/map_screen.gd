extends CanvasLayer
## Full-screen map (M / Tab), Dead-Cells style: shows the rooms you've explored,
## where you are, the relic room, scrolls of power (purple diamonds) and the level exits with the
## region they lead to.
## U8: second tab "Route" (RouteMap scene): acts, visited regions, chosen doors. A / D switch tabs.

enum Tab { ROOMS, ROUTE }

const MAP_AREA := Rect2(16, 40, 608, 290)
const MAX_SCALE := 3.0

var level: Level
var _textures := {}
var _time := 0.0
var tab: Tab = Tab.ROOMS

@onready var view: Control = $View
@onready var title: Label = $Title
@onready var route: RouteMap = $Route
@onready var hint: Label = $Hint
@onready var tab_labels: Array[Label] = [$Tabs/Rooms, $Tabs/RouteTab]


func _ready() -> void:
	visible = false
	view.draw.connect(_draw_map)
	show_tab(Tab.ROOMS)
	MenuInput.attach(self, self, _toggle, Callable(), false) # U9: Q / B / Esc closes the map


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		_toggle()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("pause"):
		_toggle()
		get_viewport().set_input_as_handled()
	elif visible and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		show_tab(Tab.ROUTE if tab == Tab.ROOMS else Tab.ROOMS)
		get_viewport().set_input_as_handled()


## U8: switches between the room map and the route overview.
func show_tab(t: Tab) -> void:
	tab = t
	view.visible = t == Tab.ROOMS
	route.visible = t == Tab.ROUTE
	hint.text = "MAP_HINT" if t == Tab.ROOMS else "MAP_ROUTE_HINT"
	for i in tab_labels.size():
		tab_labels[i].modulate = Color(1, 0.85, 0.3) if i == t else Color(0.55, 0.55, 0.65)
	if t == Tab.ROUTE:
		route.refresh()


func _toggle() -> void:
	if not visible and get_tree().paused:
		return # pause menu is open
	visible = not visible
	get_tree().paused = visible
	if visible and level:
		title.text = tr("MAP_TITLE_LEVEL") % [level.region.name, level.level_index]
		view.queue_redraw()
	if visible and tab == Tab.ROUTE:
		route.refresh()


func _process(delta: float) -> void:
	if visible and tab == Tab.ROOMS:
		_time += delta
		view.queue_redraw()


func _draw_map() -> void:
	if level == null or not is_instance_valid(level):
		return
	var b := level.bounds
	var tiles_size := b.size / Level.TILE
	var scale := minf(minf(MAP_AREA.size.x / tiles_size.x, MAP_AREA.size.y / tiles_size.y), MAX_SCALE)
	var offset := MAP_AREA.position + (MAP_AREA.size - tiles_size * scale) / 2.0
	var to_map := func(world: Vector2) -> Vector2:
		return offset + (world - b.position) / Level.TILE * scale

	for room in level.rooms:
		if not room.visited:
			continue
		if not _textures.has(room):
			_textures[room] = ImageTexture.create_from_image(room.get_map_image())
		var rect := Rect2(to_map.call(room.position), Vector2(room.size_tiles) * scale)
		var tint := Color.WHITE
		match room.room_type:
			RoomTemplate.RoomType.DEFENSE:
				tint = Color(1.4, 0.6, 1.2)
			RoomTemplate.RoomType.SHOP:
				tint = Color(0.6, 1.5, 0.7)
			RoomTemplate.RoomType.MINIBOSS, RoomTemplate.RoomType.BOSS:
				tint = Color(1.6, 0.5, 0.5)
		if room.vault and is_instance_valid(room.gate):
			tint = Color(1.6, 1.3, 0.4)
		view.draw_texture_rect(_textures[room], rect, false, tint)

	var font := ThemeDB.fallback_font
	for ex in level.exit_markers:
		var room := _room_at(ex.position)
		if room == null or not room.visited:
			continue
		var p: Vector2 = to_map.call(ex.position)
		view.draw_rect(Rect2(p - Vector2(3, 6), Vector2(6, 6)), Color(1, 0.85, 0.2))
		var label_x := clampf(p.x - 40.0, MAP_AREA.position.x, MAP_AREA.end.x - 80.0)
		view.draw_string(font, Vector2(label_x, p.y - 9), ex.region, HORIZONTAL_ALIGNMENT_CENTER, 80, 8, Color(1, 0.9, 0.5))

	# Scrolls of power you haven't picked up yet (only in rooms you've seen).
	for scroll in get_tree().get_nodes_in_group("upgrade_scrolls"):
		var sroom := _room_at(scroll.global_position)
		if sroom == null or not sroom.visited:
			continue
		var sp: Vector2 = to_map.call(scroll.global_position + Vector2(0, -8))
		var pulse := 2.5 + sin(_time * 5.0) * 0.6
		view.draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -pulse), sp + Vector2(pulse, 0),
				sp + Vector2(0, pulse), sp + Vector2(-pulse, 0)]), Color(0.8, 0.5, 1))

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and fmod(_time, 0.6) < 0.4:
		var pp: Vector2 = to_map.call(player.global_position)
		view.draw_circle(pp + Vector2(0, -2), 2.5, Color(1, 0.3, 0.3))


func _room_at(pos: Vector2) -> RoomTemplate:
	for room in level.rooms:
		if room.get_rect_px().has_point(pos):
			return room
	return null
