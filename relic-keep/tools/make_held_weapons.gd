extends Node
## S1: generates the in-hand weapon placeholders (NOT UI icons) for every weapon in ItemDB:
##   assets/sprites/weapons_held/<weapon id>.png   (32x32, grip at pixel (16,24), weapon points UP)
##   assets/sprites/weapons_held/kinds/<kind>.png  (one per silhouette kind = fallback for unknown ids)
## Run:  godot --headless --path . res://tools/make_held_weapons.tscn [-- --force]
## Existing files are kept (repainted art is never overwritten) unless --force is given.
## New weapon: add "<id>": [kind, tint] to IDS (else the kind comes from its WeaponData.type).

const OUT_DIR := "res://assets/sprites/weapons_held/"
const SIZE := 32
## Playtest: weapons looked too big in the hand. The silhouette is drawn at full size, then shrunk
## (nearest neighbour) around the grip (16,24) by this factor before the outline. 1.0 = original size.
const ART_SCALE := 0.7
const GRIP_PX := Vector2(16, 24)
const KINDS: Array[String] = ["sword", "greatsword", "rapier", "dagger", "axe", "mace", "spear", "hammer", "bow", "crossbow", "knives", "shield"]

## id -> [kind, metal tint (hex)]
const IDS := {
	"rusty_sword": ["sword", "b98a6a"], "broadsword": ["sword", "d8dde6"], "ember_blade": ["sword", "ff8a40"],
	"hand_axe": ["axe", "c8ccd4"], "mace": ["mace", "a8aeb8"], "rapier": ["rapier", "e8eef8"],
	"greatsword": ["greatsword", "d0d6e0"], "war_hammer": ["hammer", "9aa2ae"], "spear": ["spear", "c8ccd4"],
	"frost_spear": ["spear", "90d8ff"], "hunting_bow": ["bow", "a07040"], "serrated_bow": ["bow", "8a3a3a"],
	"parry_dagger": ["dagger", "e0e4ec"], "venom_dagger": ["dagger", "70d060"], "wooden_shield": ["shield", "a07040"],
	"iron_shield": ["shield", "a8b0bc"], "test_buckler": ["shield", "c0a060"], "hand_crossbow": ["crossbow", "a8aeb8"],
	"throwing_knives": ["knives", "d8dde6"],
	"worn_sword": ["sword", "9c8a78"], "worn_hand_axe": ["axe", "9c8a78"], "worn_mace": ["mace", "8c8478"],
	"worn_rapier": ["rapier", "aca090"], "worn_greatsword": ["greatsword", "9c8a78"], "worn_spear": ["spear", "9c8a78"],
	"worn_war_hammer": ["hammer", "8c8478"], "worn_shield": ["shield", "8a6a48"], "worn_throwing_knives": ["knives", "a09888"],
	"worn_hand_crossbow": ["crossbow", "8c7c68"],
}

const WOOD := Color("6b4a2b")
const GRIP := Color("3e2a1a")
const GOLD := Color("c8a040")

var _img: Image


func _ready() -> void:
	var force := OS.get_cmdline_user_args().has("--force")
	var n := 0
	for k in KINDS:
		n += _write(OUT_DIR + "kinds/%s.png" % k, k, Color("c8ccd4"), force)
	for w in ItemDB.weapons:
		var spec: Array = IDS.get(w.id, [kind_for_type(w.type), "c8ccd4"])
		n += _write(OUT_DIR + "%s.png" % w.id, spec[0], Color(spec[1]), force)
	print("make_held_weapons: wrote %d files" % n)
	get_tree().quit(0)


static func kind_for_type(t: WeaponData.Type) -> String:
	match t:
		WeaponData.Type.TWO_HANDED: return "greatsword"
		WeaponData.Type.RANGED: return "bow"
		WeaponData.Type.OFF_HAND: return "shield"
	return "sword"


func _write(path: String, kind: String, metal: Color, force: bool) -> int:
	if not force and FileAccess.file_exists(path):
		return 0
	_img = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	call("_draw_" + kind, metal)
	_shrink(ART_SCALE)
	_shade()
	_outline()
	var abs_path := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	_img.save_png(abs_path)
	return 1


# ---------------------------------------------------------------- drawing helpers

func _rect(x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_px(x, y, c)


func _px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < SIZE and y < SIZE:
		_img.set_pixel(x, y, c)


func _disc(cx: float, cy: float, r: float, c: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			if Vector2(x - cx, y - cy).length() <= r:
				_px(x, y, c)


func _line(a: Vector2, b: Vector2, c: Color, w := 1) -> void:
	var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		_rect(int(round(p.x)), int(round(p.y)), int(round(p.x)) + w - 1, int(round(p.y)), c)


## Nearest-neighbour shrink around the grip, so the hand position stays the same.
func _shrink(f: float) -> void:
	if is_equal_approx(f, 1.0):
		return
	var src := _img.duplicate() as Image
	_img.fill(Color(0, 0, 0, 0))
	for y in SIZE:
		for x in SIZE:
			var s := GRIP_PX + (Vector2(x, y) - GRIP_PX) / f
			var sx := int(floor(s.x + 0.5))
			var sy := int(floor(s.y + 0.5))
			if sx >= 0 and sy >= 0 and sx < SIZE and sy < SIZE:
				_img.set_pixel(x, y, src.get_pixel(sx, sy))


## Polish: light from the upper-left (left/top edge lighter), right/bottom edge darker.
func _shade() -> void:
	var src := _img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			var c := src.get_pixel(x, y)
			if c.a == 0.0:
				continue
			var lit := x == 0 or y == 0 or src.get_pixel(x - 1, y).a == 0.0 or src.get_pixel(x, y - 1).a == 0.0
			var dark := x == SIZE - 1 or src.get_pixel(x + 1, y).a == 0.0
			if lit and not dark:
				_img.set_pixel(x, y, c.lightened(0.2))
			elif dark and not lit:
				_img.set_pixel(x, y, c.darkened(0.25))


## 1 px dark outline around everything drawn (readable on any background).
func _outline() -> void:
	var src := _img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < SIZE and q.y < SIZE and src.get_pixelv(q).a > 0.0:
					_img.set_pixel(x, y, Color(0.08, 0.06, 0.06, 1))
					break


func _handle(y0: int, y1: int) -> void:
	_rect(15, y0, 16, y1, GRIP)


# ---------------------------------------------------------------- silhouettes (grip at (16,24), pointing up)

func _draw_sword(m: Color) -> void:
	_rect(15, 6, 17, 21, m)
	_px(16, 5, m)
	_px(16, 4, m)
	_rect(16, 7, 16, 20, m.lightened(0.3))
	_rect(11, 22, 21, 23, GOLD)
	_handle(24, 28)
	_rect(15, 29, 16, 29, GOLD)


func _draw_greatsword(m: Color) -> void:
	_rect(14, 2, 18, 20, m)
	_rect(15, 1, 17, 1, m)
	_rect(16, 3, 16, 19, m.lightened(0.3))
	_rect(9, 21, 23, 22, GOLD)
	_handle(23, 30)
	_rect(14, 31, 17, 31, GOLD)


func _draw_rapier(m: Color) -> void:
	_rect(16, 1, 16, 20, m)
	_rect(15, 18, 17, 20, m)
	for a in 12:
		var ang := PI * a / 11.0
		_px(16 + int(round(cos(ang) * 4)), 22 - int(round(sin(ang) * 2)), GOLD)
	_rect(12, 22, 20, 22, GOLD)
	_handle(23, 28)
	_rect(15, 29, 16, 29, GOLD)


func _draw_dagger(m: Color) -> void:
	_rect(15, 13, 17, 21, m)
	_px(16, 12, m)
	_rect(13, 22, 19, 22, GOLD)
	_handle(23, 27)


func _draw_axe(m: Color) -> void:
	_rect(15, 6, 16, 29, WOOD)
	_rect(17, 7, 21, 14, m)
	_rect(22, 5, 23, 16, m.lightened(0.25))
	_rect(13, 9, 14, 12, m)
	_handle(24, 29)


func _draw_mace(m: Color) -> void:
	_rect(15, 12, 16, 29, WOOD)
	_disc(15.5, 8.5, 4.2, m)
	for d: Vector2i in [Vector2i(0, -6), Vector2i(0, 5), Vector2i(-6, 0), Vector2i(5, 0), Vector2i(-4, -4), Vector2i(4, -4)]:
		_px(15 + d.x + (1 if d.x > 0 else 0), 8 + d.y + (1 if d.y > 0 else 0), m.lightened(0.3))
	_handle(24, 29)


func _draw_spear(m: Color) -> void:
	_rect(15, 7, 16, 31, WOOD)
	for i in 7:
		_rect(16 - i / 2, 1 + i, 15 + (i + 1) / 2 + 1, 1 + i, m)
	_rect(13, 8, 18, 8, GOLD)
	_handle(23, 26)


func _draw_hammer(m: Color) -> void:
	_rect(15, 9, 16, 30, WOOD)
	_rect(9, 2, 22, 9, m)
	_rect(9, 2, 22, 2, m.lightened(0.3))
	_rect(9, 9, 22, 9, m.darkened(0.3))
	_handle(24, 30)


func _draw_bow(m: Color) -> void:
	var top := 10
	var bot := 31
	for y in range(top, bot + 1):
		var t := float(y - top) / (bot - top)
		var x := 13 + int(round(sin(t * PI) * 7.0))
		_rect(x, y, x + 1, y, m)
	_line(Vector2(13, top), Vector2(13, bot), Color(0.9, 0.9, 0.85, 1))
	_rect(19, 19, 21, 24, GRIP)


func _draw_crossbow(m: Color) -> void:
	_rect(8, 22, 26, 24, WOOD)
	_rect(23, 15, 24, 31, m)
	_line(Vector2(21, 16), Vector2(21, 30), Color(0.9, 0.9, 0.85, 1))
	_rect(13, 25, 15, 29, GRIP)


func _draw_knives(m: Color) -> void:
	for dx in [-6, 0, 6]:
		var tip := Vector2(16 + dx, 10)
		_line(Vector2(16 + dx / 3, 21), tip, m, 2)
		_rect(14 + dx / 3, 22, 17 + dx / 3, 22, GRIP)
		_rect(15 + dx / 3, 23, 16 + dx / 3, 25, GRIP)


func _draw_shield(m: Color) -> void:
	for y in range(12, 31):
		var inset := 0 if y < 24 else (y - 23)
		_rect(9 + inset, y, 22 - inset, y, m)
	_rect(9, 12, 22, 12, m.lightened(0.3))
	_disc(15.5, 20.5, 2.2, GOLD)
