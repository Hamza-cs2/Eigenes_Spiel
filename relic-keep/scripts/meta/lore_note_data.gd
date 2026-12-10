class_name LoreNoteData
extends Resource
## L2: one lore note. Add a .tres in data/lore_notes/ (auto-loaded); text keys live in data/text/lore_notes.csv.

const DIR := "res://data/lore_notes"

@export var id := ""
## Codex sort order.
@export var order := 0
@export var title_key := ""
@export var body_key := ""
## Region where this note prefers to appear ("" = anywhere).
@export var region_id := ""

static var _cache: Array[LoreNoteData] = []


## All notes sorted by `order`, then id.
static func load_all() -> Array[LoreNoteData]:
	if _cache.is_empty():
		var names := DirAccess.get_files_at(DIR)
		names.sort()
		for f in names:
			var n := f.trim_suffix(".remap")
			if n.ends_with(".tres"):
				var r := load("%s/%s" % [DIR, n])
				if r is LoreNoteData:
					_cache.append(r)
		_cache.sort_custom(func(a: LoreNoteData, b: LoreNoteData) -> bool:
			return a.order < b.order or (a.order == b.order and a.id < b.id))
	return _cache


static func by_id(note_id: String) -> LoreNoteData:
	for n in load_all():
		if n.id == note_id:
			return n
	return null


## A random note not collected yet, preferring ones tied to `region` (or to no region). Null if all found.
static func pick_uncollected(region: String, rng: RandomNumberGenerator) -> LoreNoteData:
	var any: Array[LoreNoteData] = []
	var fit: Array[LoreNoteData] = []
	for n in load_all():
		if CodexBook.has_note(StringName(n.id)):
			continue
		any.append(n)
		if n.region_id == "" or n.region_id == region:
			fit.append(n)
	var pool := fit if not fit.is_empty() else any
	if pool.is_empty():
		return null
	return pool[rng.randi_range(0, pool.size() - 1)]
