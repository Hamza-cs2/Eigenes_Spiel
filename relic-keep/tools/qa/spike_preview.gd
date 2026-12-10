extends Node2D
## Visual check: floor + spike trap; saves /tmp/spike_{hidden,warning,up}.png then quits.

func _ready() -> void:
	var floor_rect := ColorRect.new()
	floor_rect.color = Color(0.35, 0.3, 0.25)
	floor_rect.position = Vector2(0, 0)
	floor_rect.size = Vector2(64, 24)
	add_child(floor_rect)
	var t: SpikeTrap = load("res://scenes/hazards/spike_trap.tscn").instantiate()
	t.position = Vector2(32, 0)
	add_child(t)
	var cam := Camera2D.new()
	cam.position = Vector2(32, 0)
	cam.zoom = Vector2(8, 8)
	add_child(cam)
	await get_tree().process_frame
	for st in [["hidden", SpikeTrap.State.HIDDEN], ["warning", SpikeTrap.State.WARNING], ["up", SpikeTrap.State.UP]]:
		t._t = 100.0
		t._set_state(st[1])
		await get_tree().create_timer(0.25 if st[0] != "warning" else 0.1).timeout
		t._t = 100.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/spike_%s.png" % st[0])
	get_tree().quit()
