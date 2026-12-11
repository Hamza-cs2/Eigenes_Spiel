class_name StartKits
extends Resource
## S1: all start kits in one file (data/run/start_kits.tres). GameState.apply_start_kit() rolls one per run.

const DEFAULT_PATH := "res://data/run/start_kits.tres"

@export var kits: Array[StartKit] = []


static func get_default() -> StartKits:
	return load(DEFAULT_PATH) as StartKits if ResourceLoader.exists(DEFAULT_PATH) else null


## Weighted random kit (null if none).
func pick_kit(rng: RandomNumberGenerator) -> StartKit:
	var total := 0.0
	for k in kits:
		total += maxf(k.weight, 0.0)
	if total <= 0.0:
		return null
	var roll := rng.randf() * total
	for k in kits:
		roll -= maxf(k.weight, 0.0)
		if roll <= 0.0:
			return k
	return kits[-1]


## {"kit": StartKit, "main": WeaponData or null, "off": WeaponData or null}; empty if there is no kit.
func roll(rng: RandomNumberGenerator) -> Dictionary:
	var kit := pick_kit(rng)
	if kit == null:
		return {}
	var main: WeaponData = _pick(kit.main_pool, rng)
	var off: WeaponData = null
	if main == null or not main.is_two_handed():
		off = _pick(kit.off_pool, rng)
	return {"kit": kit, "main": main, "off": off}


static func _pick(pool: Array[WeaponData], rng: RandomNumberGenerator) -> WeaponData:
	var valid := pool.filter(func(w: WeaponData) -> bool: return w != null)
	return valid[rng.randi_range(0, valid.size() - 1)] if not valid.is_empty() else null
