class_name Hands
extends Node3D
## Placeholder first-person arms for climbing ladders. Otherwise they rest below the view.
## Each arm's origin is its fist, with the forearm running back along +Z. It always comes from a
## shoulder behind the view, however far the fist is away, so nobody ever sees where it ends.

const REST := Vector3(0.28, -0.75, -0.1)  ## For the right hand. The left one mirrors all of these.
const SHOULDER := Vector3(0.27, -0.46, 0.22)
const FOREARM := 0.4  ## Length of its mesh.
const WRIST := 0.05  ## From the middle of the fist to where the forearm starts.
const SWITCH_TIME := 0.24  ## Seconds to let go of one thing and take hold of another.

enum Grip { NONE, RUNGS, RAILS }

var _grip := Grip.NONE
var _rung_heights := Vector2.INF  ## Current height of the left and right hand on a ladder.
var _holds: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## What the hands hold on to, in the world.
var _fists: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## Where they are, as seen from the camera.
var _left_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## Where they were when the grip changed.
var _switched := 1.0

@onready var _left: Node3D = $Left
@onready var _right: Node3D = $Right


func _ready() -> void:
	Viewmodel.prepare(self)
	for i in 2:
		_fists[i] = _mirrored(REST, i)
	_place()


## Climbs hand over hand near [param y], measured from the ladder's base. Each hand lets go,
## moves to its next rung and takes hold again.
func hold_rungs(ladder: Ladder, y: float, delta: float) -> void:
	_change_grip(Grip.RUNGS)
	var spacing := Ladder.RUNG_SPACING
	var top_rung := floorf(ladder.height / spacing) * spacing
	var goal := Vector2(snappedf(y, spacing * 2.0),
			snappedf(y - spacing, spacing * 2.0) + spacing).clampf(spacing, top_rung)
	if not _rung_heights.is_finite():
		_rung_heights = goal
	_rung_heights = _rung_heights.lerp(goal, 1.0 - exp(-9.0 * delta))
	_hold(0, ladder, -0.14, _rung_heights.x, absf(goal.x - _rung_heights.x))
	_hold(1, ladder, 0.14, _rung_heights.y, absf(goal.y - _rung_heights.y))


## Holds on to both rails at [param y], for getting on and off at the top.
func hold_rails(ladder: Ladder, y: float) -> void:
	_change_grip(Grip.RAILS)
	_rung_heights = Vector2.INF
	for i in 2:
		_hold(i, ladder, Ladder.WIDTH * (i - 0.5), y, 0.0)


func release() -> void:
	_change_grip(Grip.NONE)
	_rung_heights = Vector2.INF


func _hold(hand: int, ladder: Ladder, x: float, y: float, moving: float) -> void:
	_holds[hand] = ladder.to_global(Vector3(x, y, 0.04 + moving * 0.3))


func _change_grip(grip: Grip) -> void:
	if grip != _grip:
		_grip = grip
		_left_from.assign(_fists)
		_switched = 0.0


func _physics_process(delta: float) -> void:
	if _grip == Grip.NONE and _switched >= 1.0:
		return
	_switched = minf(_switched + delta / SWITCH_TIME, 1.0)
	for i in 2:
		var goal := _mirrored(REST, i) if _grip == Grip.NONE else to_local(_holds[i])
		_fists[i] = _left_from[i].lerp(goal, smoothstep(0.0, 1.0, _switched))
	_place()


func _place() -> void:
	for i in 2:
		var arm: Node3D = _left if i == 0 else _right
		var back := _mirrored(SHOULDER, i) - _fists[i]
		arm.position = _fists[i]
		arm.basis = Basis.looking_at(-back, Vector3.UP if absf(back.normalized().y) < 0.95 else Vector3.BACK)
		var forearm: Node3D = arm.get_node(^"Forearm")
		var length := maxf(back.length() - WRIST, FOREARM)
		forearm.scale.z = length / FOREARM
		forearm.position.z = WRIST + length * 0.5


## [param at] is on the right side.
func _mirrored(at: Vector3, hand: int) -> Vector3:
	return Vector3(-at.x if hand == 0 else at.x, at.y, at.z)
