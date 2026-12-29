class_name WornHat
extends Node3D
## The hat on the player's head. Both hands put it on and take it off; while it is worn, its brim
## hangs into the top of the view.

signal finished

const TIME := 2.7
const SIZE := 1.35  ## Looks right on a head that is not there.
## Where the hat is over time: moment, position, rotation.
const MOVES := [
	[0.0, Vector3(0.0, -0.62, -0.42), Vector3(0.9, 0.5, 0.0)],
	[0.55, Vector3(0.0, -0.1, -0.62), Vector3(0.75, 0.25, 0.0)],
	[1.05, Vector3(0.0, -0.08, -0.6), Vector3(-0.5, -0.12, 0.06)],
	[1.35, Vector3(0.0, -0.05, -0.58), Vector3(-0.35, 0.0, 0.0)],
	[1.8, Vector3(0.0, 0.33, -0.3), Vector3(0.25, 0.0, 0.0)],
	[2.05, Vector3(0.0, 0.135, 0.0), Vector3(-0.1, 0.0, 0.0)],  # Pulled down over the eyes,
	[2.35, Vector3(0.0, 0.168, 0.0), Vector3(0.0, 0.0, 0.0)],  # and pushed back up a little.
	[2.7, Vector3(0.0, 0.168, 0.0), Vector3(0.0, 0.0, 0.0)],
]

var is_worn := false
var is_active := false

var _time := 0.0
var _played := 0

@onready var _model: Node3D = $Model
@onready var _hands: Array[Node3D] = [$HandLeft, $HandRight]


func _ready() -> void:
	Viewmodel.prepare(self)
	_model.scale = Vector3.ONE * SIZE
	wear(false)


## Puts it on if it is off, and the other way around.
func change() -> void:
	is_active = true
	_time = 0.0
	_played = 0
	_pose(TIME if is_worn else 0.0)
	visible = true


## Without an animation.
func wear(worn: bool) -> void:
	is_active = false
	is_worn = worn
	visible = worn
	_pose(TIME)
	for hand in _hands:
		hand.visible = false


## Something came up: it goes back to how it was.
func cancel() -> void:
	if is_active:
		wear(is_worn)


func _physics_process(delta: float) -> void:
	if not is_active:
		return
	_time += delta
	_pose(TIME - _time if is_worn else _time)
	if _played < 2 and _time > [0.1, 1.75][_played]:
		_played += 1
		Sounds.play(&"cloth", global_position, 0.1)
	if _time >= TIME:
		wear(not is_worn)
		finished.emit()


func _pose(time: float) -> void:
	var next := 1
	while next < MOVES.size() - 1 and time > MOVES[next][0]:
		next += 1
	var share := smoothstep(MOVES[next - 1][0], MOVES[next][0], time)
	var at: Vector3 = (MOVES[next - 1][1] as Vector3).lerp(MOVES[next][1], share)
	var turn: Vector3 = (MOVES[next - 1][2] as Vector3).lerp(MOVES[next][2], share)
	# Brushes the dust off while looking at it.
	var brushing := smoothstep(0.55, 0.7, time) * (1.0 - smoothstep(0.95, 1.1, time))
	turn.z += sin(time * 26.0) * 0.05 * brushing
	_model.position = at
	_model.rotation = turn
	var away := smoothstep(2.4, 2.7, time)
	for i in _hands.size():
		var side := -1.0 if i == 0 else 1.0
		var hand := _hands[i]
		hand.visible = is_active
		hand.position = _model.transform * Vector3(side * 0.2, 0.0, 0.02) \
				+ Vector3(side * 0.12, -0.6, 0.1) * away
		if i == 1:
			hand.position += Vector3(-0.06 + sin(time * 26.0) * 0.05, 0.06, 0.06) * brushing
		# The elbows stay down at the sides.
		var elbow := Vector3(side * 0.34, -0.62, 0.02)
		hand.basis = Basis.looking_at(hand.position - elbow, Vector3.UP)
