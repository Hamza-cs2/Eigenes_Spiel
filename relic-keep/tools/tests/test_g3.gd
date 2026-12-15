extends TestCase
## G3: every content id has its icon at the predictable path, data `icon` points there, Icons lookup +
## fallback, icons are distinct, world pickups use PickupVisual, exit door region icon, HUD status icons.

const DRAWN: Array[String] = ["weapons", "skills", "relics", "upgrades", "statuses", "pickups", "regions", "perm_upgrades"]


func run() -> void:
	_check_every_id()
	_check_distinct()
	check(Icons.get_icon("relics", "does_not_exist") == Icons.fallback() and Icons.fallback() != null, "unknown id -> fallback icon")
	check(Icons.get_icon("nope", "x") == Icons.fallback(), "unknown kind -> fallback icon")
	var room := Node2D.new()
	room.position = Vector2(7000, 4000)
	add_child(room)
	await _check_pickups(room)
	_check_door(room)
	await _check_status_widget(room)
	room.queue_free()
	await wait(0.05)


func _check_every_id() -> void:
	var bad := 0
	var total := 0
	for kind in Icons.kinds():
		var ids := Icons.ids(kind)
		check(not ids.is_empty(), "%s: has ids" % kind)
		for id in ids:
			total += 1
			var path := Icons.icon_path(kind, id)
			var tex := Icons.get_icon(kind, id)
			var ok := ResourceLoader.exists(path) and tex != null and tex.resource_path == path
			ok = ok and tex.get_width() == tex.get_height() and tex.get_width() in [16, 32]
			var res := Icons.get_data(kind, id)
			if res and "icon" in res:
				ok = ok and res.get("icon") is Texture2D and (res.get("icon") as Texture2D).resource_path == path
			if not ok:
				bad += 1
				check(false, "%s/%s: icon at %s (16/32 px, set in .tres)" % [kind, id, path])
	check(bad == 0 and total > 80, "every id of every kind has its icon (%d ids)" % total)
	var relic: ItemData = ItemDB.relics[0]
	check(relic.icon != null and Icons.of(relic) == relic.icon, "ItemData.icon set + Icons.of(relic)")


func _check_distinct() -> void:
	var seen := {}
	var dupes: Array[String] = []
	var masks := {}
	for kind in DRAWN:
		for id in Icons.ids(kind):
			var img := Icons.get_icon(kind, id).get_image()
			var h := img.get_data().hex_encode().sha256_text()
			if seen.has(h):
				dupes.append("%s=%s" % [id, seen[h]])
			seen[h] = id
			if kind in ["weapons", "relics", "skills"]:
				var m := ""
				for y in img.get_height():
					for x in img.get_width():
						m += "1" if img.get_pixel(x, y).a > 0.0 else "0"
				masks[m] = true
	check(dupes.is_empty(), "every generated icon is unique %s" % [dupes])
	check(masks.size() >= 35, "weapons/relics/skills use distinct silhouettes (%d)" % masks.size())


func _check_visual(v: Node, tex: Texture2D, color: Color, what: String) -> void:
	var pv := v as PickupVisual
	check(pv != null, "%s: uses PickupVisual" % what)
	if pv == null:
		return
	check(pv.texture == tex, "%s: shows its icon" % what)
	check(pv.outline_color.is_equal_approx(color), "%s: outline in rarity colour" % what)
	var mat := pv.material as ShaderMaterial
	check(mat != null and (mat.get_shader_parameter("outline_color") as Color).is_equal_approx(color), "%s: outline shader colour" % what)
	check(absf(pv.texture.get_width() * pv.scale.x - pv.world_size) < 0.01, "%s: scaled to world size" % what)


func _check_pickups(room: Node2D) -> void:
	var rare: ItemData = null
	for r in ItemDB.relics:
		if r.rarity == ItemData.Rarity.RARE:
			rare = r
	var ip: ItemPickup = load("res://scenes/items/item_pickup.tscn").instantiate()
	ip.item = rare
	ip.position = Vector2(-100, -200)
	room.add_child(ip)
	var w := ItemDB.weapon_by_id("war_hammer")
	var ep: EquipmentPickup = load("res://scenes/items/equipment_pickup.tscn").instantiate()
	ep.equipment = w
	ep.position = Vector2(0, -200)
	room.add_child(ep)
	var sk := ItemDB.skill_by_id("fire_bomb")
	var ep2: EquipmentPickup = load("res://scenes/items/equipment_pickup.tscn").instantiate()
	ep2.equipment = sk
	ep2.position = Vector2(60, -200)
	room.add_child(ep2)
	var bp: BlueprintPickup = load("res://scenes/items/blueprint_pickup.tscn").instantiate()
	bp.item_id = &"rapier"
	bp.position = Vector2(120, -200)
	room.add_child(bp)
	var dr: Node2D = load("res://scenes/rooms/defense_relic.tscn").instantiate()
	dr.set("item", rare)
	dr.position = Vector2(200, -200)
	room.add_child(dr)
	await wait(0.05)
	var y0 := (ip.get_node("Icon") as Node2D).position.y
	_check_visual(ip.get_node("Icon"), rare.icon, rare.rarity_color(), "relic pickup")
	_check_visual(ep.get_node("Icon"), Icons.of(w), Icons.rarity_color(w), "weapon pickup")
	_check_visual(ep2.get_node("Icon"), Icons.of(sk), Icons.rarity_color(sk), "skill pickup")
	_check_visual(bp.get_node("Icon"), Icons.get_icon("weapons", "rapier"), bp.blueprint_color, "blueprint pickup")
	_check_visual(dr.get_node("Crystal"), rare.icon, rare.rarity_color(), "defense relic")
	check((ip.get_node("Icon") as Sprite2D).texture != (ep.get_node("Icon") as Sprite2D).texture, "relic and weapon pickups look different")
	for p: Array in [["shard", "res://scenes/items/shard.tscn"], ["key", "res://scenes/items/key_pickup.tscn"]]:
		var lp: Node2D = load(p[1]).instantiate()
		lp.position = Vector2(300, -200)
		lp.set("freeze", true)
		room.add_child(lp)
		await wait(0.02)
		var spr := lp.get_node("Sprite") as PickupVisual
		# Playtest 2: the key on the floor uses its own small 8x8 world sprite (the icon looked too big).
		var want: Texture2D = load("res://assets/sprites/key_world.png") if p[0] == "key" else Icons.get_icon("pickups", p[0])
		check(spr != null and spr.texture == want, "%s uses its pickup sprite via PickupVisual" % p[0])
		lp.queue_free()
	var sp: ShopPedestal = load("res://scenes/items/shop_pedestal.tscn").instantiate()
	sp.offer = rare
	sp.position = Vector2(400, -200)
	room.add_child(sp)
	var lo := y0
	var hi := y0
	for i in 20:
		await wait(0.05)
		var y := (ip.get_node("Icon") as Node2D).position.y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	check(hi - lo > 1.0, "pickup icon bobs (%.2f px)" % (hi - lo))
	_check_visual(sp.get_node("Icon"), rare.icon, rare.rarity_color(), "shop offer")


func _check_door(room: Node2D) -> void:
	var door: ExitDoor = load("res://scenes/rooms/exit_door.tscn").instantiate()
	room.add_child(door)
	check(not door.region_icon.visible, "door: no region icon by default")
	door.set_region_icon(Icons.get_icon("regions", "ossuary"))
	check(door.region_icon.visible and door.region_icon.texture.resource_path == Icons.icon_path("regions", "ossuary"), "door shows region icon")
	door.queue_free()


func _check_status_widget(room: Node2D) -> void:
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	room.add_child(player)
	player.global_position = room.global_position + Vector2(-300, -400)
	player.set_physics_process(false)
	var widget: Node = load("res://scenes/ui/hud_widgets/60_statuses.tscn").instantiate()
	widget.set("target", player)
	add_child(widget)
	await wait(0.05)
	check(not widget.visible, "status widget hidden without statuses")
	var burn := Icons.get_data("statuses", "burn") as StatusData
	player.status.apply(burn)
	await wait(0.05)
	var shown: Array[String] = widget.call("shown_ids")
	check(widget.visible and shown == ["burn"], "status widget shows burn")
	var tr_icon := widget.get_child(0) as TextureRect
	check(tr_icon != null and tr_icon.texture == Icons.get_icon("statuses", "burn"), "status widget uses the burn icon")
	player.status.clear()
	await wait(0.05)
	check(not widget.visible, "status widget hides again")
	widget.queue_free()
	player.queue_free()
