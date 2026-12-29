class_name Closet
extends Interactable
## A wardrobe that can be searched. Its two doors fly open and shut like any other door. Whatever is put
## on its shelf in the level can only be seen and taken while they are open.
## The origin is the centre of its base and the doors are on the +Z side.

const OPEN_ANGLE := 112.0  ## Degrees.
const OPEN_TIME := 0.42
const SHUT_TIME := 0.3
const LOUDNESS := 0.4
const SNEAKING := 0.35  ## Share of that when crouching.
const DOOR_HEIGHT := 1.0

var is_open := false

var _tween: Tween

@onready var _left: Node3D = $Left
@onready var _right: Node3D = $Right
@onready var _front: CollisionShape3D = $Front


func interact(player: Player) -> void:
	is_open = not is_open
	# Nothing blocks the way to what is inside, and nobody gets stuck between open doors.
	_front.set_deferred(&"disabled", is_open)
	var loudness := LOUDNESS * (SNEAKING if player.is_crouching else 1.0)
	if is_open:
		_play(&"door_open", loudness)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT if is_open else Tween.EASE_IN)
	var angle := deg_to_rad(OPEN_ANGLE) if is_open else 0.0
	var time := OPEN_TIME if is_open else SHUT_TIME
	_tween.tween_property(_left, "rotation:y", -angle, time)
	_tween.tween_property(_right, "rotation:y", angle * 0.94, time * 1.1)
	if not is_open:
		_tween.chain().tween_callback(_play.bind(&"door_slam", loudness))


func _play(sound: StringName, loudness: float) -> void:
	Sounds.play(sound, to_global(Vector3.UP * DOOR_HEIGHT), loudness, true, Door.HEARD_FROM)
