class_name RegionTiles
extends TileMapLayer
## R7: render-only, auto-tiled copy of a room's logical "Tiles" layer, using the region's TileSet
## (RegionData.tileset; atlas layout in docs/ASSETS.md "R7"). The logical layer keeps ALL collision and
## tile-kind semantics (atlas x 0/1 solid, 2 platform, 3 ledge) and is only hidden. No physics here.
## Sibling of the logical layer, named "TilesVisual". Updates itself when logical cells change.

const NODE_NAME := "TilesVisual"
## Open-side bits of a solid tile: atlas = (mask % 8, mask / 8).
const N := 1
const E := 2
const S := 4
const W := 8
const INNER_NE := Vector2i(0, 2)
const INNER_SE := Vector2i(1, 2)
const INNER_SW := Vector2i(2, 2)
const INNER_NW := Vector2i(3, 2)
const FILL_VARIANTS: Array[Vector2i] = [Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2)]
const DEEP := Vector2i(7, 2)
const PLATFORM := [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3)] # left, mid, right, single
const LEDGE := Vector2i(4, 3)
const DECO_GROUND: Array[Vector2i] = [Vector2i(5, 3), Vector2i(6, 3)]
const DECO_HANG := Vector2i(7, 3)

enum Kind { AIR, SOLID, PLATFORM, LEDGE }

## Chance (0..1) per free cell for decorations; 1 in N fill tiles gets a variant.
@export var ground_deco_chance := 0.22
@export var hang_deco_chance := 0.18
@export var fill_variant_every := 5

var source: TileMapLayer
## Cells outside this rect count as solid (neighbouring rooms / outer wall). Empty = source's used rect.
var bounds := Rect2i()
## Added to cells before hashing so equal templates get different decorations.
var seed_offset := Vector2i.ZERO
var _dirty := {}
## Kind snapshot used while rebuilding (fast lookups); empty = query the logical layer.
var _grid := PackedByteArray()
var _grid_rect := Rect2i()
var _flush_queued := false


## Adds the visual layer next to `tiles` and hides `tiles` (collision stays on it).
static func attach(tiles: TileMapLayer, visual_set: TileSet, room_bounds := Rect2i()) -> RegionTiles:
	var v := RegionTiles.new()
	v.name = NODE_NAME
	v.tile_set = visual_set
	v.source = tiles
	v.bounds = room_bounds if room_bounds.has_area() else tiles.get_used_rect()
	v.position = tiles.position
	if tiles.is_inside_tree():
		v.seed_offset = Vector2i((tiles.global_position / 16.0).round())
	v.z_index = tiles.z_index
	if tiles.get_script() == null:
		tiles.set_script(TileChangeNotifier)
	if tiles.has_signal(&"cells_changed"):
		tiles.connect(&"cells_changed", v._on_cells_changed)
	tiles.add_sibling(v)
	tiles.visible = false
	v.rebuild()
	return v


## R12: hand-built scenes (hub, tutorial): region look from a TileSet + background scene (both optional).
## Adds TilesVisual next to `tiles` and the background as first child "Background" of `root`.
static func dress(root: Node, tiles: TileMapLayer, visual_set: TileSet, background_scene: PackedScene) -> void:
	if visual_set:
		attach(tiles, visual_set)
	if background_scene:
		var bg := background_scene.instantiate()
		bg.name = "Background"
		root.add_child(bg)
		root.move_child(bg, 0)


func kind_at(cell: Vector2i) -> Kind:
	if not _grid.is_empty() and _grid_rect.has_point(cell):
		var p := cell - _grid_rect.position
		return _grid[p.y * _grid_rect.size.x + p.x] as Kind
	return _query(cell)


func _query(cell: Vector2i) -> Kind:
	if source.get_cell_source_id(cell) == -1:
		return Kind.AIR if bounds.has_point(cell) else Kind.SOLID
	match source.get_cell_atlas_coords(cell).x:
		0, 1:
			return Kind.SOLID
		2:
			return Kind.PLATFORM
		3:
			return Kind.LEDGE
	return Kind.SOLID


## Full rebuild from the logical layer.
func rebuild() -> void:
	clear()
	_grid_rect = bounds.grow(3)
	_grid.resize(_grid_rect.size.x * _grid_rect.size.y)
	var i := 0
	for y in range(_grid_rect.position.y, _grid_rect.end.y):
		for x in range(_grid_rect.position.x, _grid_rect.end.x):
			_grid[i] = _query(Vector2i(x, y))
			i += 1
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			_update_cell(Vector2i(x, y))
	_grid.clear()


## Visual atlas coords for a cell (Vector2i(-1, -1) = empty). Pure function of the logical layer.
func visual_for(cell: Vector2i) -> Vector2i:
	if not bounds.has_point(cell):
		return Vector2i(-1, -1) # never draw into neighbouring rooms
	var k := kind_at(cell)
	var h := _hash(cell)
	match k:
		Kind.PLATFORM:
			var l := kind_at(cell + Vector2i.LEFT) == Kind.PLATFORM
			var rr := kind_at(cell + Vector2i.RIGHT) == Kind.PLATFORM
			return PLATFORM[1] if l and rr else (PLATFORM[2] if l else (PLATFORM[0] if rr else PLATFORM[3]))
		Kind.LEDGE:
			return LEDGE
		Kind.AIR:
			var roll := float(h % 1000) / 1000.0
			if roll < ground_deco_chance and _deco_support(cell, Vector2i.DOWN):
				return DECO_GROUND[(h / 1000) % DECO_GROUND.size()]
			if roll < hang_deco_chance and _deco_support(cell, Vector2i.UP):
				return DECO_HANG
			return Vector2i(-1, -1)
	var mask := 0
	if _open(cell + Vector2i.UP):
		mask |= N
	if _open(cell + Vector2i.RIGHT):
		mask |= E
	if _open(cell + Vector2i.DOWN):
		mask |= S
	if _open(cell + Vector2i.LEFT):
		mask |= W
	if mask != 0:
		return Vector2i(mask % 8, mask / 8)
	if _open(cell + Vector2i(1, -1)):
		return INNER_NE
	if _open(cell + Vector2i(1, 1)):
		return INNER_SE
	if _open(cell + Vector2i(-1, 1)):
		return INNER_SW
	if _open(cell + Vector2i(-1, -1)):
		return INNER_NW
	if _is_deep(cell):
		return DEEP
	if fill_variant_every > 0 and h % fill_variant_every == 0:
		return FILL_VARIANTS[(h / 7) % FILL_VARIANTS.size()]
	return Vector2i(0, 0)


## Decorations need a real, drawn solid tile to sit on / hang from (cells outside the room only
## *count* as solid, so deco there floated in mid-air), and must not sit at a solid edge corner:
## both side neighbours of the support tile have to be solid too (no grass hanging over ledges).
func _deco_support(cell: Vector2i, dir: Vector2i) -> bool:
	var s := cell + dir
	if not bounds.has_point(s) or kind_at(s) != Kind.SOLID:
		return false
	for side in [Vector2i.LEFT, Vector2i.RIGHT]:
		var n: Vector2i = s + side
		if bounds.has_point(n) and kind_at(n) != Kind.SOLID:
			return false
	return true


func _open(cell: Vector2i) -> bool:
	return kind_at(cell) != Kind.SOLID


## Every cell within 2 tiles is solid -> darker interior.
func _is_deep(cell: Vector2i) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if _open(cell + Vector2i(dx, dy)):
				return false
	return true


func _update_cell(cell: Vector2i) -> void:
	var a := visual_for(cell)
	if a.x < 0:
		erase_cell(cell)
	else:
		set_cell(cell, 0, a)


func _hash(cell: Vector2i) -> int:
	cell += seed_offset
	return absi(((cell.x + 7919) * 73856093) ^ ((cell.y + 104729) * 19349663)) % 1000003


func _on_cells_changed(coords: Array[Vector2i]) -> void:
	for c in coords:
		_dirty[c] = true
	if not _flush_queued:
		_flush_queued = true
		_flush.call_deferred()


## Re-tiles changed cells plus a 2-cell ring (edges, deep fill and decorations depend on neighbours).
func _flush() -> void:
	_flush_queued = false
	if not is_instance_valid(source):
		return
	var todo := {}
	for c: Vector2i in _dirty:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				todo[c + Vector2i(dx, dy)] = true
	_dirty.clear()
	for c: Vector2i in todo:
		_update_cell(c)
