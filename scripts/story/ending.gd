class_name Ending
extends Node3D
## The end of the demo. The origin is the middle of an opening in the edge of a roof, and +Z leads out
## of it. Something lies there that cannot be made out. Whoever walks up to it looks down, turns
## around, and is pushed off.

signal hit_the_ground

@export var drop := 10.2  ## Metres to the ground.

## When each part is over, in seconds.
const LOOK := 1.9
const TURN := 2.35
const PUSH := 2.95
const RUN_UP := 0.14  ## The arms take this long to shoot forward.
const LIE_TIME := 7.0
const FADE_FROM := 4.6  ## Seconds after hitting the ground.
const EYES := 1.6
const STAND := Vector3(0.0, EYES, -0.6)
const ENEMY_AT := Vector3(0.0, 0.0, -1.5)
const ENEMY_AT_EDGE := Vector3(0.0, 0.0, -0.05)
const SPEED_OUT := 1.7
const SPEED_UP := 0.9
const GRAVITY := 9.8
const LYING := 0.3  ## Height of the eyes on the ground.
const FAR_FOV := 75.0
const NEAR_FOV := 24.0
const SHAKE := 0.16  ## Radians, at its worst.

var is_running := false

var _time := 0.0
var _fall := -1.0  ## Seconds since the push, or less than 0 before it.
var _lying := -1.0
var _from := Transform3D.IDENTITY
var _shake := 0.0
var _enemy: Stalker
var _has_turned := false
var _is_over := false

@onready var _camera: Camera3D = $Camera
@onready var _bait: Node3D = $Bait
@onready var _scream: AudioStreamPlayer = $Fall
@onready var _screen: CanvasLayer = $Screen
@onready var _look: ShaderMaterial = ($Screen/Red as ColorRect).material


func _ready() -> void:
	_screen.visible = false
	($Trigger as Area3D).body_entered.connect(func(body: Node3D) -> void:
		var player := body as Player
		if player and player.state == Player.State.WALK:
			begin(player))


func begin(player: Player) -> void:
	if is_running:
		return
	is_running = true
	_from = global_transform.affine_inverse() * player.begin_ending()
	MainMenu.score = player.coins
	_camera.fov = FAR_FOV
	_camera.transform = _from
	_camera.make_current()
	_enemy = get_tree().get_first_node_in_group(&"stalker") as Stalker


func _physics_process(delta: float) -> void:
	if not is_running:
		return
	_time += delta
	_shake = move_toward(_shake, 0.0, delta * 0.45)
	if _lying >= 0.0:
		_lying += delta
		_lie()
	elif _fall >= 0.0:
		_fall += delta
		_drop()
	else:
		_stand()
	var wave := _time * 1.0
	_camera.rotate_object_local(Vector3.FORWARD, (sin(wave * 57.0) + sin(wave * 39.0)) * 0.5 * SHAKE * _shake * _shake)
	_camera.rotate_object_local(Vector3.RIGHT, (sin(wave * 71.0) + sin(wave * 43.0 + 1.0)) * 0.5 * SHAKE * _shake * _shake)
	_camera.rotate_object_local(Vector3.UP, (sin(wave * 61.0 + 2.0) + sin(wave * 37.0)) * 0.5 * SHAKE * _shake * _shake)


## Up to the edge, a look at what lies there, and around.
func _stand() -> void:
	var walk := smoothstep(0.0, 1.1, _time)
	var down := Basis.looking_at(_bait.position + Vector3(0.0, 0.05, 0.25) - STAND)
	_camera.position = _from.origin.lerp(STAND, walk)
	var turn := _from.basis.get_rotation_quaternion().slerp(down.get_rotation_quaternion(), walk)
	if _time > LOOK:
		if not _has_turned:
			_has_turned = true
			if _enemy:
				_enemy.act(to_global(ENEMY_AT), to_global(STAND))
		turn = down.get_rotation_quaternion().slerp(Quaternion(Vector3.RIGHT, 0.06),
				smoothstep(LOOK, TURN, _time))
	_camera.basis = Basis(turn)
	if _enemy and _time > PUSH - RUN_UP:
		var share := clampf((_time - PUSH + RUN_UP) / RUN_UP, 0.0, 1.0)
		_enemy.pose_push(share)
		_enemy.global_position = to_global(ENEMY_AT + Vector3(0.0, 0.0, share * 0.3))
	if _time > PUSH:
		_fall = 0.0
		_shake = 0.75
		_bait.visible = false
		Sounds.play_flat(&"push", 0.9)
		_scream.stream = Sounds.takes(&"falling")[0]
		_scream.volume_db = Sounds.volume_of(0.8)
		_scream.play()


func _drop() -> void:
	var height := EYES + SPEED_UP * _fall - GRAVITY * 0.5 * _fall * _fall
	_camera.position = Vector3(0.0, maxf(height, LYING - drop), STAND.z + SPEED_OUT * _fall)
	# Over backwards: first the arms that did it, then the sky, then the roof far above.
	_camera.basis = Basis.from_euler(Vector3(lerpf(0.06, 1.25, smoothstep(0.0, 0.8, _fall)), 0.0, sin(_fall * 2.6) * 0.3))
	if _enemy:
		_enemy.pose_push(1.0 - smoothstep(0.2, 0.7, _fall))
	if height <= LYING - drop:
		_land()


func _land() -> void:
	_lying = 0.0
	_shake = 1.0
	_scream.stop()
	Sounds.play_flat(&"impact", 1.0)
	Sounds.play_flat(&"tinnitus", 0.6)
	_screen.visible = true
	_look.set_shader_parameter(&"dots", (Vector2(get_window().size) / Hud.DOT).ceil())
	if _enemy:
		_enemy.act(to_global(ENEMY_AT_EDGE), to_global(Vector3(0.0, 0.0, 5.0)))
	# Otherwise he is black in front of a black sky.
	var rim := OmniLight3D.new()
	rim.position = Vector3(0.7, 1.6, 1.5)
	rim.omni_range = 3.5
	rim.light_energy = 2.2
	add_child(rim)
	hit_the_ground.emit()


## On the back, unable to do anything but look up at him.
func _lie() -> void:
	_look.set_shader_parameter(&"red", lerpf(1.0, 0.8, smoothstep(0.0, 3.0, _lying)))
	_look.set_shader_parameter(&"black", smoothstep(FADE_FROM, LIE_TIME - 0.4, _lying))
	var goal := Vector3(0.0, 1.5, 0.3)
	if _enemy:
		_enemy.pose_look_down(smoothstep(0.7, 2.6, _lying))
		goal = to_local(_enemy.head_position())
	_camera.basis = Basis.looking_at(goal - _camera.position) \
			* Basis(Vector3.BACK, lerpf(0.5, 0.16, smoothstep(0.0, 2.0, _lying)))
	_camera.fov = lerpf(FAR_FOV, NEAR_FOV, smoothstep(0.6, 4.2, _lying))
	if _lying > LIE_TIME and not _is_over:
		_is_over = true
		MainMenu.starts_with_credits = true
		Stage.go_to(Stage.MAIN_MENU, 0.2, 0.6, "", false)
