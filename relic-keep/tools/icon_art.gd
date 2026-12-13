class_name IconArt
extends RefCounted
## G3: tiny procedural pixel-art painter for 16x16 placeholder icons (used by tools/make_icons.gd).
## draw(shape, primary, accent) -> Image. Shapes = SHAPES. Each shape is a few primitives; afterwards
## every icon gets top-light shading and a dark 1 px outline, so silhouettes read at a glance.
## Add a shape: write `_s_<name>(p, a)` and add the name to SHAPES.

const SIZE := 16
const OUTLINE := Color(0.07, 0.05, 0.09)
const WOOD := Color(0.55, 0.36, 0.2)
const STEEL := Color(0.78, 0.8, 0.86)
const GOLD := Color(0.95, 0.75, 0.25)
const SHAPES: Array[String] = [
	"sword", "greatsword", "dagger", "rapier", "spear", "axe", "hammer", "mace", "bow", "crossbow",
	"knives", "shield", "buckler", "ring", "amulet", "gem", "scroll", "skull", "rune", "potion",
	"boots", "feather", "wings", "crown", "heart", "hourglass", "glove", "vest", "fang", "idol",
	"censer", "beads", "buckle", "sigil", "target", "whetstone", "flame", "droplet", "snowflake",
	"star", "vine", "bomb", "trap", "nova", "turret", "barrier", "shadow", "pulse", "chevrons",
	"shard", "key", "bolt",
]

var img: Image


static func draw(shape: String, primary: Color, accent: Color, overlay_arrow := false) -> Image:
	var art := IconArt.new()
	art.img = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	if not shape in SHAPES:
		shape = "gem"
	art.call("_s_" + shape, primary, accent)
	if overlay_arrow:
		art._arrow_overlay()
	art._shade()
	art._outline()
	return art.img


# --- primitives (all clipped to 1..14 so the outline fits) -------------------------------------

func px(x: int, y: int, c: Color) -> void:
	if x >= 1 and x <= SIZE - 2 and y >= 1 and y <= SIZE - 2:
		img.set_pixel(x, y, c)


func clear(x: int, y: int) -> void:
	if x >= 0 and x < SIZE and y >= 0 and y < SIZE:
		img.set_pixel(x, y, Color(0, 0, 0, 0))


func line(x0: int, y0: int, x1: int, y1: int, c: Color, thick := 1) -> void:
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	while true:
		px(x0, y0, c)
		if thick > 1:
			px(x0 + 1, y0, c)
		if thick > 2:
			px(x0, y0 + 1, c)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


func rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			px(xx, yy, c)


func disk(cx: float, cy: float, r: float, c: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			if Vector2(x - cx, y - cy).length() <= r:
				px(x, y, c)


func ring(cx: float, cy: float, r_out: float, r_in: float, c: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x - cx, y - cy).length()
			if d <= r_out and d > r_in:
				px(x, y, c)


func poly(points: Array, c: Color) -> void:
	var pts := PackedVector2Array(points)
	for y in SIZE:
		for x in SIZE:
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				px(x, y, c)


func _shade() -> void:
	var src := img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			var c := src.get_pixel(x, y)
			if c.a == 0.0:
				continue
			var up := y == 0 or src.get_pixel(x, y - 1).a == 0.0
			var down := y == SIZE - 1 or src.get_pixel(x, y + 1).a == 0.0
			var left := x == 0 or src.get_pixel(x - 1, y).a == 0.0
			var right := x == SIZE - 1 or src.get_pixel(x + 1, y).a == 0.0
			if up:
				img.set_pixel(x, y, c.lightened(0.3))
			elif left:  # polish: light comes from the upper-left
				img.set_pixel(x, y, c.lightened(0.15))
			elif down:
				img.set_pixel(x, y, c.darkened(0.25))
			elif right:
				img.set_pixel(x, y, c.darkened(0.18))
	# polish: one bright glint on the top-left-most lit pixel
	for s in range(2, SIZE * 2):
		for x in range(0, s + 1):
			var y := s - x
			if x < SIZE and y < SIZE and src.get_pixel(x, y).a > 0.0:
				img.set_pixel(x, y, src.get_pixel(x, y).lerp(Color.WHITE, 0.6))
				return


func _outline() -> void:
	var src := img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < SIZE and n.y < SIZE and src.get_pixel(n.x, n.y).a > 0.0:
					img.set_pixel(x, y, OUTLINE)
					break


## Small green "+" arrow bottom-right (upgrade icons).
func _arrow_overlay() -> void:
	var g := Color(0.35, 0.95, 0.4)
	for y in range(9, 15):
		for x in range(9, 15):
			clear(x, y)
	line(12, 10, 12, 14, g, 2)
	line(10, 12, 12, 10, g)
	line(14, 12, 13, 11, g)
	px(14, 12, g)
	px(10, 12, g)


# --- weapons ---------------------------------------------------------------------------------------

func _s_sword(p: Color, a: Color) -> void:
	line(5, 10, 13, 2, p, 2)
	px(14, 1, p)
	line(3, 8, 8, 13, a)
	line(4, 11, 2, 13, WOOD, 2)
	px(1, 14, a)


func _s_greatsword(p: Color, a: Color) -> void:
	line(5, 10, 13, 2, p, 3)
	line(6, 10, 14, 2, p)
	line(2, 8, 8, 14, a, 2)
	line(4, 12, 2, 14, WOOD, 2)


func _s_dagger(p: Color, a: Color) -> void:
	line(6, 9, 11, 4, p, 2)
	px(12, 3, p)
	line(4, 8, 8, 12, a)
	line(5, 11, 3, 13, WOOD, 2)


func _s_rapier(p: Color, a: Color) -> void:
	line(6, 9, 14, 1, p)
	ring(5, 10, 2.6, 1.2, a)
	line(4, 11, 2, 13, WOOD, 2)


func _s_spear(p: Color, a: Color) -> void:
	line(2, 14, 10, 6, WOOD, 2)
	poly([Vector2(9, 5), Vector2(15, 1), Vector2(11, 7)], p)
	poly([Vector2(9, 4), Vector2(14, 1), Vector2(12, 8)], p)
	px(9, 7, a)
	px(8, 8, a)


func _s_axe(p: Color, a: Color) -> void:
	line(3, 14, 10, 3, WOOD, 2)
	poly([Vector2(9, 2), Vector2(14, 2), Vector2(15, 8), Vector2(11, 8), Vector2(9, 5)], p)
	line(13, 2, 14, 7, p.lightened(0.4))
	px(3, 14, a)


func _s_hammer(p: Color, a: Color) -> void:
	rect(7, 6, 2, 9, WOOD)
	rect(2, 2, 12, 5, p)
	rect(7, 2, 2, 5, a)


func _s_mace(p: Color, a: Color) -> void:
	rect(7, 8, 2, 7, WOOD)
	disk(7.5, 5.5, 3.6, p)
	for v: Vector2i in [Vector2i(7, 1), Vector2i(8, 1), Vector2i(2, 5), Vector2i(13, 5), Vector2i(3, 2), Vector2i(12, 2)]:
		px(v.x, v.y, a)


func _s_bow(p: Color, a: Color) -> void:
	for y in range(1, 15):
		var t := (y - 7.5) / 7.0
		var x := roundi(4 + 7 * (1.0 - t * t))
		px(x, y, p)
		px(x - 1, y, p)
	line(4, 1, 4, 14, Color(0.9, 0.9, 0.85))
	line(5, 8, 13, 8, a)
	px(14, 8, STEEL)


func _s_crossbow(p: Color, a: Color) -> void:
	line(2, 9, 13, 9, WOOD, 3)
	for y in range(2, 15):
		var t := (y - 8.0) / 6.0
		px(roundi(11 - 3 * (1.0 - t * t)) + 3, y, p)
	line(10, 2, 10, 14, Color(0.9, 0.9, 0.85))
	px(14, 9, a)
	rect(3, 10, 2, 3, WOOD)


func _s_knives(p: Color, a: Color) -> void:
	line(3, 12, 7, 3, p, 2)
	line(7, 13, 8, 3, p, 2)
	line(11, 13, 13, 4, p, 2)
	rect(2, 12, 3, 2, a)
	rect(6, 13, 3, 2, a)
	rect(10, 13, 3, 2, a)


func _s_shield(p: Color, a: Color) -> void:
	poly([Vector2(2, 2), Vector2(14, 2), Vector2(14, 8), Vector2(8, 15), Vector2(2, 8)], a)
	poly([Vector2(3.5, 3.5), Vector2(12.5, 3.5), Vector2(12.5, 8), Vector2(8, 13.2), Vector2(3.5, 8)], p)
	line(8, 3, 8, 13, a)


func _s_buckler(p: Color, a: Color) -> void:
	disk(7.5, 7.5, 6.6, a)
	disk(7.5, 7.5, 5.2, p)
	disk(7.5, 7.5, 1.8, a)


func _s_bolt(p: Color, a: Color) -> void:
	poly([Vector2(9, 1), Vector2(3, 9), Vector2(8, 9), Vector2(6, 15), Vector2(13, 6), Vector2(8, 6), Vector2(11, 1)], p)
	px(7, 8, a)


# --- relics / trinkets ----------------------------------------------------------------------------

func _s_ring(p: Color, a: Color) -> void:
	ring(7.5, 9, 5.2, 3.0, p)
	disk(7.5, 3.5, 2.0, a)


func _s_amulet(p: Color, a: Color) -> void:
	line(3, 1, 7, 6, GOLD)
	line(12, 1, 8, 6, GOLD)
	disk(7.5, 10, 4.2, p)
	disk(7.5, 10, 1.8, a)


func _s_gem(p: Color, a: Color) -> void:
	poly([Vector2(4, 2), Vector2(12, 2), Vector2(15, 6), Vector2(8, 15), Vector2(1, 6)], p)
	line(2, 6, 13, 6, p.lightened(0.4))
	line(5, 3, 8, 13, p.darkened(0.2))
	px(11, 4, a)


func _s_scroll(p: Color, a: Color) -> void:
	rect(4, 3, 8, 10, p)
	rect(3, 2, 10, 2, p.darkened(0.25))
	rect(3, 12, 10, 2, p.darkened(0.25))
	for y in [5, 7, 9]:
		line(5, y, 10, y, a)


func _s_skull(p: Color, a: Color) -> void:
	disk(7.5, 6.5, 5.6, p)
	rect(5, 10, 6, 4, p)
	disk(5, 7, 1.3, a)
	disk(10, 7, 1.3, a)
	px(7, 10, OUTLINE)
	px(8, 10, OUTLINE)
	for x in [5, 7, 9]:
		clear(x, 13)


func _s_rune(p: Color, a: Color) -> void:
	poly([Vector2(4, 1), Vector2(12, 1), Vector2(14, 6), Vector2(13, 15), Vector2(3, 15), Vector2(2, 6)], p)
	line(8, 3, 8, 12, a)
	line(8, 5, 11, 3, a)
	line(8, 8, 5, 10, a)


func _s_potion(p: Color, a: Color) -> void:
	disk(7.5, 10, 4.6, Color(0.85, 0.9, 0.95))
	disk(7.5, 10.3, 3.6, a)
	rect(6, 3, 4, 4, Color(0.85, 0.9, 0.95))
	rect(6, 1, 4, 2, WOOD)
	px(6, 9, Color.WHITE)


func _s_boots(p: Color, a: Color) -> void:
	poly([Vector2(3, 1), Vector2(9, 1), Vector2(9, 9), Vector2(15, 11), Vector2(15, 15), Vector2(3, 15)], p)
	rect(3, 2, 6, 2, a)
	rect(3, 13, 12, 2, p.darkened(0.35))


func _s_feather(p: Color, a: Color) -> void:
	poly([Vector2(13, 1), Vector2(15, 3), Vector2(8, 12), Vector2(4, 12), Vector2(5, 8)], p)
	line(2, 14, 13, 2, a)


func _s_wings(p: Color, a: Color) -> void:
	poly([Vector2(7, 6), Vector2(1, 1), Vector2(1, 7), Vector2(3, 11), Vector2(7, 10)], p)
	poly([Vector2(8, 6), Vector2(15, 1), Vector2(15, 7), Vector2(13, 11), Vector2(8, 10)], p)
	line(2, 4, 6, 7, a)
	line(13, 4, 9, 7, a)
	rect(7, 6, 2, 7, a)


func _s_crown(p: Color, a: Color) -> void:
	poly([Vector2(1, 13), Vector2(1, 4), Vector2(5, 8), Vector2(8, 2), Vector2(11, 8), Vector2(15, 4), Vector2(15, 13)], p)
	rect(2, 11, 12, 2, p.darkened(0.3))
	px(4, 11, a)
	px(7, 11, a)
	px(8, 11, a)
	px(11, 11, a)


func _s_heart(p: Color, a: Color) -> void:
	disk(5, 5.5, 3.4, p)
	disk(10.5, 5.5, 3.4, p)
	poly([Vector2(1.6, 6.5), Vector2(14.4, 6.5), Vector2(8, 14.5)], p)
	px(4, 4, a)


func _s_hourglass(p: Color, a: Color) -> void:
	rect(2, 1, 12, 2, WOOD)
	rect(2, 13, 12, 2, WOOD)
	poly([Vector2(3, 3), Vector2(13, 3), Vector2(8.5, 8), Vector2(13, 13), Vector2(3, 13), Vector2(7.5, 8)], p)
	poly([Vector2(5, 4), Vector2(11, 4), Vector2(8, 7.5)], a)
	rect(5, 11, 6, 2, a)


func _s_glove(p: Color, a: Color) -> void:
	rect(4, 7, 8, 8, p)
	rect(4, 2, 2, 6, p)
	rect(6, 1, 2, 7, p)
	rect(8, 1, 2, 7, p)
	rect(10, 3, 2, 5, p)
	rect(12, 6, 2, 4, p)
	rect(4, 12, 8, 2, a)


func _s_vest(p: Color, a: Color) -> void:
	poly([Vector2(2, 1), Vector2(6, 1), Vector2(8, 4), Vector2(10, 1), Vector2(14, 1), Vector2(15, 6), Vector2(12, 7), Vector2(12, 15), Vector2(4, 15), Vector2(4, 7), Vector2(1, 6)], p)
	line(8, 4, 8, 14, p.darkened(0.35))
	px(7, 7, a)
	px(7, 10, a)
	px(7, 13, a)


func _s_fang(p: Color, a: Color) -> void:
	poly([Vector2(3, 1), Vector2(13, 1), Vector2(11, 7), Vector2(7, 15), Vector2(6, 7)], p)
	px(7, 13, a)
	px(7, 12, a)
	line(4, 2, 12, 2, p.darkened(0.3))


func _s_idol(p: Color, a: Color) -> void:
	disk(7.5, 4, 3.0, p)
	poly([Vector2(4, 7), Vector2(12, 7), Vector2(14, 15), Vector2(2, 15)], p)
	px(6, 4, a)
	px(9, 4, a)
	line(5, 10, 10, 10, a)


func _s_censer(p: Color, a: Color) -> void:
	line(7, 1, 7, 4, GOLD)
	disk(7.5, 9, 4.6, p)
	rect(4, 5, 8, 2, p.lightened(0.2))
	px(5, 9, a)
	px(8, 10, a)
	px(10, 8, a)
	px(12, 2, a)
	px(13, 1, a)


func _s_beads(p: Color, a: Color) -> void:
	for i in 8:
		var ang := TAU * i / 8.0
		disk(7.5 + cos(ang) * 4.8, 7.5 + sin(ang) * 4.8, 1.5, p if i % 2 == 0 else a)


func _s_buckle(p: Color, a: Color) -> void:
	rect(2, 3, 12, 10, p)
	for y in range(5, 11):
		for x in range(4, 12):
			clear(x, y)
	line(7, 3, 7, 10, a)
	rect(1, 6, 1, 4, WOOD)
	rect(14, 6, 1, 4, WOOD)


func _s_sigil(p: Color, a: Color) -> void:
	ring(7.5, 7.5, 6.6, 4.8, p)
	line(8, 3, 5, 8, a)
	line(5, 8, 10, 8, a)
	line(10, 8, 7, 12, a)


func _s_target(p: Color, a: Color) -> void:
	ring(7.5, 7.5, 6.4, 4.6, p)
	disk(7.5, 7.5, 1.9, a)
	rect(7, 1, 2, 3, p)
	rect(7, 12, 2, 3, p)
	rect(1, 7, 3, 2, p)
	rect(12, 7, 3, 2, p)


func _s_whetstone(p: Color, a: Color) -> void:
	poly([Vector2(1, 10), Vector2(10, 1), Vector2(15, 6), Vector2(6, 15)], p)
	line(4, 11, 11, 4, a)


# --- statuses / skills / misc ---------------------------------------------------------------------

func _s_flame(p: Color, a: Color) -> void:
	poly([Vector2(8, 0.5), Vector2(12, 5), Vector2(14, 10), Vector2(11, 15), Vector2(5, 15), Vector2(2, 10), Vector2(4, 5), Vector2(6, 8)], p)
	poly([Vector2(8, 6), Vector2(11, 11), Vector2(9.5, 14), Vector2(6.5, 14), Vector2(5, 11)], a)


func _s_droplet(p: Color, a: Color) -> void:
	disk(7.5, 10, 4.6, p)
	poly([Vector2(8, 0.5), Vector2(12.5, 9), Vector2(3, 9)], p)
	px(5, 9, a)
	px(5, 10, a)


func _s_snowflake(p: Color, a: Color) -> void:
	line(8, 1, 8, 14, p)
	line(2, 4, 13, 11, p)
	line(2, 11, 13, 4, p)
	for v: Vector2i in [Vector2i(7, 2), Vector2i(9, 2), Vector2i(7, 13), Vector2i(9, 13), Vector2i(3, 6), Vector2i(12, 9), Vector2i(3, 9), Vector2i(12, 6)]:
		px(v.x, v.y, p)
	px(8, 7, a)
	px(8, 8, a)


func _s_star(p: Color, a: Color) -> void:
	var pts: Array = []
	for i in 10:
		var ang := -PI / 2.0 + TAU * i / 10.0
		var r := 7.2 if i % 2 == 0 else 3.0
		pts.append(Vector2(8 + cos(ang) * r, 8.4 + sin(ang) * r))
	poly(pts, p)
	px(7, 8, a)
	px(8, 8, a)


func _s_vine(p: Color, a: Color) -> void:
	line(3, 14, 6, 9, p, 2)
	line(6, 9, 5, 5, p, 2)
	line(5, 5, 9, 2, p, 2)
	line(9, 14, 11, 8, p, 2)
	disk(11, 5, 2.0, a)
	disk(3, 7, 1.6, a)


func _s_bomb(p: Color, a: Color) -> void:
	disk(7, 9.5, 5.0, p)
	line(10, 5, 12, 2, WOOD)
	px(13, 1, a)
	px(14, 2, a)
	px(12, 1, a)
	px(5, 7, p.lightened(0.5))


func _s_trap(p: Color, a: Color) -> void:
	ring(7.5, 9, 6.6, 4.8, p)
	for y in range(9, 16):
		for x in 16:
			clear(x, y)
	for x in [3, 6, 9, 12]:
		px(x, 4, p)
		px(x, 3, p)
	rect(1, 10, 14, 3, a)
	rect(6, 13, 4, 2, a.darkened(0.3))


func _s_nova(p: Color, a: Color) -> void:
	for i in 8:
		var ang := TAU * i / 8.0
		line(8, 8, roundi(8 + cos(ang) * 6.5), roundi(8 + sin(ang) * 6.5), p)
	disk(8, 8, 2.5, a)


func _s_turret(p: Color, a: Color) -> void:
	line(3, 6, 13, 6, WOOD, 2)
	line(3, 3, 3, 9, p)
	line(4, 2, 4, 10, p)
	px(14, 6, a)
	line(8, 8, 4, 14, WOOD)
	line(8, 8, 12, 14, WOOD)
	line(8, 8, 8, 14, WOOD)


func _s_barrier(p: Color, a: Color) -> void:
	ring(7.5, 7.5, 6.8, 5.2, p)
	poly([Vector2(7.5, 4), Vector2(10.5, 7.5), Vector2(7.5, 11), Vector2(4.5, 7.5)], a)


func _s_shadow(p: Color, a: Color) -> void:
	disk(9, 4, 2.4, p)
	poly([Vector2(7, 7), Vector2(12, 7), Vector2(13, 15), Vector2(6, 15)], p)
	line(1, 8, 4, 8, a)
	line(2, 11, 5, 11, a)
	line(1, 14, 4, 14, a)


func _s_pulse(p: Color, a: Color) -> void:
	ring(7.5, 7.5, 7.0, 5.8, p)
	ring(7.5, 7.5, 4.2, 3.0, p)
	disk(7.5, 7.5, 1.4, a)


func _s_chevrons(p: Color, a: Color) -> void:
	for off in [0, 6]:
		line(2 + off, 2, 7 + off, 8, p, 2)
		line(7 + off, 8, 2 + off, 14, p, 2)
	px(14, 8, a)


func _s_shard(p: Color, a: Color) -> void:
	poly([Vector2(8, 0.5), Vector2(13, 6), Vector2(10, 15), Vector2(5, 15), Vector2(3, 6)], p)
	line(8, 2, 7, 13, p.lightened(0.45))
	px(10, 6, a)


func _s_key(p: Color, a: Color) -> void:
	ring(5, 5.5, 4.0, 1.9, p)
	line(8, 8, 14, 14, p, 2)
	rect(11, 13, 2, 2, p)
	rect(13, 11, 2, 2, p)
	px(5, 3, a)
