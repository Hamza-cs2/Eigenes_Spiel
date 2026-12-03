extends Node
## Runner for make_placeholder.tscn. Args after "--": --out= --w= --h= --color=RRGGBB --label= [--frames=N]

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1] if p.size() > 1 else ""
	if not a.has("out") or not a.has("w") or not a.has("h"):
		printerr("usage: -- --out=res://assets/sprites/x/y.png --w=16 --h=16 [--color=RRGGBB] [--label=txt] [--frames=1]")
		get_tree().quit(1)
		return
	var err := PlaceholderMaker.make_sheet(a["out"], int(a["w"]), int(a["h"]), int(a.get("frames", "1")), Color.from_string(a.get("color", "888888"), Color.GRAY), a.get("label", ""))
	print("make_placeholder: ", a["out"], " -> ", error_string(err))
	get_tree().quit(0 if err == OK else 1)
