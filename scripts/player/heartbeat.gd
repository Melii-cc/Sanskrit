class_name Heartbeat
extends Node
## In a locker, the player hears their own heart while the enemy is around, and faster once he is close.

const FAR_TILES := 5
const NEAR_TILES := 2
const FAR_GAP := 1.05  ## Seconds between two beats.
const NEAR_GAP := 0.6
const FAR_LOUDNESS := 0.5
const NEAR_LOUDNESS := 0.85

var tiles := PatrolGrid.UNRELATED  ## How far away he is.

var _wait := 0.0

@onready var _player: Player = get_parent()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if not _player.hiding_place():
		return
	tiles = _tiles_to_enemy()
	if tiles <= FAR_TILES and _wait <= 0.0:
		var is_near := tiles <= NEAR_TILES
		_wait = NEAR_GAP if is_near else FAR_GAP
		Sounds.play_flat(&"heartbeat", NEAR_LOUDNESS if is_near else FAR_LOUDNESS)


func _tiles_to_enemy() -> int:
	var enemy := get_tree().get_first_node_in_group(&"stalker") as Node3D
	var grid := get_tree().get_first_node_in_group(&"patrol_grid") as PatrolGrid
	if not enemy or not grid or not grid.is_known:
		return PatrolGrid.UNRELATED
	return PatrolGrid.steps_between(grid.place_at(enemy.global_position), grid.place_at(_player.global_position))
