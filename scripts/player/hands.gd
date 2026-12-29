class_name Hands
extends Node3D
## Placeholder first-person arms for climbing ladders. Otherwise they rest below the view.
## Each arm's origin is its fist, with the forearm running back along +Z to the elbow.

const LEFT_REST := Vector3(-0.28, -0.6, -0.15)
const RIGHT_REST := Vector3(0.28, -0.6, -0.15)

var _rung_heights := Vector2.INF  ## Current height of the left and right hand on a ladder.

@onready var _left: Node3D = $Left
@onready var _right: Node3D = $Right


func _ready() -> void:
	Viewmodel.prepare(self)
	release()


## Climbs hand over hand near [param y], measured from the ladder's base. Each hand lets go,
## moves to its next rung and takes hold again.
func hold_rungs(ladder: Ladder, y: float, delta: float) -> void:
	var spacing := Ladder.RUNG_SPACING
	var top_rung := floorf(ladder.height / spacing) * spacing
	var goal := Vector2(snappedf(y, spacing * 2.0),
			snappedf(y - spacing, spacing * 2.0) + spacing).clampf(spacing, top_rung)
	if not _rung_heights.is_finite():
		_rung_heights = goal
	_rung_heights = _rung_heights.lerp(goal, 1.0 - exp(-9.0 * delta))
	_hold_ladder(ladder, _left, -0.14, _rung_heights.x, absf(goal.x - _rung_heights.x))
	_hold_ladder(ladder, _right, 0.14, _rung_heights.y, absf(goal.y - _rung_heights.y))


## Holds on to both rails at [param y], for getting on and off at the top.
func hold_rails(ladder: Ladder, y: float) -> void:
	_rung_heights = Vector2.INF
	_hold_ladder(ladder, _left, -Ladder.WIDTH * 0.5, y, 0.0)
	_hold_ladder(ladder, _right, Ladder.WIDTH * 0.5, y, 0.0)


func release() -> void:
	_rung_heights = Vector2.INF
	for arm: Node3D in [_left, _right]:
		arm.top_level = false
		arm.rotation = Vector3.ZERO
	_left.position = LEFT_REST
	_right.position = RIGHT_REST


func _hold_ladder(ladder: Ladder, arm: Node3D, x: float, y: float, moving: float) -> void:
	arm.top_level = true
	arm.global_transform = Transform3D(
			ladder.global_basis * Basis.from_euler(Vector3(0.7, 0.0, 0.0)),
			ladder.to_global(Vector3(x, y, 0.04 + moving * 0.3)))
