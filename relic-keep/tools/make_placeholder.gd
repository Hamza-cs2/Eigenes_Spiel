class_name PlaceholderMaker
extends RefCounted
## Generates labeled solid-color placeholder PNGs (pow2 sizes only).
## Static use:  PlaceholderMaker.make_png("res://assets/sprites/items/gem.png", 16, 16, Color.CYAN, "gem")
##              PlaceholderMaker.make_sheet(path, 16, 16, 4, Color.RED, "slash")  -> (4*16)x16 sheet
## CLI: godot --headless --path . res://tools/make_placeholder.tscn -- --out=res://assets/sprites/items/gem.png --w=16 --h=16 --color=ff8800 --label=gem [--frames=4]


static func is_pow2(n: int) -> bool:
	return n > 0 and (n & (n - 1)) == 0


## Returns OK or an error code; sheet width = frame_w * frames must be pow2 too.
static func make_sheet(path: String, frame_w: int, frame_h: int, frames: int, color: Color, label: String = "") -> Error:
	var w := frame_w * frames
	if frames < 1 or not is_pow2(frame_w) or not is_pow2(frame_h) or not is_pow2(w):
		push_error("PlaceholderMaker: sizes must be powers of 2 (frame %dx%d, frames %d, sheet %dx%d)" % [frame_w, frame_h, frames, w, frame_h])
		return ERR_INVALID_PARAMETER
	var img := Image.create(w, frame_h, false, Image.FORMAT_RGBA8)
	for f in frames:
		var shade := 1.0 - 0.12 * (f % 3)
		var c := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		img.fill_rect(Rect2i(f * frame_w, 0, frame_w, frame_h), c)
		var border := c.darkened(0.5)
		img.fill_rect(Rect2i(f * frame_w, 0, frame_w, 1), border)
		img.fill_rect(Rect2i(f * frame_w, frame_h - 1, frame_w, 1), border)
		img.fill_rect(Rect2i(f * frame_w, 0, 1, frame_h), border)
		img.fill_rect(Rect2i(f * frame_w + frame_w - 1, 0, 1, frame_h), border)
		_draw_label(img, label, Rect2i(f * frame_w + 2, 2, frame_w - 4, frame_h - 4), border)
	var abs_path := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	return img.save_png(abs_path)


static func make_png(path: String, w: int, h: int, color: Color, label: String = "") -> Error:
	return make_sheet(path, w, h, 1, color, label)


## Tiny 3x5 pixel font (A-Z, 0-9 subset) so labels need no font files; unknown chars are skipped.
const _FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
	"Q": "010101101111011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111",
	"0": "111101101101111", "1": "010110010010111", "2": "110001010100111", "3": "110001010001110",
	"4": "101101111001001", "5": "111100110001110", "6": "011100111101111", "7": "111001010010010",
	"8": "111101111101111", "9": "111101111001110",
}


static func _draw_label(img: Image, label: String, area: Rect2i, color: Color) -> void:
	var x := area.position.x
	var y := area.position.y
	for ch in label.to_upper():
		if not _FONT.has(ch):
			continue
		if x + 3 > area.end.x or y + 5 > area.end.y:
			break
		var bits: String = _FONT[ch]
		for i in 15:
			if bits[i] == "1":
				img.set_pixel(x + i % 3, y + i / 3, color)
		x += 4
