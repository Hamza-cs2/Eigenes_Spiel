class_name ActRoute
extends Resource
## Route of one act (see RouteData).

## Region id of the act's first level ("" = chosen at the previous boss exit).
@export var first_region := ""
## Normal regions; each exit offers 2 of them not yet visited this act.
@export var normal_pool: Array[String] = []
## Hard twist region id (is_hard in its RegionData).
@export var hard_region := ""
## Boss scene path (placeholder: all acts use the Keeper for now).
@export_file("*.tscn") var boss_scene := ""
