class_name Talker
extends Interactable
## Somebody to talk to. He turns his head to whoever comes close.

const LOOK_RANGE := 5.0
const HEAD_TURN := 1.1  ## Radians to each side.

@export var dialog: Dialog

var _time := randf() * 10.0

@onready var _body: Node3D = $Model
@onready var _head: Node3D = $Model/Head


func can_interact(_player: Player) -> bool:
	return dialog != null


func interact(player: Player) -> void:
	player.talk(dialog, self)


func face_position() -> Vector3:
	return _head.global_position


func _process(delta: float) -> void:
	_time += delta
	_body.rotation.z = sin(_time * 0.9) * 0.012
	var turn := 0.0
	var player: Player = get_tree().get_first_node_in_group(&"player")
	if player and player.global_position.distance_to(global_position) < LOOK_RANGE:
		var way := to_local(player.global_position)
		turn = clampf(atan2(-way.x, -way.z), -HEAD_TURN, HEAD_TURN)
	_head.rotation.y = lerp_angle(_head.rotation.y, turn, minf(delta * 3.0, 1.0))
