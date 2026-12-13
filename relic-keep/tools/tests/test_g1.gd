extends TestCase
## G1: player AnimatedSprite2D (32x32 frames, pow2 sheet) driven by PlayerAnimator; state -> animation;
## held weapons, facing flip and i-frame blink still work; collision shapes unchanged.

const ANIMS: Array[StringName] = [&"idle", &"run", &"jump", &"fall", &"land", &"dash", &"attack_1", &"attack_2",
	&"attack_3", &"heavy_windup", &"heavy", &"slam", &"block", &"parry", &"drink", &"hurt", &"death"]
const ORIGIN := Vector2(9000, 9000)


func run() -> void:
	var old_m: WeaponData = GameState.main_hand
	var old_o: WeaponData = GameState.off_hand
	GameState.main_hand = ItemDB.weapon_by_id("rusty_sword")
	GameState.off_hand = null
	var room := Node2D.new()
	add_child(room)
	var floor_body := StaticBody2D.new()
	var fs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(400, 16)
	fs.shape = rect
	floor_body.add_child(fs)
	floor_body.position = ORIGIN + Vector2(0, 8)
	room.add_child(floor_body)
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = ORIGIN + Vector2(0, -2)
	room.add_child(p)
	await wait(0.1)
	_check_sprite(p)
	await _check_mapping(p)
	await _check_live(p)
	room.queue_free()
	GameState.main_hand = old_m
	GameState.off_hand = old_o
	await wait(0.05)


func _check_sprite(p: Player) -> void:
	var spr := p.get_node_or_null("Sprite") as AnimatedSprite2D
	check(spr != null and spr.sprite_frames != null, "G1: player Sprite is an AnimatedSprite2D with SpriteFrames")
	check(p.get_node_or_null("Animator") is PlayerAnimator, "G1: player has a PlayerAnimator child")
	if spr == null or spr.sprite_frames == null:
		return
	var missing: Array[String] = []
	for a in ANIMS:
		if not spr.sprite_frames.has_animation(a) or spr.sprite_frames.get_frame_count(a) < 1:
			missing.append(str(a))
	check(missing.is_empty(), "G1: all player animations exist (missing %s)" % [missing])
	var tex := spr.sprite_frames.get_frame_texture(&"idle", 0) as AtlasTexture
	check(tex != null and tex.get_size() == Vector2(32, 32), "G1: player frames are 32x32")
	if tex:
		var s := tex.atlas.get_size()
		var pow2 := func(v: int) -> bool: return v > 0 and (v & (v - 1)) == 0
		check(pow2.call(int(s.x)) and pow2.call(int(s.y)), "G1: player sheet is pow2 (%s)" % s)
	check(absf(spr.position.y - -16.0) <= 0.5, "G1: sprite feet on the body bottom (pixel snap <= 0.5 px)")
	var body := (p.get_node("CollisionShape2D") as CollisionShape2D).shape as CapsuleShape2D
	check(body != null and is_equal_approx(body.height, 20.0) and is_equal_approx(body.radius, 5.0), "G1: body shape unchanged")
	var hurt := (p.get_node("Hurtbox/CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
	check(hurt != null and hurt.size == Vector2(10, 18), "G1: hurtbox shape unchanged")


func _check_mapping(p: Player) -> void:
	var an := p.get_node("Animator") as PlayerAnimator
	await wait(0.4)
	check(p.is_on_floor(), "G1 test: player stands on the test floor")
	p.velocity = Vector2.ZERO
	check(an.pick_animation() == &"idle", "G1: standing still -> idle (got %s)" % an.pick_animation())
	p.velocity = Vector2(120, 0)
	check(an.pick_animation() == &"run", "G1: moving on the floor -> run")
	p.velocity = Vector2.ZERO
	p.is_dashing = true
	check(an.pick_animation() == &"dash", "G1: dashing -> dash")
	p.is_dashing = false
	p.attacking = true
	var combo: Array[StringName] = []
	for i in 3:
		p.combo_index = i
		combo.append(an.pick_animation())
	check(combo == [&"attack_1", &"attack_2", &"attack_3"], "G1: combo index -> attack_1..3 (got %s)" % [combo])
	p.attacking = false
	p.combo_index = 0
	p.heavy_attacking = true
	p.heavy_charge.emitting = true
	check(an.pick_animation() == &"heavy_windup", "G1: heavy charging -> heavy_windup")
	p.heavy_charge.emitting = false
	check(an.pick_animation() == &"heavy", "G1: heavy strike -> heavy")
	p.heavy_attacking = false
	p.is_slamming = true
	check(an.pick_animation() == &"slam", "G1: slamming -> slam")
	p.is_slamming = false
	p.knockback_time = 0.1
	check(an.pick_animation() == &"hurt", "G1: knocked back -> hurt")
	p.knockback_time = 0.0
	if p.flask:
		p.flask.drinking = true
		check(an.pick_animation() == &"drink", "G1: drinking -> drink")
		p.flask.drinking = false
	p.dead = true
	check(an.pick_animation() == &"death", "G1: dead -> death")
	p.dead = false


func _check_live(p: Player) -> void:
	var spr := p.sprite
	var an := p.get_node("Animator") as PlayerAnimator
	# Real dash: the sprite switches to the dash animation, then back.
	p._start_dash(1.0)
	await wait(0.05)
	check(spr.animation == &"dash" and spr.is_playing(), "G1: live dash plays 'dash' (got %s)" % spr.animation)
	await wait(0.4)
	check(spr.animation != &"dash", "G1: dash animation ends with the dash")
	# Jump: rising in the air.
	p.velocity.y = Player.JUMP_VELOCITY
	await wait(0.05)
	check(an.current == &"jump", "G1: rising -> jump (got %s)" % an.current)
	await wait(0.8)
	# Real hurt: knockback plays 'hurt' and the i-frame blink still toggles the sprite.
	var info := DamageInfo.new()
	info.amount = 1
	info.origin = p.global_position + Vector2(20, 0)
	var hp := GameState.hp
	p._on_hurt(info)
	await wait(0.02)
	check(spr.animation == &"hurt", "G1: getting hit plays 'hurt' (got %s)" % spr.animation)
	var blinked := false
	for i in 20:
		await wait(0.02)
		if not spr.visible:
			blinked = true
	check(blinked, "G1: i-frame blink still hides the sprite")
	GameState.hp = hp
	await wait(0.8)
	# Facing flip + held weapon in the hand.
	p.facing = -1
	await wait(0.05)
	check(spr.flip_h and p.attack_pivot.scale.x < 0.0, "G1: facing left flips the sprite and the weapon pivot")
	var held := p.get_node_or_null("AttackPivot/HeldWeapons") as HeldWeapons
	check(held != null and held.main_sprite.visible, "G1: held weapon still shown")
	p.facing = 1
