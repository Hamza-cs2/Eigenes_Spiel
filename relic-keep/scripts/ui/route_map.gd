class_name RouteMap
extends Control
## U8: route overview tab of the map screen. One column per act of the current loop; each column
## lists the regions entered (from GameState.route_log) and the exit doors offered there, with the
## chosen door highlighted. Hard regions get a red frame + skull. Rebuilt by refresh().

const ACTS_SHOWN := 3
const ICON_SIZE := Vector2(12, 12)
const COLOR_CURRENT := Color(1, 0.85, 0.3)
const COLOR_NORMAL := Color(0.9, 0.9, 0.95)
const COLOR_DIM := Color(0.5, 0.5, 0.6)
const COLOR_HARD := Color(1, 0.35, 0.3)
const COLOR_CHOSEN := Color(0.6, 1, 0.6)
const SKULL := "☠"

@onready var columns: HBoxContainer = $Columns
@onready var loop_label: Label = $LoopLabel


## Rebuilds the columns from GameState.route_log (only entries of the current loop).
func refresh() -> void:
	for c in columns.get_children():
		columns.remove_child(c)
		c.queue_free()
	var entries: Array[Dictionary] = []
	for e in GameState.route_log:
		if int(e.get("loop", 0)) == GameState.loop:
			entries.append(e)
	loop_label.visible = GameState.loop > 0
	loop_label.text = tr("MAP_ROUTE_LOOP") % GameState.loop
	for act in range(1, ACTS_SHOWN + 1):
		columns.add_child(_build_act(act, entries))


func _build_act(act: int, entries: Array[Dictionary]) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = "Act%d" % act
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var header := _label(tr("MAP_ROUTE_ACT") % act, 11, COLOR_CURRENT if act == GameState.act else COLOR_NORMAL)
	header.name = "Header"
	col.add_child(header)
	var any := false
	for idx in entries.size():
		var e: Dictionary = entries[idx]
		if int(e.get("act", 0)) != act:
			continue
		any = true
		# The door taken out of this level = region of the next entry (if any).
		var chosen: String = entries[idx + 1]["region"] if idx + 1 < entries.size() else ""
		col.add_child(_build_entry(e, idx == entries.size() - 1))
		col.add_child(_build_doors(e.get("doors", []), chosen))
	if not any:
		var unknown := _label(tr("MAP_ROUTE_UNKNOWN"), 9, COLOR_DIM)
		unknown.name = "Unknown"
		col.add_child(unknown)
	return col


func _build_entry(e: Dictionary, is_current: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Entry_" + String(e["region"])
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	var hard := bool(e.get("hard", false))
	row.add_child(region_icon(String(e["region"]), hard))
	var text := region_name(String(e["region"]))
	if hard:
		text = SKULL + " " + text
	if is_current:
		text += "  " + tr("MAP_ROUTE_HERE")
	var color := COLOR_CURRENT if is_current else (COLOR_HARD if hard else COLOR_NORMAL)
	var lbl := _fit_label(text, 9, color, text)
	lbl.name = "Name"
	row.add_child(lbl)
	return row


## FIX4: one door per line (a ~190 px act column can't fit 2-3 names side by side); long names
## end in "…" and show the full name as tooltip.
func _build_doors(doors: Array, chosen: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Doors"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	if doors.is_empty():
		return box
	box.add_child(_label("  " + tr("MAP_ROUTE_DOORS"), 7, COLOR_DIM))
	for id in doors:
		var rd := RegionData.by_id(String(id))
		var hard := rd != null and rd.is_hard
		var text := (SKULL + " " if hard else "") + region_name(String(id))
		var color := COLOR_CHOSEN if id == chosen else (COLOR_HARD.darkened(0.3) if hard else COLOR_DIM)
		var lbl := _fit_label(("    > " + text) if id == chosen else ("      " + text), 7, color, text)
		lbl.name = "Door_" + String(id)
		lbl.set_meta("chosen", id == chosen)
		lbl.set_meta("hard", hard)
		box.add_child(lbl)
	return box


## Region icon on the route map. PLACEHOLDER: colored square per region (red frame if hard).
## Swap this one function for real icons (e.g. a TextureRect with RegionData.icon).
func region_icon(region_id: String, hard: bool) -> Control:
	var frame := ColorRect.new()
	frame.name = "Icon"
	frame.custom_minimum_size = ICON_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.color = COLOR_HARD if hard else Color(0.15, 0.15, 0.2)
	var tex: Texture2D = Icons.get_icon("regions", region_id)
	if tex != null:
		var img := TextureRect.new()
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.texture = tex
		img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.position = Vector2(2, 2)
		img.size = ICON_SIZE - Vector2(4, 4)
		frame.add_child(img)
		return frame
	var fill := ColorRect.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.position = Vector2(2, 2)
	fill.size = ICON_SIZE - Vector2(4, 4)
	fill.color = placeholder_color(region_id)
	frame.add_child(fill)
	return frame


static func placeholder_color(region_id: String) -> Color:
	return Color.from_hsv(float(absi(region_id.hash()) % 360) / 360.0, 0.6, 0.9)


static func region_name(region_id: String) -> String:
	var rd := RegionData.by_id(region_id)
	return TranslationServer.translate(rd.name_key) if rd else region_id


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.clip_text = true
	return l


## FIX4: label that fills the column width, ends in "…" when too long and shows `full` as tooltip.
func _fit_label(text: String, font_size: int, color: Color, full: String) -> Label:
	var l := _label(text, font_size, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text = full
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l
