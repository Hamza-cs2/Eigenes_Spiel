class_name BurstEffect
extends CPUParticles2D
## One-shot particle effect (hit sparks, dust, death bursts ...). Plays once when added to the
## tree, then frees itself. Every effect is its own scene in res://scenes/effects/ with this script
## on a CPUParticles2D root (CPU particles = works on every renderer, also Compatibility).
## Spawn them with Effects.spawn(...) - don't instance them by hand.
## Effect scenes use Local Coords = on (the burst stays where it was spawned anyway).

## Extra time after the particles' lifetime before the node is freed.
const FREE_DELAY := 0.1


func _ready() -> void:
	add_to_group(&"vfx") # G4: Effects.spawn caps how many are alive
	one_shot = true
	emitting = true
	restart()
	get_tree().create_timer(lifetime / maxf(speed_scale, 0.01) + FREE_DELAY, false).timeout.connect(queue_free)
