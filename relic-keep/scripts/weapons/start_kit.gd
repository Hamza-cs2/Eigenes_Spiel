class_name StartKit
extends Resource
## S1: one start-kit option (edit them all in data/run/start_kits.tres).
## At run start one weapon is picked at random from each non-empty pool.

@export var id := ""
## Relative chance of this kit vs. the others.
@export var weight := 1.0
## Main-hand weapons (1H or 2H). Empty = keep the default (Rusty Sword).
@export var main_pool: Array[WeaponData] = []
## Off-hand items (OFF_HAND type). Ignored when the main weapon is two-handed.
@export var off_pool: Array[WeaponData] = []
