extends TestCase
## S0.2: proves feature-test discovery works.


func run() -> void:
	check(runner != null, "feature tests are discovered and run")
	check(not ResourceLoader.exists("res://scenes/rooms/combat_room.tscn"), "old placeholder scenes are deleted")
