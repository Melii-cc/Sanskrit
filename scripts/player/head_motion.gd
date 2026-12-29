class_name HeadMotion
extends Node
## Makes the camera feel like a frightened person's head: heavy steps, uneasy breathing, a view
## that drags behind the mouse, and a limp once hurt. The player script reads the results.

@export var step_drop := 0.034  ## Metres the head sinks with each footstep.
@export var step_sway := 0.026  ## Metres it swings from side to side.
@export var strafe_tilt := 0.02  ## Radians of leaning into sideways steps.
@export var drag := 0.35  ## Share of each mouse movement that arrives late.
@export var catch_up := 8.0  ## How fast it arrives.

const FULL_PACE := 2.2  ## Walking speed at which the steps have their full weight.
const DRAG_LIMIT := 0.14
const LIMP: Array[float] = [0.0, 0.035, 0.09]  ## Extra drop on the bad leg, by health level.
const HUNCH: Array[float] = [0.0, 0.03, 0.1]
const PANIC: Array[float] = [0.35, 0.65, 1.0]

var offset := Vector3.ZERO  ## In the direction the body faces.
var rotation := Vector3.ZERO

var _pace := 0.0
var _tilt := 0.0
var _hunch := 0.0
var _landing := 0.0
var _trail := Vector2.ZERO
var _breath := 0.0
var _time := 0.0


## Lets the view lag behind a turn of the head.
func turned(motion: Vector2) -> void:
	_trail = (_trail + motion * drag).clampf(-DRAG_LIMIT, DRAG_LIMIT)


func landed(strength: float) -> void:
	_landing = -0.14 * strength


## [param velocity] is relative to the body. [param stride] runs from 0 to 1 within each step,
## and [param calm] shrinks everything, for aiming.
func update(delta: float, velocity: Vector3, stride: float, left_foot: bool, health: int,
		calm: float) -> void:
	var settle := minf(delta * 6.0, 1.0)
	_time += delta
	_pace = lerpf(_pace, Vector2(velocity.x, velocity.z).length() / FULL_PACE, settle)
	_tilt = lerpf(_tilt, -velocity.x / FULL_PACE * strafe_tilt, minf(delta * 4.0, 1.0))
	_hunch = lerpf(_hunch, HUNCH[health], minf(delta * 2.0, 1.0))
	_landing = lerpf(_landing, 0.0, minf(delta * 5.0, 1.0))
	_trail *= exp(-catch_up * delta)
	_breath += delta * lerpf(1.3, 3.4, PANIC[health])

	# The weight comes down as the foot lands and the head swings over the standing leg.
	var rise := sin(PI * stride)
	var side := -1.0 if left_foot else 1.0
	var steps := minf(_pace, 1.0)
	offset.x = side * rise * step_sway * steps
	offset.y = (rise - 0.6) * step_drop * steps
	rotation.x = -(1.0 - rise) * 0.007 * steps
	rotation.z = -side * rise * 0.008 * steps + _tilt
	if left_foot:
		# A limp still shows at a crawl, so it fades much later than the rest.
		var limp := LIMP[health] * rise * minf(_pace * 3.0, 1.0)
		offset.y -= limp
		rotation.z += limp * 0.45

	var panic := PANIC[health]
	offset.y += sin(_breath) * 0.012 * panic - _hunch + _landing
	rotation.x += sin(_breath + 0.6) * 0.006 * panic + _trail.y
	rotation.y = sin(_time * 0.9) * 0.004 * panic + _trail.x
	# Shivering: too fast and small to be a movement of its own.
	rotation.x += sin(_time * 31.0) * sin(_time * 5.3) * 0.0016 * panic
	rotation.y += sin(_time * 27.0 + 1.0) * sin(_time * 4.1) * 0.0016 * panic
	offset *= calm
	rotation *= calm
