class_name EnemySystem
extends Node3D
## Everything the enemy needs, to be dropped into any level: where he can walk, his patrol
## tiles, and himself. He starts where this node stands. The rest is worked out from the level.
## See docs/enemy_system.md for what a level has to provide.

## Size of a patrol tile in metres. Lining it up with the rooms works best.
@export var tile_size := 2.0
## The part of the level with patrol tiles, as X and Z in the world. Empty covers all of it.
@export var patrol_area := Rect2()
## The part of the level he can walk in at all. Empty covers all of it.
@export var walk_area := AABB()

@onready var walkable: Walkable = $Walkable
@onready var grid: PatrolGrid = $PatrolGrid
@onready var stalker: Stalker = $Stalker


func _ready() -> void:
	walkable.area = walk_area
	grid.block_size = tile_size
	grid.area = patrol_area
	if OS.is_debug_build():
		grid.surveyed.connect(_look_for_mistakes, CONNECT_ONE_SHOT)


func _look_for_mistakes() -> void:
	if not get_tree().get_first_node_in_group(&"player"):
		push_warning("Enemy system: the level has no player.")
	if grid.reachable.count(1) < 2:
		push_warning("Enemy system: the enemy can't walk anywhere. Is he standing on a floor "
				+ "that has collision on layer 1?")
