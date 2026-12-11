class_name ItemTooltip
extends PanelContainer
## U5: tooltip for a weapon (WeaponData), skill (SkillData) or relic (ItemData).
## show_for(res, ref): name, rarity + kind, description and stat lines. If `ref` is set (same kind),
## every stat gets a delta vs `ref`: green = `res` is better, red = worse.
## top_level, so it can live inside a Container (InventoryPanel) without being laid out.

const BETTER := Color(0.4, 0.95, 0.45)
const WORSE := Color(1.0, 0.4, 0.35)
const NEUTRAL := Color(0.85, 0.85, 0.85)
## Stats where a smaller number is better (relic bonuses + skill values).
const LOWER_IS_BETTER: Array[String] = ["dash_cooldown", "skill_cooldown", "s_cooldown", "s_mp"]
## Gap (px) between the tooltip and the entry it belongs to.
@export var gap := 2.0
@export var font_size := 8

var item: Resource = null
var reference: Resource = null

@onready var name_label: Label = %Name
@onready var kind_label: Label = %Kind
@onready var desc_label: Label = %Desc
@onready var vs_label: Label = %Vs
@onready var stats_box: VBoxContainer = %Stats


func _ready() -> void:
	top_level = true
	visible = false


## Fills the tooltip. `ref` = item to compare against (ignored if null, the same, or another kind).
func show_for(res: Resource, ref: Resource = null) -> void:
	item = res
	reference = ref if (ref != null and ref != res and same_kind(res, ref)) else null
	if res == null:
		visible = false
		return
	name_label.text = display_name(res)
	name_label.add_theme_color_override("font_color", rarity_color(res))
	kind_label.text = "%s %s" % [tr("TT_RARITY_%d" % rarity_of(res)), kind_text(res)]
	var desc := str(res.get("description")) if res.get("description") != null else ""
	desc_label.text = tr(desc) if desc != "" else ""
	desc_label.visible = desc != ""
	vs_label.visible = reference != null
	if reference:
		vs_label.text = tr("TT_VS") % display_name(reference)
	for c in stats_box.get_children():
		stats_box.remove_child(c)
		c.queue_free()
	var lines := compare(res, reference)
	if lines.is_empty():
		stats_box.add_child(_label(tr("TT_NO_STATS"), NEUTRAL))
	for l in lines:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_label("%s %s" % [stat_name(l.key), format_value(l.key, l.value)], NEUTRAL))
		if l.has("delta") and not is_zero_approx(l.delta):
			row.add_child(_label(format_delta(l.key, l.delta), BETTER if l.better > 0 else WORSE))
		stats_box.add_child(row)
	visible = true
	reset_size()


## Places the tooltip below `anchor` (above if it doesn't fit), clamped to the viewport.
func place_near(anchor: Control) -> void:
	if anchor == null or not anchor.is_inside_tree():
		return
	reset_size()
	var vp := get_viewport_rect().size
	var r := anchor.get_global_rect()
	var p := Vector2(r.position.x + 16.0, r.end.y + gap)
	if p.y + size.y > vp.y:
		p.y = r.position.y - size.y - gap
	p.x = clampf(p.x, 0.0, maxf(vp.x - size.x, 0.0))
	p.y = clampf(p.y, 0.0, maxf(vp.y - size.y, 0.0))
	global_position = p


func _label(t: String, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", font_size)
	return l


# ---------------------------------------------------------------- static helpers (testable, reusable)

static func same_kind(a: Resource, b: Resource) -> bool:
	return (a is WeaponData and b is WeaponData) or (a is SkillData and b is SkillData) \
			or (a is ItemData and b is ItemData)


static func display_name(res: Resource) -> String:
	if res is ItemData:
		return res.item_name
	return EquipmentPickup.equip_name(res)


static func rarity_of(res: Resource) -> int:
	return res.rarity if res is ItemData else EquipmentPickup.equip_rarity(res)


static func rarity_color(res: Resource) -> Color:
	return res.rarity_color() if res is ItemData else EquipmentPickup.rarity_color(res)


static func kind_text(res: Resource) -> String:
	if res is WeaponData:
		return TranslationServer.translate(["TT_KIND_1H", "TT_KIND_2H", "TT_KIND_OFF", "TT_KIND_RANGED"][res.type])
	if res is SkillData:
		return TranslationServer.translate("TT_KIND_SKILL")
	return TranslationServer.translate("TT_KIND_RELIC")


## Icon of a resource if it has an `icon` Texture2D property (G3 adds it to relics later), else null.
static func icon_of(res: Resource) -> Texture2D:
	if res == null or not ("icon" in res):
		return null
	return res.get("icon") as Texture2D


## Comparable numbers: weapons w_damage/w_heavy/w_speed/w_hits, skills s_cooldown/s_mp, relics their stats.
static func stats_of(res: Resource) -> Dictionary:
	var out := {}
	if res is WeaponData:
		var w: WeaponData = res
		if not w.light_combo.is_empty():
			out["w_damage"] = w.light_combo[0].damage_mult
			out["w_hits"] = float(w.light_combo.size())
		if w.heavy != null:
			out["w_heavy"] = w.heavy.damage_mult
		out["w_speed"] = w.attack_speed_mult
	elif res is SkillData:
		out["s_cooldown"] = res.cooldown
		out["s_mp"] = res.mp_cost
	elif res is ItemData:
		for k in res.stats:
			out[str(k)] = float(res.stats[k])
	return out


## One entry per stat: {key, value} plus {delta, better (1 / -1 / 0)} when `ref` is given.
## Stats only `ref` has are listed with value 0 (you'd lose them).
static func compare(res: Resource, ref: Resource = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if res == null:
		return out
	var a := stats_of(res)
	var b := stats_of(ref) if (ref != null and same_kind(res, ref)) else {}
	var keys: Array = a.keys()
	for k in b:
		if not keys.has(k):
			keys.append(k)
	for k in keys:
		var v: float = a.get(k, 0.0)
		var line := {"key": k, "value": v}
		if not b.is_empty():
			var d: float = v - float(b.get(k, 0.0))
			line["delta"] = d
			var sign_ := 0 if is_zero_approx(d) else (1 if d > 0.0 else -1)
			line["better"] = -sign_ if LOWER_IS_BETTER.has(k) else sign_
		out.append(line)
	return out


static func stat_name(key: String) -> String:
	var tr_key := "TT_STAT_" + key.to_upper()
	var t := TranslationServer.translate(tr_key)
	return key.capitalize() if t == tr_key else t


static func _is_percent(key: String) -> bool:
	return not key.begins_with("w_") and not key.begins_with("s_") and GameState.format_stat(key, 1.0).ends_with("%")


static func format_value(key: String, v: float) -> String:
	match key:
		"w_damage", "w_heavy", "w_speed":
			return "x%s" % str(snappedf(v, 0.01))
		"w_hits", "s_mp":
			return str(roundi(v))
		"s_cooldown":
			return "%ss" % str(snappedf(v, 0.1))
	if _is_percent(key):
		return "%s%d%%" % ["+" if v >= 0.0 else "", roundi(v * 100.0)]
	return "%s%s" % ["+" if v >= 0.0 else "", str(snappedf(v, 0.01))]


static func format_delta(key: String, d: float) -> String:
	var s := "+" if d >= 0.0 else "-"
	var a := absf(d)
	match key:
		"w_hits", "s_mp":
			return "(%s%d)" % [s, roundi(a)]
		"s_cooldown":
			return "(%s%ss)" % [s, str(snappedf(a, 0.1))]
	if _is_percent(key):
		return "(%s%d%%)" % [s, roundi(a * 100.0)]
	return "(%s%s)" % [s, str(snappedf(a, 0.01))]
