class_name RegionData
extends Resource
## One region (data/regions/<id>.tres). Adding a region = adding a .tres, no central list.
## Normal regions are loaded in `order`; hard regions (is_hard) are not routed to yet (task B1).

const DIR := "res://data/regions"

@export var id := ""
@export var order := 0
## Translation key (data/text/regions.csv).
@export var name_key := ""
@export var tint := Color.WHITE
@export var clear_color := Color.BLACK
@export var icon: Texture2D
@export var tileset: TileSet
@export var background_scene: PackedScene
## enemy kind (walker/archer/flyer/brute) -> weight for ground spawns. Empty = default mix.
@export var enemy_weights: Dictionary = {}
@export var hazards: Array[PackedScene] = []
@export var music_id := ""
@export var is_hard := false
@export var twist_script: Script
## R3: optional RefCounted script with `decorate(level, rooms, rng)`; the level calls it once after
## all rooms are populated (normal regions too), e.g. to swap tiles for region hazards.
@export var decorator_script: Script

static var _cache: Array[RegionData] = []


## All regions sorted by `order`, then id.
static func load_all() -> Array[RegionData]:
	if _cache.is_empty():
		var names := DirAccess.get_files_at(DIR)
		names.sort()
		for f in names:
			var n := f.trim_suffix(".remap")
			if n.ends_with(".tres"):
				var r := load("%s/%s" % [DIR, n])
				if r is RegionData:
					_cache.append(r)
		_cache.sort_custom(func(a: RegionData, b: RegionData) -> bool:
			return a.order < b.order or (a.order == b.order and a.id < b.id))
	return _cache


## Non-hard regions, in order. Index = Level region index.
static func normal_regions() -> Array[RegionData]:
	var out: Array[RegionData] = []
	for r in load_all():
		if not r.is_hard:
			out.append(r)
	return out


static func by_id(region_id: String) -> RegionData:
	for r in load_all():
		if r.id == region_id:
			return r
	return null
