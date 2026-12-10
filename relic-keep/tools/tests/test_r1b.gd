extends TestCase
## R1b: spike trap readability - permanent slot, clipped rising spikes.

func run() -> void:
	var t: SpikeTrap = load("res://scenes/hazards/spike_trap.tscn").instantiate()
	t.position = Vector2(7500, 0)
	add_child(t)
	await wait(0.1)
	t._set_state(SpikeTrap.State.HIDDEN)
	t._t = 100.0
	check(t.slot.visible and t.slot.texture != null, "slot visible when hidden")
	check(not t.sprite.visible, "spikes hidden inside floor when hidden")
	t._set_state(SpikeTrap.State.WARNING)
	t._t = 100.0
	check(t.slot.visible, "slot visible in warning")
	t._set_state(SpikeTrap.State.UP)
	t._t = 100.0
	await wait(0.4)
	check(t.sprite.visible and t.spike_h >= 15.0, "spikes fully up")
	check(t.sprite.position.y + t.sprite.region_rect.size.y <= 0.01, "spikes never extend below floor line")
	check(t.slot.visible, "slot visible when up")
	t.queue_free()
