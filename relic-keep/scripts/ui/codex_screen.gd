class_name CodexScreen
extends CanvasLayer
## M6: Codex. Tabs: weapons / relics / skills (unseen = dark silhouette + "???"), lore notes,
## lifetime stats, regions visited. Keyboard only: W/S entries, A/D tabs, E select, Q/Esc close.
## Open with CodexScreen.open(any_node); it pauses the tree while open and restores it on close.

signal closed

enum Tab { WEAPONS, RELICS, SKILLS, LORE, STATS, REGIONS }

const SCENE_PATH := "res://scenes/ui/codex_screen.tscn"
const TAB_KEYS: Array[String] = ["CX_TAB_WEAPONS", "CX_TAB_RELICS", "CX_TAB_SKILLS", "CX_TAB_LORE",
	"CX_TAB_STATS", "CX_TAB_REGIONS"]
const STAT_KEYS: Array[String] = ["runs", "deaths", "kills", "best_level", "best_loop", "total_coins",
	"play_time", "clears", "fastest_clear"]
const TIME_STATS: Array[String] = ["play_time", "fastest_clear"]
## Colors of unknown entries (silhouette) and selected / other tab labels.
@export var unknown_color := Color(0.45, 0.42, 0.5)
@export var silhouette_color := Color(0.0, 0.0, 0.0, 1.0)
@export var tab_active_color := Color(1.0, 0.85, 0.4)
@export var tab_idle_color := Color(0.6, 0.58, 0.65)

@onready var tab_row: HBoxContainer = %TabRow
@onready var count_label: Label = %CountLabel
@onready var list: VBoxContainer = %List
@onready var icon_frame: ColorRect = %IconFrame
@onready var icon_rect: TextureRect = %Icon
@onready var name_label: Label = %NameLabel
@onready var desc_label: Label = %DescLabel

var tab: Tab = Tab.WEAPONS
var rows: Array[Button] = []
var _entries: Array[Dictionary] = []
var _was_paused := false


static func open(from: Node) -> CodexScreen:
	var c: CodexScreen = (load(SCENE_PATH) as PackedScene).instantiate()
	from.get_tree().root.add_child.call_deferred(c) # deferred: root may be busy (opened from _ready)
	return c


## Entries of a tab: [{title, desc, icon (Texture2D or null), known (bool), color (Color)}].
static func entries_for(t: Tab) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match t:
		Tab.WEAPONS, Tab.RELICS, Tab.SKILLS:
			var src: Array = [ItemDB.weapons, ItemDB.relics, ItemDB.skills][t]
			for it: Resource in src:
				var id := ItemDB.item_id(it)
				if String(id).begins_with("test_"):
					continue
				var known := CodexBook.is_seen(id)
				out.append({"title": TranslationServer.translate(ItemDB.item_name_of(it)) if known else "",
					"desc": TranslationServer.translate(it.description) if known else "",
					"icon": it.get("icon") as Texture2D, "known": known,
					"color": _rarity_color(int(it.get("rarity")))})
		Tab.LORE:
			for n in LoreNoteData.load_all():
				var known := CodexBook.has_note(StringName(n.id))
				out.append({"title": TranslationServer.translate(n.title_key) if known else "",
					"desc": TranslationServer.translate(n.body_key) if known else "",
					"icon": null, "known": known, "color": Color(0.9, 0.85, 0.65)})
		Tab.STATS:
			var s: Dictionary = MetaState.stats
			for k in STAT_KEYS:
				var v: Variant = s.get(k, 0)
				var txt := _fmt_time(float(v)) if TIME_STATS.has(k) else str(int(v))
				out.append({"title": "%s: %s" % [TranslationServer.translate("CX_STAT_" + k.to_upper()), txt],
					"desc": TranslationServer.translate("CX_STAT_DESC"), "icon": null, "known": true,
					"color": Color(0.7, 0.7, 0.8)})
			out.append({"title": "%s: %d" % [TranslationServer.translate("CX_STAT_SHARDS"), MetaState.shards],
				"desc": TranslationServer.translate("CX_STAT_DESC"), "icon": null, "known": true,
				"color": Color(0.5, 0.9, 1.0)})
		Tab.REGIONS:
			for r in RegionData.load_all():
				var known := CodexBook.region_visited(r.id)
				var d: String = TranslationServer.translate("CX_REGION_VISITED") if known else ""
				if known and r.is_hard:
					d += " " + TranslationServer.translate("CX_REGION_HARD")
				out.append({"title": TranslationServer.translate(r.name_key) if known else "", "desc": d,
					"icon": r.icon, "known": known, "color": r.tint})
	return out


static func _rarity_color(r: int) -> Color:
	match r:
		ItemData.Rarity.RARE:
			return Color(0.4, 0.65, 1.0)
		ItemData.Rarity.LEGENDARY:
			return Color(1.0, 0.65, 0.2)
	return Color(0.85, 0.85, 0.85)


static func _fmt_time(sec: float) -> String:
	var t := int(sec)
	return "%d:%02d:%02d" % [t / 3600, (t / 60) % 60, t % 60] if t >= 3600 else "%d:%02d" % [t / 60, t % 60]


func _ready() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	MenuInput.attach(self, $Root, close) # Q / Esc / B closes
	($Root/Box/Body/Scroll as ScrollContainer).follow_focus = true
	set_tab(Tab.WEAPONS)


func set_tab(t: int) -> void:
	tab = posmod(t, Tab.size()) as Tab
	for i in tab_row.get_child_count():
		var l := tab_row.get_child(i) as Label
		l.add_theme_color_override("font_color", tab_active_color if i == tab else tab_idle_color)
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	rows.clear()
	_entries = entries_for(tab)
	var found := 0
	for i in _entries.size():
		var e := _entries[i]
		if e.known:
			found += 1
		var b := Button.new()
		b.text = e.title if e.known else _unknown_title()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 8)
		if not e.known:
			b.add_theme_color_override("font_color", unknown_color)
		b.focus_entered.connect(show_entry.bind(i))
		b.pressed.connect(show_entry.bind(i))
		b.gui_input.connect(_row_input.bind(b))
		list.add_child(b)
		rows.append(b)
	count_label.visible = tab != Tab.STATS
	count_label.text = tr("CX_COUNT") % [found, _entries.size()]
	MenuNav.link(rows)
	if rows.is_empty():
		show_entry(-1)
	else:
		rows[0].grab_focus()
		show_entry(0)


func _unknown_title() -> String:
	return tr("CX_NOTE_UNKNOWN") if tab == Tab.LORE else tr("CX_UNKNOWN")


## Fills the detail panel. Unknown entries show a dark silhouette of the icon and no text.
func show_entry(i: int) -> void:
	if i < 0 or i >= _entries.size():
		name_label.text = ""
		desc_label.text = ""
		icon_frame.visible = false
		return
	var e := _entries[i]
	var tex: Texture2D = e.icon
	icon_frame.visible = tab != Tab.STATS and (tex != null or tab != Tab.LORE)
	icon_rect.texture = tex
	icon_rect.modulate = Color.WHITE if e.known else silhouette_color
	icon_frame.color = Color(e.color, 0.35) if e.known else Color(0.1, 0.09, 0.12)
	name_label.text = e.title if e.known else _unknown_title()
	if e.known:
		desc_label.text = e.desc
	else:
		desc_label.text = tr("CX_NOTE_UNSEEN_DESC") if tab == Tab.LORE else \
				(tr("CX_REGION_UNVISITED") if tab == Tab.REGIONS else tr("CX_UNSEEN_DESC"))


func _row_input(event: InputEvent, b: Button) -> void:
	var dir := 0
	if event.is_action_pressed(&"ui_left", true):
		dir = -1
	elif event.is_action_pressed(&"ui_right", true):
		dir = 1
	if dir == 0:
		return
	b.accept_event()
	Audio.sfx("ui_move")
	set_tab(tab + dir)


func close() -> void:
	get_tree().paused = _was_paused
	closed.emit()
	queue_free()
