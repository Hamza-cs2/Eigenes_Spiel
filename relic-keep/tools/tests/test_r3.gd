extends TestCase
## R3: Bone Revenant (reassembles once, heavy/slam kill is permanent), crumbling platform, decorator.

const REVENANT := preload("res://scenes/enemies/bone_revenant.tscn")
const CRUMBLE := preload("res://scenes/hazards/crumbling_platform.tscn")


func _floor(at: Vector2) -> StaticBody2D:
	var f := StaticBody2D.new()
	f.collision_layer = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(800, 20)
	cs.shape = r
	f.add_child(cs)
	f.position = at
	add_child(f)
	return f


func _hit(e: Enemy, amount: int, heavy: bool) -> void:
	var info := DamageInfo.new()
	info.amount = amount
	info.is_heavy = heavy
	info.origin = e.global_position + Vector2(-10, 0)
	e.hurtbox.hurt.emit(info)


func _revenant(at: Vector2) -> BoneRevenantEnemy:
	var r: BoneRevenantEnemy = REVENANT.instantiate()
	r.position = at
	r.reassemble_time = 1.0
	r.coin_drop = Vector2i.ZERO
	r.key_drop_chance = 0.0
	r.health_orb_chance = 0.0
	add_child(r)
	return r


func run() -> void:
	var base := Vector2(9000, 0)
	var fl := _floor(base + Vector2(0, 10))
	# --- reassembles once
	var a := _revenant(base)
	await wait(0.2)
	check(a.max_hp == 36, "revenant 36 hp")
	_hit(a, 999, false)
	check(a.collapsed and not a.dead and a.pile.visible and not a.sprite.visible, "light kill -> bone pile")
	_hit(a, 999, false)
	check(a.collapsed and not a.dead, "light hits on the pile do nothing")
	await wait(1.2)
	check(not a.collapsed and not a.dead and a.hp == 18, "reassembles with 50%% hp (%d)" % a.hp)
	_hit(a, 999, false)
	check(a.dead and not a.collapsed, "second death is final")
	# --- heavy kill is permanent
	var b := _revenant(base + Vector2(100, 0))
	await wait(0.2)
	_hit(b, 999, true)
	check(b.dead and not b.collapsed, "heavy kill destroys for good")
	await wait(1.2)
	check(not is_instance_valid(b) or b.dead, "heavy-killed revenant stays dead")
	# --- heavy on the pile
	var c := _revenant(base + Vector2(200, 0))
	await wait(0.2)
	_hit(c, 999, false)
	_hit(c, 1, true)
	check(c.dead, "heavy hit smashes the bone pile")
	# --- slam counts as final blow
	var d := _revenant(base + Vector2(-200, 0))
	await wait(0.2)
	var pl: Player = load("res://scenes/player/player.tscn").instantiate()
	pl.position = base + Vector2(-300, 0)
	add_child(pl)
	await wait(0.1)
	pl.is_slamming = true
	var si := DamageInfo.new()
	si.amount = 999
	si.source = pl
	si.origin = pl.global_position
	d.hurtbox.hurt.emit(si)
	pl.is_slamming = false
	check(d.dead and not d.collapsed, "ground slam kill destroys for good")
	pl.queue_free()
	for e in [a, b, c, d]:
		if is_instance_valid(e):
			e.queue_free()
	fl.queue_free()
	# --- crumbling platform
	var cp: CrumblingPlatform = CRUMBLE.instantiate()
	cp.position = base + Vector2(0, -200)
	add_child(cp)
	check(cp.collision_layer == 64, "crumbling platform on layer 7")
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = cp.position + Vector2(0, -20)
	add_child(p)
	await wait(0.4)
	check(p.is_on_floor() and absf(p.global_position.y - cp.global_position.y) < 2.0, "player stands on the platform")
	check(cp.state == CrumblingPlatform.State.SHAKING, "platform shakes under the player")
	await wait(0.3)
	check(cp.state == CrumblingPlatform.State.SHAKING, "still holds before 0.5 s")
	await wait(0.4)
	check(cp.state == CrumblingPlatform.State.FALLEN and cp.shape.disabled, "platform falls after 0.5 s")
	await wait(0.2)
	check(p.global_position.y > cp.global_position.y + 4.0, "player falls through")
	p.queue_free()
	await wait(3.6)
	check(cp.state == CrumblingPlatform.State.IDLE and not cp.shape.disabled, "platform respawns after 4 s")
	cp.queue_free()
	# --- decorator: replaces 30% of platform tiles
	var found := false
	for f in DirAccess.get_files_at("res://scenes/rooms/templates/"):
		f = f.trim_suffix(".remap")
		if not f.ends_with(".tscn"):
			continue
		var room := (load("res://scenes/rooms/templates/" + f) as PackedScene).instantiate() as RoomTemplate
		if room == null:
			continue
		room.position = base + Vector2(0, 2000)
		add_child(room)
		var t := room.get_tiles()
		var before := t.get_used_cells().filter(func(c: Vector2i) -> bool: return t.get_cell_atlas_coords(c).x == 2).size()
		if before < 4:
			room.queue_free()
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var pieces := CrumbleDecorator.replace_in_room(room, 0.3, rng)
		var after := t.get_used_cells().filter(func(c: Vector2i) -> bool: return t.get_cell_atlas_coords(c).x == 2).size()
		check(pieces.size() == roundi(before * 0.3) and after == before - pieces.size(),
				"decorator swaps 30%% of platforms (%d of %d)" % [pieces.size(), before])
		var piece := pieces[0]
		var cell := t.local_to_map(t.to_local(piece.global_position + Vector2(0, 8)))
		check(t.get_cell_source_id(cell) == -1, "crumbling piece sits on the removed tile cell")
		room.queue_free()
		found = true
		break
	check(found, "found a template with platforms")
	var oss := RegionData.by_id("ossuary")
	check(oss.enemy_weights.has("bone_revenant") and oss.decorator_script != null, "ossuary has revenant + crumble decorator")
	check(RoomTemplate.ENEMY_SCENES.has("bone_revenant"), "bone_revenant in ENEMY_SCENES")
