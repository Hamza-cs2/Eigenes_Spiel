extends TestCase
## F1: every PNG in the project has power-of-2 width and height; placeholder maker works.


func _collect(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() == "png":
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_collect(dir.path_join(d), out)


func run() -> void:
	var files: Array[String] = []
	_collect("res://", files)
	check(files.size() > 0, "found PNGs")
	for p in files:
		var img := Image.load_from_file(ProjectSettings.globalize_path(p))
		check(img != null and PlaceholderMaker.is_pow2(img.get_width()) and PlaceholderMaker.is_pow2(img.get_height()), "pow2 png: " + p)
	check(not PlaceholderMaker.is_pow2(12) and PlaceholderMaker.is_pow2(16), "is_pow2")
	var tmp := "user://f1_test.png"
	check(PlaceholderMaker.make_sheet(tmp, 16, 16, 4, Color.RED, "ab1") == OK, "pow2 sheet generated")
	var im := Image.load_from_file(ProjectSettings.globalize_path(tmp))
	check(im != null and im.get_size() == Vector2i(64, 16), "sheet is 64x16")
	seed(1)
	check(PlaceholderMaker.make_png(tmp, 12, 16, Color.RED) != OK, "non-pow2 refused")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
