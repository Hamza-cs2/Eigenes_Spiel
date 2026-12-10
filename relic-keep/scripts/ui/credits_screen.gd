class_name CreditsScreen
extends Control
## U6: credits overlay. Reads a plain text file (default data/text/credits.txt):
##   "# Heading"  -> heading line (passed through tr(), so a key works too)
##   "## comment" -> ignored
##   empty line   -> spacer
##   anything else -> normal line
## Scrolls by itself; W/S (ui_up/ui_down) scroll by hand, E (Back button) or Q/Esc close.

signal closed

@export_file("*.txt") var credits_path := "res://data/text/credits.txt"
## Auto-scroll speed in px/s.
@export var auto_scroll_speed := 14.0
## Manual (W/S held) scroll speed in px/s.
@export var manual_scroll_speed := 140.0
## Seconds after manual scrolling before auto-scroll resumes.
@export var auto_resume_delay := 2.0
@export var heading_color := Color(1.0, 0.85, 0.4)
@export var heading_font_size := 12
@export var line_font_size := 9
@export var spacer_height := 8.0

@onready var scroll: ScrollContainer = %Scroll
@onready var lines_box: VBoxContainer = %Lines
@onready var back_button: Button = %BackButton

var nav: MenuInput
var _pos := 0.0
var _idle := 0.0
var _built := false


## Parses credits text into entries {kind: "heading"/"line"/"space", text}.
static func parse(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw in text.split("\n"):
		var l := raw.strip_edges()
		if l.begins_with("##"):
			continue
		if l.is_empty():
			out.append({"kind": "space", "text": ""})
		elif l.begins_with("#"):
			out.append({"kind": "heading", "text": l.substr(1).strip_edges()})
		else:
			out.append({"kind": "line", "text": l})
	return out


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	back_button.pressed.connect(close)
	# W/S scroll instead of moving focus (the Back button is the only focusable control).
	back_button.gui_input.connect(func(event: InputEvent) -> void:
		for a: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
			if event.is_action(a):
				back_button.accept_event()
				return)
	nav = MenuInput.attach(self, self, close)


func open() -> void:
	if not _built:
		_build()
	_pos = 0.0
	_idle = auto_resume_delay
	scroll.scroll_vertical = 0
	show()
	back_button.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func max_scroll() -> float:
	var bar := scroll.get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


func _build() -> void:
	_built = true
	for c in lines_box.get_children():
		c.queue_free()
	var text := FileAccess.get_file_as_string(credits_path) if FileAccess.file_exists(credits_path) else ""
	var entries := parse(text)
	if text.is_empty():
		entries = [{"kind": "line", "text": tr("CREDITS_MISSING")}]
	for e in entries:
		match e.kind:
			"space":
				var s := Control.new()
				s.custom_minimum_size.y = spacer_height
				lines_box.add_child(s)
			_:
				var lbl := Label.new()
				lbl.text = tr(e.text) if e.kind == "heading" else e.text
				lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				lbl.add_theme_font_size_override("font_size",
						heading_font_size if e.kind == "heading" else line_font_size)
				if e.kind == "heading":
					lbl.add_theme_color_override("font_color", heading_color)
				lbl.name = "Heading" if e.kind == "heading" else "Line"
				lines_box.add_child(lbl, true)


func _process(delta: float) -> void:
	if not visible:
		return
	var dir := Input.get_axis(&"ui_up", &"ui_down")
	if dir != 0.0:
		_pos += dir * manual_scroll_speed * delta
		_idle = auto_resume_delay
	elif _idle > 0.0:
		_idle -= delta
	else:
		_pos += auto_scroll_speed * delta
	_pos = clampf(_pos, 0.0, max_scroll())
	scroll.scroll_vertical = int(_pos)
