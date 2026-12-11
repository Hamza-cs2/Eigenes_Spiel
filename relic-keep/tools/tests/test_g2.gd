extends TestCase
## G2: every enemy / boss / NPC has an AnimatedSprite2D (pow2 sheet, fixed row layout) driven by
## EnemyAnimator; state changes switch the animation; merchant is bigger and has a decorative stall.

const ENEMY_DIR := "res://scenes/enemies/"
const ENEMY_ANIMS: Array[StringName] = [&"idle", &"telegraph", &"attack", &"hurt", &"death"]
const BOSSES := {"warden": 64, "keeper": 64, "frost_colossus": 64, "ash_king": 128}
const NPCS := {
	"res://scenes/npc/old_keeper.tscn": 32,
	"res://scenes/hub/blacksmith.tscn": 32,
	"res://scenes/hub/collector.tscn": 32,
	"res://scenes/items/merchant.tscn": 64,
}


func run() -> void:
	_check_enemy_scenes()
	_check_npc_scenes()
	_check_stall()
	_check_walker_states()
	_check_special_states()
	await _check_live()


func _frame_size(frames: SpriteFrames, anim: StringName) -> Vector2:
	var tex := frames.get_frame_texture(anim, 0)
	return tex.get_size() if tex else Vector2.ZERO


func _is_pow2(v: int) -> bool:
	return v > 0 and (v & (v - 1)) == 0


func _check_enemy_scenes() -> void:
	var n := 0
	for f in DirAccess.get_files_at(ENEMY_DIR):
		f = f.trim_suffix(".remap")
		if not f.ends_with(".tscn"):
			continue
		var id := f.get_basename()
		var e := (load(ENEMY_DIR + f) as PackedScene).instantiate()
		if not e is Enemy:
			e.free()
			continue
		n += 1
		var spr := e.get_node_or_null("Sprite") as AnimatedSprite2D
		check(spr != null and spr.sprite_frames != null, "G2 %s: Sprite is an AnimatedSprite2D with SpriteFrames" % id)
		check(e.get_node_or_null("Animator") is EnemyAnimator, "G2 %s: has EnemyAnimator child" % id)
		if spr and spr.sprite_frames:
			var fr := spr.sprite_frames
			var missing: Array[String] = []
			for a in ENEMY_ANIMS:
				if not fr.has_animation(a) or fr.get_frame_count(a) < 2 and a != &"hurt":
					missing.append(str(a))
			var flies: bool = e.get("uses_gravity") == false
			var move_anim := &"fly" if flies else &"walk"
			if not fr.has_animation(move_anim):
				missing.append(str(move_anim))
			check(missing.is_empty(), "G2 %s: has all animations (missing %s)" % [id, missing])
			var size := _frame_size(fr, &"idle")
			var want: int = BOSSES.get(id, 64 if id == "brute" else 32)
			check(size == Vector2(want, want), "G2 %s: frame %s, expected %d" % [id, size, want])
			var sheet := (fr.get_frame_texture(&"idle", 0) as AtlasTexture).atlas
			check(_is_pow2(sheet.get_width()) and _is_pow2(sheet.get_height()), "G2 %s: sheet is pow2" % id)
			var cat := "bosses" if BOSSES.has(id) else "enemies"
			check(sheet.resource_path == "res://assets/sprites/%s/%s.png" % [cat, id], "G2 %s: sheet at the documented path (%s)" % [id, sheet.resource_path])
			check(not fr.get_animation_loop(&"death"), "G2 %s: death does not loop" % id)
		e.free()
	check(n >= 17, "G2: checked %d enemy/boss scenes" % n)


func _check_npc_scenes() -> void:
	for path: String in NPCS:
		var npc := (load(path) as PackedScene).instantiate()
		var spr := npc.get_node_or_null("Sprite") as AnimatedSprite2D
		var ok := spr != null and spr.sprite_frames != null
		check(ok, "G2 NPC %s: AnimatedSprite2D with frames" % path.get_file())
		check(npc.get_node_or_null("Animator") is EnemyAnimator, "G2 NPC %s: has Animator" % path.get_file())
		if ok:
			check(spr.sprite_frames.has_animation(&"idle") and spr.sprite_frames.has_animation(&"talk"),
					"G2 NPC %s: idle + talk" % path.get_file())
			var want: int = NPCS[path]
			check(_frame_size(spr.sprite_frames, &"idle") == Vector2(want, want), "G2 NPC %s: %dx%d frames" % [path.get_file(), want, want])
		npc.free()


func _check_stall() -> void:
	var m := (load("res://scenes/items/merchant.tscn") as PackedScene).instantiate()
	var stall := m.get_node_or_null("Stall")
	check(stall != null and stall.scene_file_path == "res://scenes/items/merchant_stall.tscn", "G2: merchant has its stall (own scene)")
	if stall:
		var spr := stall.get_node_or_null("Sprite") as Sprite2D
		check(spr != null and spr.texture != null and spr.texture.resource_path == "res://assets/sprites/props/merchant_stall.png",
				"G2: stall sprite from assets/sprites/props/merchant_stall.png")
		check(stall.find_children("*", "CollisionObject2D", true, false).is_empty() and not stall is CollisionObject2D,
				"G2: stall is decorative (no collision)")
		check(stall.get_index() < m.get_node("Sprite").get_index(), "G2: stall is drawn behind the merchant")
		if spr and spr.texture:
			var bottom := spr.position.y + spr.texture.get_height() / 2.0
			check(absf(bottom) <= 1.0, "G2: stall stands on the merchant's floor line (bottom %.1f)" % bottom)
	m.free()


## Spawns a scene with processing disabled so only our state changes drive the animator.
func _frozen(path: String, at: Vector2) -> Node2D:
	var e := (load(path) as PackedScene).instantiate() as Node2D
	e.position = at
	e.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(e)
	return e


func _step(e: Node) -> StringName:
	var a := e.get_node("Animator") as EnemyAnimator
	a._physics_process(1.0 / 60.0)
	return (e.get_node("Sprite") as AnimatedSprite2D).animation


func _check_walker_states() -> void:
	var w := _frozen("res://scenes/enemies/walker.tscn", Vector2(9100, 0)) as MeleeEnemy
	w.velocity = Vector2.ZERO
	check(_step(w) == &"idle", "G2 walker: idle when standing")
	w.velocity = Vector2(40, 0)
	check(_step(w) == &"walk", "G2 walker: walk when moving")
	w.velocity = Vector2.ZERO
	w.attacking = true
	check(_step(w) == &"telegraph", "G2 walker: telegraph during windup")
	w.attack_hitbox.active = true
	check(_step(w) == &"attack", "G2 walker: attack when the hitbox is out")
	w.attack_hitbox.active = false
	w.attacking = false
	var info := DamageInfo.new()
	info.amount = 1
	info.origin = w.global_position + Vector2(-10, 0)
	w.hurtbox.hurt.emit(info)
	check(_step(w) == &"hurt", "G2 walker: hurt after a hit")
	check(w.sprite.modulate.r > 1.0, "G2 walker: hurt flash still tints the sprite")
	w.dead = true
	check(_step(w) == &"death", "G2 walker: death when dead")
	w.queue_free()


func _check_special_states() -> void:
	var f := _frozen("res://scenes/enemies/flyer.tscn", Vector2(9200, -40))
	f.velocity = Vector2(30, 10)
	check(_step(f) == &"fly", "G2 flyer: fly when moving")
	f.set("_swoop_left", 0.5)
	check(_step(f) == &"attack", "G2 flyer: attack while swooping")
	f.queue_free()
	var s := _frozen("res://scenes/enemies/clockwork_sentry.tscn", Vector2(9300, 0))
	s.set("state", 1)
	check(_step(s) == &"telegraph", "G2 sentry: TELEGRAPH -> telegraph")
	s.set("state", 2)
	check(_step(s) == &"attack", "G2 sentry: FIRING -> attack")
	s.queue_free()
	var ar := _frozen("res://scenes/enemies/archer.tscn", Vector2(9400, 0))
	ar.set("shooting", true)
	check(_step(ar) == &"telegraph", "G2 archer: telegraph while drawing")
	ar.set("shooting", false)
	check(_step(ar) == &"attack", "G2 archer: attack when the arrow leaves")
	ar.queue_free()
	var b := _frozen("res://scenes/enemies/warden.tscn", Vector2(9500, 0)) as BossEnemy
	b.busy = true
	b.sprite.modulate = Color(2.0, 0.7, 0.7)
	check(_step(b) == &"telegraph", "G2 boss: telegraph during the windup glow")
	b.sprite.modulate = Color.WHITE
	check(_step(b) == &"attack", "G2 boss: attack after the windup")
	b.busy = false
	b.queue_free()
	var npc := _frozen("res://scenes/npc/old_keeper.tscn", Vector2(9600, 0))
	check(_step(npc) == &"idle", "G2 NPC: idle")
	(npc.get_node("BarkLabel") as CanvasItem).visible = true
	check(_step(npc) == &"talk", "G2 NPC: talk while speaking")
	npc.queue_free()
	var m := _frozen("res://scenes/items/merchant.tscn", Vector2(9700, 0))
	(m.get_node("Speech") as CanvasItem).visible = true
	check(_step(m) == &"talk", "G2 merchant: talk while greeting")
	m.queue_free()


func _check_live() -> void:
	var w := (load("res://scenes/enemies/walker.tscn") as PackedScene).instantiate() as Enemy
	w.position = Vector2(9800, -20)
	w.coin_drop = Vector2i.ZERO
	w.key_drop_chance = 0.0
	w.health_orb_chance = 0.0
	add_child(w)
	await wait(0.2)
	check(w.sprite.is_playing(), "G2 live: sprite animation plays")
	check(w.sprite.flip_h == (w.facing < 0), "G2 live: sprite flips with facing")
	w.queue_free()
	await wait(0.05)
