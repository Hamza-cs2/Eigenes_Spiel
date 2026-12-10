class_name ManaRegen
extends Node
## Child of the Player (K6): regenerates MP while a run is active and the game is not paused.


func _process(delta: float) -> void:
	if not GameState.run_active or get_tree().paused:
		return
	if GameState.mp < GameState.get_max_mp():
		GameState.set_mp(GameState.mp + Balance.get_default().mp_regen_per_sec * GameState.get_stat("mp_regen") * delta)
