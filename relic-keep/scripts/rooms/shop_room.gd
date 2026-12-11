@tool
class_name ShopRoom
extends RoomTemplate
## Room template script for merchants (room_type = SHOP).
## Needs: "ShopSlots" (Node2D with Marker2Ds on the floor = one pedestal each) and a "Merchant" Marker2D.
## Slot 1 = common, slot 2 = common/rare, slot 3+ = rare/legendary. No duplicates in one shop.
## W11: shop_weapons_min..max random slots always hold a weapon (priced by GameState.weapon_price);
## the other slots roll weapon/skill/relic as before.

const PEDESTAL := preload("res://scenes/items/shop_pedestal.tscn")
const MERCHANT := preload("res://scenes/items/merchant.tscn")


func _populate_extra() -> void:
	var merchant_marker := get_node_or_null("Merchant") as Marker2D
	if merchant_marker:
		var m := MERCHANT.instantiate()
		m.position = merchant_marker.position
		add_child(m)
	var used: Array[ItemData] = []
	var used_equipment: Array[Resource] = []
	var slots := get_markers("ShopSlots")
	var bal := Balance.get_default()
	var weapon_slots: Array[int] = []
	var order := range(slots.size())
	for k in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var tmp: int = order[k]
		order[k] = order[j]
		order[j] = tmp
	var n_weapons := mini(rng.randi_range(bal.shop_weapons_min, maxi(bal.shop_weapons_min, bal.shop_weapons_max)), slots.size())
	for k in n_weapons:
		weapon_slots.append(order[k])
	for i in slots.size():
		var rarity := ItemData.Rarity.COMMON
		if i == 1 and rng.randf() < 0.5:
			rarity = ItemData.Rarity.RARE
		elif i >= 2:
			rarity = ItemData.Rarity.LEGENDARY if rng.randf() < 0.3 else ItemData.Rarity.RARE
		var roll := rng.randf()
		var equip: Resource = null
		if i in weapon_slots:
			equip = _unused_weapon(rarity, used_equipment)
		elif roll < bal.shop_weapon_chance:
			equip = EquipmentPickup.roll(rarity, rng, "weapon")
		elif roll < bal.shop_weapon_chance + bal.shop_skill_chance:
			equip = EquipmentPickup.roll(rarity, rng, "skill")
		if equip != null and not equip in used_equipment:
			used_equipment.append(equip)
			var ep: ShopPedestal = PEDESTAL.instantiate()
			ep.offer = equip
			ep.price = EquipmentPickup.shop_price(equip)
			ep.position = slots[i].position
			add_child(ep)
			continue
		var item := GameState.roll_item(rarity)
		for tries in 10:
			if not item in used:
				break
			item = GameState.roll_item(rarity)
		used.append(item)
		var p: ShopPedestal = PEDESTAL.instantiate()
		p.offer = item
		p.price = GameState.price_for(rarity)
		p.position = slots[i].position
		add_child(p)


## A weapon of `rarity` (or nearest) not already in this shop; may repeat if the pool is too small.
func _unused_weapon(rarity: ItemData.Rarity, used_equipment: Array[Resource]) -> WeaponData:
	var w := EquipmentPickup.roll_weapon(rarity, rng)
	for tries in 10:
		if w == null or not w in used_equipment:
			break
		w = EquipmentPickup.roll_weapon(rarity, rng)
	if w != null and w in used_equipment:
		for r in 3:
			var alt := EquipmentPickup.roll_weapon(r, rng)
			if alt != null and not alt in used_equipment:
				return alt
	return w
