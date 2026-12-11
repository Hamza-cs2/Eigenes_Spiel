extends TestCase
## QA: for every enemy scene, the visible sprite pixels must match the physics body and hurtbox:
## - sprite's lowest opaque pixel == body bottom (feet on the floor, not sunk / floating), ±2 px
## - the hurtbox covers most of the visible sprite (what you see is what you can hit)
## Catches "enemy sunk in the floor" and "can't hit the top half" bugs from mismatched placeholders.

const DIR := "res://scenes/enemies/"
const FEET_TOLERANCE := 2.0
const MIN_HURT_COVER := 0.7 # hurtbox height/width must cover >= 70% of the visible sprite


func run() -> void:
	var checked := 0
	for f in DirAccess.get_files_at(DIR):
		f = f.trim_suffix(".remap")
		if not f.ends_with(".tscn"):
			continue
		var scene := load(DIR + f) as PackedScene
		var root := scene.instantiate()
		if not root is Enemy:
			root.free()
			continue
		_check(f, root)
		checked += 1
		root.free()
	check(checked >= 5, "QA geometry: checked %d enemy scenes" % checked)


func _check(f: String, e: Node) -> void:
	var spr := e.get_node_or_null("Sprite") as Node2D
	var body_shape := e.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var hurt_shape := e.get_node_or_null("Hurtbox/CollisionShape2D") as CollisionShape2D
	if spr is AnimatedSprite2D: # G2: measure frame 0 of "idle"
		var frames := (spr as AnimatedSprite2D).sprite_frames
		if frames and frames.has_animation(&"idle"):
			var s2 := Sprite2D.new()
			s2.texture = frames.get_frame_texture(&"idle", 0)
			s2.position = spr.position
			s2.scale = spr.scale
			s2.offset = (spr as AnimatedSprite2D).offset
			s2.centered = (spr as AnimatedSprite2D).centered
			e.add_child(s2)
			spr = s2
	if not spr is Sprite2D or (spr as Sprite2D).texture == null or body_shape == null:
		check(false, "QA geometry %s: needs Sprite (with texture) + CollisionShape2D" % f)
		return
	var vis := _visible_rect(spr as Sprite2D)
	var body := _shape_rect(body_shape)
	var flies: bool = not e.get("uses_gravity")
	if not flies:
		check(absf(vis.end.y - body.end.y) <= FEET_TOLERANCE,
			"QA geometry %s: sprite feet at %.1f, body bottom at %.1f (sunk/floating)" % [f, vis.end.y, body.end.y])
	if hurt_shape:
		var hurt := _shape_rect(hurt_shape).intersection(vis)
		check(hurt.size.y >= vis.size.y * MIN_HURT_COVER and hurt.size.x >= vis.size.x * MIN_HURT_COVER,
			"QA geometry %s: hurtbox covers %.0fx%.0f of a %.0fx%.0f sprite" % [f, hurt.size.x, hurt.size.y, vis.size.x, vis.size.y])


## Opaque pixels of the sprite in the root's coordinate space.
func _visible_rect(spr: Sprite2D) -> Rect2:
	var img := spr.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var used := Rect2(img.get_used_rect())
	var frame_size := Vector2(img.get_size()) / Vector2(spr.hframes, spr.vframes)
	var origin := spr.offset - (frame_size / 2.0 if spr.centered else Vector2.ZERO)
	var r := Rect2(origin + used.position, used.size)
	if spr.hframes > 1 or spr.vframes > 1:
		r = Rect2(origin, frame_size) # sheets: assume the whole frame
	return Rect2(spr.position + r.position * spr.scale.abs(), r.size * spr.scale.abs())


func _shape_rect(cs: CollisionShape2D) -> Rect2:
	var r := cs.shape.get_rect()
	var parent_pos := Vector2.ZERO
	if cs.get_parent() is Node2D and not cs.get_parent() is Enemy:
		parent_pos = (cs.get_parent() as Node2D).position
	return Rect2(parent_pos + cs.position + r.position * cs.scale.abs(), r.size * cs.scale.abs())
