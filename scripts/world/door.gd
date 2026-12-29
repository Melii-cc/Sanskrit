@tool
class_name Door
extends Node3D
## A hinged door. The origin is the hinge at floor level and the panel runs along +X.
## Tapping swings it away from whoever opens it. Holding it lets them push and pull by hand.

signal unlocked

const OPEN_ANGLE := 90.0
## Tiles that the enemy hears doors from, however loud they are.
const HEARD_FROM := 4
const BODY_LAYERS := 2 | 16  ## The player and the enemy.
const WIDE := 65.0  ## Degrees from which there is room to walk through.
const KEYHOLE := Vector3(0.9, 0.95, 0.0)
const HANDLE := Vector3(0.9, 1.06, 0.0)
const CREAK_EVERY := 11.0  ## Degrees between the moments a door moved by hand can be heard by the enemy.
const CREAK_SPEED := 170.0  ## Degrees per second at which its hinges creak the loudest and highest.
const CREAK_LOUDNESS := 0.5
const SLAM_SPEED := 100.0  ## Doors that shut faster than this slam.

@export var locked := false
## Which key opens this door. Any number of doors can share one design.
@export var design: LockDesign:
	set(value):
		design = value
		if is_node_ready():
			_show_design()
## Degrees per second for a normal open or close.
@export var swing_speed := 170.0
## Degrees per second when pushed or pulled by hand.
@export var hand_speed := 42.0

var angle := 0.0
var barred := false  ## Set by the planks in front of it.

var _target := 0.0
var _speed := 0.0
var _loudness := 0.0
var _by_player := true  ## Who moved it last.
var _hold_side := 1.0
var _latched := false  ## Just shut by hand; the push must be released before it reopens.
var _creak := 0.0
var _rattle: Tween
var _hinge: AudioStreamPlayer3D  ## Creaks for as long as the door moves.
var _hinge_pitch := 1.0
var _swing := 0.0  ## How fast it moves right now, in degrees per second.
var _last_angle := 0.0

@onready var _panel: AnimatableBody3D = $Panel
@onready var _shape: CollisionShape3D = $Panel/Collision
@onready var _handle: Node3D = $Panel/Handle


func _ready() -> void:
	_show_design()
	set_physics_process(not Engine.is_editor_hint())
	add_to_group(&"doors")
	if not Engine.is_editor_hint():
		_oil_hinge()


## Returns the door a physics collider belongs to, or null.
static func from_collider(collider: Object) -> Door:
	return (collider as Node).get_parent() as Door if collider is Node else null


## Neither side can open it: it is locked, or something is nailed across it.
func is_stuck() -> bool:
	return locked or barred


func is_closed() -> bool:
	return is_zero_approx(angle) and is_zero_approx(_target)


func toggle(from: Vector3, quietly := false) -> void:
	_by_player = true
	_speed = swing_speed * (0.5 if quietly else 1.0)
	_loudness = 0.2 if quietly else 0.55
	if is_closed():
		_target = OPEN_ANGLE * _side_of(from)
		Sounds.play(&"door_open", handle_point(from), _loudness * 0.8, true, HEARD_FROM)
	else:
		_target = 0.0
		Sounds.make_noise(handle_point(from), _loudness * 0.8, HEARD_FROM)
	_turn_handle()


func is_wide_open() -> bool:
	return absf(angle) >= WIDE


## Where the panel is now, running along +X from the hinge.
func panel_transform() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(angle)), Vector3.ZERO)


## The enemy shoves the door open, away from himself.
func push_open(from: Vector3) -> void:
	var way := OPEN_ANGLE * _side_of(from)
	# Between the panel and the doorway, only opening it further is away from him.
	var local := to_local(from)
	var around := rad_to_deg(atan2(-local.z, local.x))
	if signf(around) == signf(angle) and absf(around) < absf(angle):
		way = OPEN_ANGLE * signf(angle)
	if is_equal_approx(_target, way):
		return
	_by_player = false
	_speed = swing_speed * 0.8
	_loudness = 0.55
	_target = way
	_turn_handle()
	Sounds.play(&"door_open", handle_point(from), 0.45, false)


## The enemy shoves the door shut, because it stands in his way.
func push_shut() -> void:
	if is_zero_approx(_target):
		return
	_by_player = false
	_speed = swing_speed * 1.3
	_loudness = 0.6
	_target = 0.0


func is_closing() -> bool:
	return is_zero_approx(_target) and not is_zero_approx(angle)


## Puts it back to how it was, without a sound.
func restore(is_locked: bool, at_angle: float) -> void:
	locked = is_locked
	_set_angle(at_angle)
	_target = at_angle
	_last_angle = at_angle


func unlock() -> void:
	locked = false
	unlocked.emit()
	Sounds.play(&"door_unlock", to_global(KEYHOLE), 0.3)
	_turn_handle()


# --- Moving the door by hand -------------------------------------------------

func grab(from: Vector3) -> void:
	_hold_side = _side_of(from)
	_target = angle
	_latched = false
	_creak = 0.0
	_turn_handle()


## Moves a held door. [param amount] is 1 to push it away from the holder, -1 to pull it closer.
func push(amount: float, quietly: bool, delta: float) -> void:
	if is_zero_approx(amount):
		_latched = false
		return
	if _latched or (is_zero_approx(angle) and amount < 0.0):
		return
	var step := amount * _hold_side * hand_speed * (0.55 if quietly else 1.0) * delta
	var next := clampf(angle + step, -OPEN_ANGLE, OPEN_ANGLE)
	if not is_zero_approx(angle) and signf(next) != signf(angle):
		next = 0.0
	if is_equal_approx(next, angle) or (_touches_someone(next) and not _touches_someone(angle)):
		return
	_creak += absf(next - angle)
	if _creak >= CREAK_EVERY:
		_creak = 0.0
		Sounds.make_noise(to_global(HANDLE), 0.07 if quietly else 0.16)
	_set_angle(next)
	_target = next
	if is_zero_approx(next):
		_latched = true
		Sounds.make_noise(to_global(HANDLE), 0.06 if quietly else 0.12)


## World position of the handle on the side facing [param from].
func handle_point(from: Vector3) -> Vector3:
	return _panel.to_global(HANDLE + Vector3(-0.05, 0.0, _side_of_panel(from) * 0.1))


## Where a face has to be to look through the gap at the free edge, at height [param y].
func gap_point(from: Vector3, y: float) -> Vector3:
	var side := _side_of(from)
	# A door that opens towards the viewer needs room to swing past their nose.
	var swung := maxf(-sin(deg_to_rad(angle)) * side, 0.0)
	var point := to_global(Vector3(0.86, 0.0, side * (0.24 + swung)))
	point.y = y
	return point


## 1 while there is only a gap to look through, down to 0 once the door stands wide open.
func gap_interest() -> float:
	return 1.0 - smoothstep(50.0, 85.0, absf(angle))


# --- Rattling and peeking ----------------------------------------------------

func rattle(quietly := false) -> void:
	if _rattle and _rattle.is_running():
		return
	Sounds.play(&"rattle", to_global(HANDLE), 0.25 if quietly else 0.6, true, HEARD_FROM)
	_rattle = create_tween()
	for i in 6:
		var side := 1.0 if i % 2 == 0 else -1.0
		_rattle.tween_property(_panel, "rotation_degrees:y", side * randf_range(0.4, 0.9), 0.045)
		_rattle.parallel().tween_property(_handle, "rotation_degrees:z", -18.0 - side * 14.0, 0.045)
	_rattle.tween_property(_panel, "rotation_degrees:y", 0.0, 0.05)
	_rattle.parallel().tween_property(_handle, "rotation_degrees:z", 0.0, 0.1)
	_rattle.tween_interval(0.25)


## Camera placement for peeking, on the viewer's side of the keyhole or just past it.
func keyhole_view(from: Vector3, far_side: bool) -> Transform3D:
	var side := _side_of(from)
	var point := KEYHOLE + Vector3(0.0, 0.0, side * (-0.12 if far_side else 0.16))
	var facing := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
	return global_transform * Transform3D(facing, point)


# --- Internals ---------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_creak_along(delta)
	if is_equal_approx(angle, _target):
		return
	var next := move_toward(angle, _target, _speed * delta)
	# Stop against a body, but never trap one that is already touching the panel.
	if _touches_someone(next) and not _touches_someone(angle):
		_target = angle
		if _by_player:
			Sounds.make_noise(to_global(HANDLE), 0.15)
		return
	_set_angle(next)
	if is_zero_approx(angle):
		if _speed > SLAM_SPEED:
			Sounds.play(&"door_slam", to_global(HANDLE), _loudness, _by_player, HEARD_FROM)
		elif _by_player:
			Sounds.make_noise(to_global(HANDLE), _loudness, HEARD_FROM)


func _oil_hinge() -> void:
	_hinge = AudioStreamPlayer3D.new()
	_hinge.stream = Sounds.loop_stream(&"door_creak")
	_hinge.bus = &"SFX"
	_hinge.unit_size = 5.0
	_hinge.position = Vector3(0.1, 1.2, 0.0)
	_hinge_pitch = randf_range(0.85, 1.15)
	add_child(_hinge)


## The faster it moves, the louder and higher it creaks. It falls silent as soon as it stands still.
func _creak_along(delta: float) -> void:
	_swing = lerpf(_swing, absf(angle - _last_angle) / delta, minf(delta * 14.0, 1.0))
	_last_angle = angle
	if _swing < 1.0:
		if _hinge.playing:
			_hinge.stop()
		return
	var share := clampf(_swing / CREAK_SPEED, 0.0, 1.0)
	_hinge.volume_db = Sounds.VOLUME_DB + linear_to_db(CREAK_LOUDNESS * sqrt(share))
	_hinge.pitch_scale = _hinge_pitch * lerpf(0.62, 1.25, share)
	if not _hinge.playing:
		_hinge.play(randf() * _hinge.stream.get_length())


func _set_angle(value: float) -> void:
	angle = value
	_panel.rotation_degrees.y = angle


func _touches_someone(at_angle: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape.shape
	query.transform = global_transform \
			* Transform3D(Basis(Vector3.UP, deg_to_rad(at_angle)), Vector3.ZERO) * _shape.transform
	query.collision_mask = BODY_LAYERS
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _side_of(point: Vector3) -> float:
	return 1.0 if to_local(point).z >= 0.0 else -1.0


func _side_of_panel(point: Vector3) -> float:
	return 1.0 if _panel.to_local(point).z >= 0.0 else -1.0


func _turn_handle() -> void:
	var tween := create_tween()
	tween.tween_property(_handle, "rotation_degrees:z", -35.0, 0.1)
	tween.tween_property(_handle, "rotation_degrees:z", 0.0, 0.25)


func _show_design() -> void:
	$Panel/Emblem.visible = design != null
	if design:
		for quad: MeshInstance3D in [$Panel/Emblem/Front, $Panel/Emblem/Back]:
			quad.material_override = design.emblem_material()
