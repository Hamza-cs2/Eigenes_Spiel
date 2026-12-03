class_name TestCase
extends Node
## Base class for feature tests. One file per task: tools/tests/test_<task_id>.gd (this base file is not run)
## Override run(). Use check() and wait(). Free anything you spawn.
##
## Example:
##   extends TestCase
##   func run() -> void:
##       var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
##       add_child(e)
##       await wait(0.2)
##       check(e.hp == e.max_hp, "walker spawns with full hp")
##       e.queue_free()

var runner: Node


func run() -> void:
	pass


func check(cond: bool, msg: String) -> void:
	runner.check(cond, msg)


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, true).timeout
