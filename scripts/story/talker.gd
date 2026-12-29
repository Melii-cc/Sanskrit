class_name Talker
extends Interactable
## Somebody to talk to. He turns his head to whoever comes close, and all of himself to whoever
## he talks to.

const LOOK_RANGE := 5.0
const HEAD_TURN := 1.1  ## Radians to each side.
const BODY_TURN := 4.0  ## Radians per second.

@export var dialog: Dialog

var _time := randf() * 10.0
var _step := 0.0  ## How much he is stepping around, from 0 to 1.

@onready var _body: Node3D = $Model
@onready var _head: Node3D = $Model/Head
@onready var _legs: Array[Node3D] = [$Model/LegLeft, $Model/LegRight]


func can_interact(_player: Player) -> bool:
	return dialog != null


func interact(player: Player) -> void:
	player.talk(dialog, self)


func face_position() -> Vector3:
	return _head.global_position


func _process(delta: float) -> void:
	_time += delta
	_body.rotation.z = sin(_time * 0.9) * 0.012
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var is_near := player and player.global_position.distance_to(global_position) < LOOK_RANGE
	var way := to_local(player.global_position) if is_near else Vector3.FORWARD
	var angle := atan2(-way.x, -way.z)

	# He stays turned until the player has left.
	var goal := _body.rotation.y
	if not is_near:
		goal = 0.0
	elif player.is_talking_to(self):
		goal = angle
	var left := angle_difference(_body.rotation.y, goal)
	_body.rotation.y += clampf(left * minf(delta * 7.0, 1.0), -BODY_TURN * delta, BODY_TURN * delta)
	_step = lerpf(_step, clampf(absf(left) * 2.0, 0.0, 1.0), minf(delta * 10.0, 1.0))
	for i in _legs.size():
		_legs[i].position.y = 0.33 + maxf(sin(_time * 13.0 + i * PI), 0.0) * 0.06 * _step

	var turn := clampf(angle_difference(_body.rotation.y, angle), -HEAD_TURN, HEAD_TURN) if is_near else 0.0
	_head.rotation.y = lerp_angle(_head.rotation.y, turn, minf(delta * 3.0, 1.0))
