class_name RouteData
extends Resource
## Run route (data/run/route.tres): per act first region, normal pool, hard region, boss scene.

const PATH := "res://data/run/route.tres"
const OPTION_COUNT := 2

## Index 0 = act 1.
@export var acts: Array[ActRoute] = []

static var _cache: RouteData


static func get_default() -> RouteData:
	if _cache == null:
		_cache = load(PATH) as RouteData
	return _cache


func act_route(act: int) -> ActRoute:
	return acts[clampi(act - 1, 0, acts.size() - 1)]


func first_region(act: int) -> String:
	return act_route(act).first_region


func hard_region(act: int) -> String:
	return act_route(act).hard_region


## Up to `count` pool regions of `act` not in `visited`. If none are left, any pool region (never empty).
func options(act: int, visited: Array, count := OPTION_COUNT, rng: RandomNumberGenerator = null) -> Array[String]:
	var pool: Array[String] = []
	for id in act_route(act).normal_pool:
		if not visited.has(id):
			pool.append(id)
	if pool.is_empty():
		pool.assign(act_route(act).normal_pool)
	if rng:
		for i in range(pool.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t := pool[i]
			pool[i] = pool[j]
			pool[j] = t
	return pool.slice(0, count)


## Exit options for a level. Boss stage: next act's 2 options + its hard region (empty after the final boss).
func exit_options(act: int, act_level: int, visited: Array, rng: RandomNumberGenerator = null) -> Array[String]:
	if act_level >= GameState.ACT_LENGTH:
		if act >= acts.size():
			return []
		var out := options(act + 1, [], OPTION_COUNT, rng)
		if hard_region(act + 1) != "":
			out.append(hard_region(act + 1))
		return out
	return options(act, visited, OPTION_COUNT, rng)
