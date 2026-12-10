class_name CodexBook
extends RefCounted
## M6/L2: lifetime codex progress, stored as arrays in MetaState.flags (saved with meta.json):
##  "codex_seen" (relic/weapon/skill ids picked up or equipped), "lore_notes" (collected note ids),
##  "regions_visited" (region ids ever entered).

const SEEN_FLAG := &"codex_seen"
const LORE_FLAG := &"lore_notes"
const REGIONS_FLAG := &"regions_visited"


static func ids(flag: StringName) -> Array:
	var v: Variant = MetaState.get_flag(flag, [])
	return v if v is Array else []


static func has(flag: StringName, id: Variant) -> bool:
	return ids(flag).has(String(id))


## Adds `id` to the list (and saves). False if it was already there.
static func add(flag: StringName, id: Variant) -> bool:
	var s := String(id)
	if s == "" or has(flag, s):
		return false
	var list := ids(flag).duplicate()
	list.append(s)
	MetaState.set_flag(flag, list)
	return true


static func mark_seen(item: Resource) -> void:
	if item:
		add(SEEN_FLAG, ItemDB.item_id(item))


static func is_seen(id: StringName) -> bool:
	return has(SEEN_FLAG, id)


static func collect_note(id: StringName) -> bool:
	return add(LORE_FLAG, id)


static func has_note(id: StringName) -> bool:
	return has(LORE_FLAG, id)


static func mark_region(id: String) -> void:
	add(REGIONS_FLAG, id)


static func region_visited(id: String) -> bool:
	return has(REGIONS_FLAG, id)
