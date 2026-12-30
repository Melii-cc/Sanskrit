class_name Player
extends CharacterBody3D
## First-person controller: walking, crouching, ladders, doors, keyholes, hiding.
## The node's origin is at the player's feet.

enum State {
	WALK,
	SCRIPTED,  ## A fixed move is playing: getting on or off a ladder, in or out of a locker.
	LADDER,
	PEEK,
	DEAD,
	HIDE,  ## Inside a locker.
	TALK,
	MENU,
	HEAL,  ## Both hands are busy with a bandage, a syringe, a hat or a mask.
	ENDING,  ## A cutscene moves the player.
}

enum Health { NORMAL, HURT, BROKEN }  ## One more hit after broken is death.

const SOLID_MASK := 1 | 4  ## World + interactables (doors, glass, ladders).
const ENEMY_MASK := 16
const LOOK_MASK := SOLID_MASK | 8  ## Also sees items, which never block movement.

const RADIUS := 0.3
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.0
const EYE_OFFSET := 0.15  ## Eyes sit this far below the top of the head.

const DOOR_HOLD_TIME := 0.25  ## Holding E longer than this takes hold of the door.
const DOOR_LET_GO_DISTANCE := 2.6
const DOOR_LEAN := 0.55  ## The head moves at most this far from the body to look past a door.
const DOOR_LEAN_ROOM := 0.2  ## Space kept between the face and whatever is in front of it.

const BROKEN_PACE := 0.4  ## Share of the normal speed that is left when broken.
const RUSH_PACE := 2.3  ## How much faster panic makes the player after a hit from the enemy,
const RAIL_GRIP := 0.85  ## The highest the hands get on the rails, above the floor at the top.
const HAND_HEIGHT := 1.35  ## Where they are on a ladder, above the feet.
const RUSH_TIME := 4.0  ## and for how many seconds.
const STAB_PACE := 1.3  ## The same after a stab.
const STAB_PACE_TIME := 2.0
const POSE_TIME := 0.5  ## Seconds of doing nothing until the player could be a mannequin.
const MERCY_TIME := 0.8  ## Nothing can hurt the player again this soon after a hit.

const WALK_STRIDE := 1.05  ## Metres per footstep.
const CROUCH_STRIDE := 0.75
const SNEAK_FACTOR := 0.35  ## How much of a sound is left when crouching.

const HIP_SPREAD := 0.03  ## Radians a shot can stray without aiming.
const AIM_SPREAD := 0.003
const SHOT_RANGE := 80.0
const IMPACT := preload("res://scenes/world/bullet_impact.tscn")

const SHAKE_ANGLE := 0.055  ## Radians at full strength.
const SHAKE_FADE := 2.2  ## Strength lost per second.

const LOOK_FOV := 75.0
const AIM_FOV := 52.0
const GLIDE_LIMIT := 0.2  ## Metres. Anything further in a single step is a jump to another place.
const HIDE_TURN := Vector2(0.55, 0.3)  ## How far the head can turn in a locker, in radians.
const KEYHOLE_FOV := 50.0

@export_group("Movement")
@export var walk_speed := 2.1
@export var crouch_speed := 1.05
@export var acceleration := 6.5  ## Low, so that setting off and stopping take effort.
@export var ladder_speed := 1.15

@export_group("Look")
@export var mouse_sensitivity := 0.0022

@export_group("Interaction")
@export var interact_reach := 2.3
@export var ladder_reach := 1.0  ## From the body to the ladder, ignoring height.

var state := State.WALK
var health := Health.NORMAL
var is_crouching := false
var keys: Array[LockDesign] = []
var items: Array[ItemInfo] = []  ## Everything for the menu except for lights and weapons.
var coins := 0

var _height := STAND_HEIGHT
var _stride := 0.0  ## Progress through the current footstep, from 0 to 1.
var _left_foot := false
var _fall_speed := 0.0
var _recoil := 0.0
var _lean := 0.0  ## Sideways tilt of the head on ladders and at doors.
var _reach := Vector3.ZERO  ## How far the head has moved towards the gap of a door.
var _shake := 0.0  ## Strength of the screen shake, from 0 to 1.
var _shake_time := 0.0
var is_using_menu := false  ## The mouse belongs to a menu, so it neither aims nor shoots.
var _mercy := 0.0
var _rush := 0.0
var _after_stab := 0.0
var _still := 0.0  ## Seconds since the player last did anything but look around.
var mask: ItemInfo  ## The one on the player's face, or null.
var _move_tween: Tween  ## The scripted move that is playing.
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _focus: Object
var _ladder: Ladder
var _locker: Locker
var _found := false  ## The enemy has opened that locker.
var _talker: Talker
var _gear := {}  ## Menu entries of lights and weapons, by name.
var _last_item: ItemInfo  ## Chosen when the menu opens.
var _treated_with: ItemInfo
var _door: Door  ## The door whose handle is being held.
var _door_hold := 0.0
var _door_grabbed := false  ## Pushing and pulling it with W and S.
var _grab_distance := 0.0
var _last_rung := 0
var _planks: Planks  ## Being unscrewed.
var _camera_place := Vector3.ZERO  ## Where the camera really is in the head.
var _eye_before := Vector3.INF  ## Its place in the world one step ago,
var _eye_now := Vector3.ZERO  ## and now.
var _peek_door: Door
var _peek_basis := Basis.IDENTITY
var _peek_look := Vector2.ZERO
var _peek_ready := false
var _peek_tween: Tween

@onready var _capsule: CapsuleShape3D = $Collision.shape
@onready var _collision: CollisionShape3D = $Collision
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera
@onready var _hands: Hands = $Head/Camera/Hands
@onready var equipment: Equipment = $Head/Camera/Equipment
@onready var pistol: Pistol = $Head/Camera/Pistol
@onready var _treatment: Treatment = $Head/Camera/Treatment
@onready var _hat: WornHat = $Head/Camera/WornHat
@onready var _mask: WornMask = $Head/Camera/WornMask
@onready var _run: RunSave = $RunSave
@onready var _knife: KnifeArm = $Head/Camera/KnifeArm
@onready var _surroundings: Surroundings = $Surroundings
@onready var _motion: HeadMotion = $HeadMotion
@onready var breathing: Breathing = $Breathing
@onready var _peek_camera: Camera3D = $PeekCamera
@onready var _hud: Hud = $HUD
@onready var _ps2_filter: MeshInstance3D = $Ps2Filter


func _ready() -> void:
	add_to_group(&"player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_camera.fov = LOOK_FOV
	_ps2_filter.visible = true  # Hidden in the scene so that it does not cover the editor.
	_dress_filter()
	Settings.changed.connect(_dress_filter)
	get_viewport().size_changed.connect(_dress_filter)
	_hud.track_breathing(breathing)
	_hud.smashed.connect(func() -> void: Sounds.make_noise(global_position, 1.0))
	_hud.dialog.closed.connect(_stop_talking)
	_hud.menu.use_requested.connect(_use_item)
	_hud.menu.closed.connect(_leave_menu)
	_hud.options.closed.connect(_resume)
	_hud.options.reset_requested.connect(_reset_run)
	_hud.options.quit_requested.connect(func() -> void:
		_run.save()
		Stage.go_to(Stage.MAIN_MENU))
	_treatment.finished.connect(_finish_treatment)
	_hat.finished.connect(func() -> void: state = State.WALK)
	_mask.finished.connect(func() -> void:
		_look_through_mask()
		state = State.WALK)
	_mask.taken_off.connect(func() -> void: mask = null)
	_hud.respawn_pressed.connect(func() -> void: get_tree().reload_current_scene())
	# The rest of the level may not be ready yet.
	_run.begin.call_deferred(self)


func _dress_filter() -> void:
	Settings.dress_filter(_ps2_filter.mesh.surface_get_material(0))


func _unhandled_input(event: InputEvent) -> void:
	if state in [State.DEAD, State.ENDING]:
		return
	if event.is_action_pressed("ui_cancel"):
		if state == State.TALK:
			_hud.dialog.close()
		else:
			_open_options()
		return
	if event.is_action_pressed("inventory"):
		_open_menu()
		return
	if event.is_action_pressed("map"):
		_open_map()
		return
	# For testing, until there is something that attacks. Not part of the finished game.
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_H:
		hurt()
		return
	if state == State.TALK and event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_hud.dialog.choose(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative * mouse_sensitivity)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## The game moves in fixed steps, but the screen may be faster than that. So the camera glides from one
## step to the next instead of standing still in some of the pictures.
func _process(_delta: float) -> void:
	if state in [State.LADDER, State.DEAD, State.ENDING]:
		return  # On a ladder the hands would shiver on its rungs.
	if _eye_before.distance_to(_eye_now) < GLIDE_LIMIT:
		_camera.global_position = _eye_before.lerp(_eye_now, Engine.get_physics_interpolation_fraction())


func _physics_process(delta: float) -> void:
	_camera.position = _camera_place
	_step(delta)
	_camera_place = _camera.position
	_eye_before = _eye_now
	_eye_now = _camera.global_position


func _step(delta: float) -> void:
	if state == State.DEAD:
		return
	_mercy = maxf(_mercy - delta, 0.0)
	_rush = maxf(_rush - delta, 0.0)
	if state == State.WALK:
		_after_stab = maxf(_after_stab - delta, 0.0)
	if state == State.ENDING:
		_update_hands()
		_update_camera(delta)
		return
	_update_height(delta)
	var started_in := state
	match state:
		State.WALK:
			_walk(delta)
		State.LADDER:
			_climb_ladder(delta)
		State.PEEK:
			_update_peek()
		State.HIDE:
			_update_hiding()
		State.TALK:
			_talk(delta)
		State.HEAL:
			_stand(delta)
	# Interact only if walking before and after that step, so that the key press that
	# leaves a ladder or keyhole doesn't immediately start using it again.
	if started_in == State.WALK and state == State.WALK:
		_focus = _look_ray(interact_reach, LOOK_MASK).get("collider")
		if _focus is Ladder and not _is_at_ladder(_focus):
			_focus = null
		_interact(delta)
	else:
		_let_go_of_door()
		_put_wrench_away()
	_still = 0.0 if _is_doing_something() else _still + delta
	_update_hands()
	_update_camera(delta)
	_update_prompt()


## Keeps the two held items out of each other's way, and out of the way of busy hands.
func _update_hands() -> void:
	# The lantern needs a hand the pistol has no room for. Whichever came out last wins, and
	# _toggle_pistol() has already hidden the lantern if that was the pistol.
	if pistol.drawn and equipment.is_showing_lantern():
		pistol.holster()
	var busy := state not in [State.WALK, State.TALK] or _knife.is_active
	pistol.lowered = busy or _door_grabbed or _planks != null or state == State.TALK
	pistol.aiming = pistol.drawn and not pistol.lowered and not pistol.is_reloading \
			and Input.is_action_pressed("aim") and not is_using_menu
	equipment.lowered = busy or pistol.is_reloading
	equipment.left_handed = pistol.drawn or _planks != null


# --- For the enemy ------------------------------------------------------------

func eye_position() -> Vector3:
	return _head.global_position


## Hidden in a shut locker, or dead.
func is_out_of_sight() -> bool:
	return state == State.DEAD or (state == State.HIDE and not _found)


## With a mask on and without moving, the player looks like one of the mannequins.
func poses_as_mannequin() -> bool:
	return mask != null and _still >= POSE_TIME


## Anything that no mannequin would do. Only turning the head goes unnoticed.
func _is_doing_something() -> bool:
	if state != State.WALK or Vector2(velocity.x, velocity.z).length() > 0.05 or not is_on_floor():
		return true
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"interact",
			&"peek", &"flashlight", &"hide_item", &"weapon", &"reload", &"hit", &"aim"]:
		if Input.is_action_pressed(action) and not (is_using_menu and action == &"hit"):
			return true
	return Input.is_action_just_pressed("crouch") or Input.is_action_just_released("crouch")


## The locker the player is in, or null.
func hiding_place() -> Locker:
	return _locker if state == State.HIDE else null


## The ladder the player is on, or null.
func climbed_ladder() -> Ladder:
	return _ladder if state == State.LADDER else null


## The enemy has opened the locker the player is in.
func find_in_locker() -> void:
	_found = true
	breathing.stop()
	shake(0.9)


# --- Health ------------------------------------------------------------------

## Call this when something wounds the player. Each hit is one level worse.
func hurt(by_monster := false) -> void:
	if state == State.DEAD or _mercy > 0.0:
		return
	_mercy = MERCY_TIME
	shake(1.0)
	Sounds.play(&"player_hit", global_position, 0.9, false)
	Sounds.make_noise(global_position, 0.6)
	if state == State.TALK:
		_hud.dialog.close()
	elif state == State.PEEK:
		_stop_peeking()
	elif state == State.HEAL:
		_free_hands()
	if health == Health.BROKEN:
		_die(by_monster)
		return
	health = (health + 1) as Health
	_hud.show_health(health)


func _pace() -> float:
	if _rush > 0.0:
		return RUSH_PACE  # Panic is stronger than any injury, until it wears off.
	if _after_stab > 0.0:
		return STAB_PACE
	return BROKEN_PACE if health == Health.BROKEN else 1.0


## The enemy caught the player. It hurts, but gives them a few seconds to get away.
func be_hit() -> void:
	if state == State.DEAD or _mercy > 0.0:
		return
	hurt(true)
	if state == State.DEAD:
		return
	_rush = RUSH_TIME
	if state == State.HIDE:
		_leave_locker()
	elif state == State.LADDER:
		_leave_ladder(_ladder.global_basis.z * 1.5)  # Torn off.


## The enemy's arm comes down. With a knife, the player is faster: nothing happens to them, the knife
## is gone, and he is stunned. Returns whether they had one.
func fight_back(enemy: Stalker) -> bool:
	if _knife.is_active:
		return true
	var blade := find_tool(ItemInfo.Tool.KNIFE)
	if not blade or state == State.DEAD:
		return false
	items.erase(blade)
	_mercy = MERCY_TIME
	shake(0.7)
	if state == State.TALK:
		_hud.dialog.close()
	elif state == State.HEAL:
		_free_hands()
	elif state == State.PEEK:
		_stop_peeking()
	if state == State.WALK:
		_face(enemy.global_position + Vector3.UP * 1.3)
	elif state == State.HIDE:
		_leave_locker()
	_knife.stab(func() -> void:
		shake(0.8)
		_after_stab = STAB_PACE_TIME
		enemy.be_stabbed(global_position))
	return true


## Turns to something in an instant, and holds still for as long as a stab takes.
func _face(point: Vector3) -> void:
	var way := point - _head.global_position
	var yaw := rotation.y + angle_difference(rotation.y, atan2(-way.x, -way.z))
	var tween := _begin_scripted_move()
	tween.tween_property(self, "rotation:y", yaw, 0.14)
	tween.parallel().tween_property(_head, "rotation:x", atan2(way.y, Vector2(way.x, way.z).length()), 0.14)
	tween.tween_interval(0.4)
	tween.tween_callback(func() -> void: state = State.WALK)


## The first item of that kind, or null.
func find_tool(tool: ItemInfo.Tool) -> ItemInfo:
	for item in items:
		if item.tool == tool:
			return item
	return null


func _die(by_monster: bool) -> void:
	_let_go_of_door()
	if _move_tween:
		_move_tween.kill()
	breathing.stop()
	state = State.DEAD
	velocity = Vector3.ZERO
	_run.save_death()
	_hud.fall_apart(by_monster)


# --- The end -----------------------------------------------------------------

## Hands the player over to a cutscene, for good. This run is won, so nothing of it is kept.
## Returns where the eyes were.
func begin_ending() -> Transform3D:
	_let_go_of_door()
	if _move_tween:
		_move_tween.kill()
	_run.erase()
	state = State.ENDING
	velocity = Vector3.ZERO
	_hud.visible = false
	_head.visible = false
	return _camera.global_transform


# --- Camera ------------------------------------------------------------------

## Shakes the screen. 1 is the strongest; it fades out by itself.
func shake(strength: float) -> void:
	_shake = clampf(maxf(_shake, strength), 0.0, 1.0)


func _update_camera(delta: float) -> void:
	_camera.fov = lerpf(_camera.fov, AIM_FOV if pistol.aiming else LOOK_FOV, minf(delta * 5.5, 1.0))
	_recoil = lerpf(_recoil, 0.0, minf(delta * 5.0, 1.0))
	_shake = maxf(_shake - SHAKE_FADE * delta, 0.0)
	_shake_time += delta
	# Squared, so that it starts hard and dies away gently. Uneven waves never line up.
	var strength := _shake * _shake * SHAKE_ANGLE
	var time := _shake_time
	var jolt := Vector3(sin(time * 71.0) + sin(time * 43.0 + 1.0),
			sin(time * 61.0 + 2.0) + sin(time * 37.0), sin(time * 53.0) + sin(time * 31.0 + 4.0))
	_update_door_lean(delta)
	_motion.update(delta, global_basis.inverse() * velocity if state == State.WALK else Vector3.ZERO,
			_stride, _left_foot, health, 0.4 if pistol.aiming else 1.0)
	_camera.rotation = Vector3(_recoil, 0.0, _lean) + _motion.rotation + jolt * 0.5 * strength
	# The head node tilts up and down, but steps and leaning follow the upright body.
	_camera.position = _head.basis.inverse() * (_reach + _motion.offset)


## While a door is moved by hand, brings the face up to its gap to look past the edge.
func _update_door_lean(delta: float) -> void:
	var goal := Vector3.ZERO
	var tilt := 0.0
	if _door_grabbed:
		var eyes := _head.global_position
		var way := (_door.gap_point(global_position, eyes.y - 0.07) - eyes).limit_length(DOOR_LEAN)
		var hit := _ray(eyes, eyes + way + way.normalized() * DOOR_LEAN_ROOM)
		if not hit.is_empty():
			way = way.limit_length(maxf(eyes.distance_to(hit.position) - DOOR_LEAN_ROOM, 0.0))
		goal = global_basis.inverse() * way * _door.gap_interest()
		tilt = -goal.x * 0.28
	# Hesitant going in, quicker pulling back.
	var speed := 2.2 if _door_grabbed else 4.0
	_reach = _reach.lerp(goal, minf(delta * speed, 1.0))
	if state == State.WALK:
		_lean = lerpf(_lean, tilt, minf(delta * speed, 1.0))


# --- Looking -----------------------------------------------------------------

func _look(motion: Vector2) -> void:
	if state == State.TALK:
		return
	if state == State.PEEK:
		_peek_look.x = clampf(_peek_look.x - motion.x * 0.5, -0.45, 0.45)
		_peek_look.y = clampf(_peek_look.y - motion.y * 0.5, -0.3, 0.3)
		return
	if pistol.aiming:
		motion *= 0.6
	_motion.turned(motion)
	_hud.mask.turned(motion / mouse_sensitivity)
	rotate_y(-motion.x)
	_head.rotation.x = clampf(_head.rotation.x - motion.y, -1.5, 1.5)
	if state == State.HIDE:
		var out := _locker.global_rotation.y + PI
		rotation.y = out + clampf(angle_difference(out, rotation.y), -HIDE_TURN.x, HIDE_TURN.x)
		_head.rotation.x = clampf(_head.rotation.x, -HIDE_TURN.y, HIDE_TURN.y)


func _look_ray(reach: float, layers := SOLID_MASK) -> Dictionary:
	var from := _camera.global_position
	return _ray(from, from - _camera.global_basis.z * reach, layers)


# --- Sound -------------------------------------------------------------------

func _is_sneaking() -> bool:
	return state == State.WALK and is_crouching


## Makes a sound at the player, quieter when crouching.
func _noise(sound: StringName, loudness: float) -> void:
	Sounds.play(sound, global_position, loudness * (SNEAK_FACTOR if _is_sneaking() else 1.0))


# --- Walking and crouching ---------------------------------------------------

func _walk(delta: float) -> void:
	if _door_grabbed:
		_walk_with_door(delta)
		return
	var on_floor := is_on_floor()
	if on_floor:
		if _fall_speed > 1.5:
			_noise(_surroundings.step_sound(), clampf(_fall_speed / 8.0, 0.35, 1.0))
			shake(clampf(_fall_speed / 10.0, 0.2, 0.8))
			_motion.landed(clampf(_fall_speed / 6.0, 0.3, 1.0))
		_fall_speed = 0.0
	else:
		velocity.y -= _gravity * delta
		_fall_speed = -velocity.y

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed := crouch_speed if is_crouching or pistol.aiming else walk_speed
	var wanted := global_basis * Vector3(input.x, 0.0, input.y) * speed * _pace()
	var grip := acceleration * maxf(_pace(), 1.0) * (1.0 if on_floor else 0.25)
	velocity.x = move_toward(velocity.x, wanted.x, grip * delta)
	velocity.z = move_toward(velocity.z, wanted.z, grip * delta)
	move_and_slide()

	var ground_speed := Vector2(velocity.x, velocity.z).length() if on_floor else 0.0
	_stride += ground_speed * delta / (CROUCH_STRIDE if is_crouching else WALK_STRIDE)
	if _stride >= 1.0:
		_stride = fmod(_stride, 1.0)
		_left_foot = not _left_foot
		_noise(_surroundings.step_sound(), 0.32)


func _update_height(delta: float) -> void:
	match state:
		State.WALK:
			var wants_crouch := Input.is_action_pressed("crouch")
			if is_crouching and not wants_crouch:
				wants_crouch = not _body_fits(global_position, STAND_HEIGHT)
			is_crouching = wants_crouch
		State.SCRIPTED, State.LADDER, State.HIDE:
			is_crouching = false
	_height = move_toward(_height, CROUCH_HEIGHT if is_crouching else STAND_HEIGHT, 2.8 * delta)
	_capsule.height = _height
	_collision.position.y = _height * 0.5
	_head.position.y = _height - EYE_OFFSET


## True if a body of this height can be at [param feet] without touching anything solid.
func _body_fits(feet: Vector3, height: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS - 0.02
	shape.height = height - 0.06
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = feet + Vector3.UP * (0.04 + shape.height * 0.5)
	query.collision_mask = SOLID_MASK
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _ray(from: Vector3, to: Vector3, layers := SOLID_MASK) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, layers, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


# --- Scripted moves ----------------------------------------------------------

func _begin_scripted_move() -> Tween:
	state = State.SCRIPTED
	velocity = Vector3.ZERO
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move_tween = tween
	return tween


# --- Ladders -----------------------------------------------------------------

func _is_at_ladder(ladder: Ladder) -> bool:
	var way := ladder.global_position - global_position
	return Vector2(way.x, way.z).length() <= ladder_reach


func _mount_ladder(ladder: Ladder) -> void:
	_ladder = ladder
	_noise(&"rung", 0.22)
	var y := ladder.to_local(global_position).y
	var highest := ladder.highest_step() - 0.05
	var tween := _begin_scripted_move()
	if y > highest + 0.4:
		# From the top: turn around while stepping out over the edge. Then the hands take the rails, and
		# go down along with the body until they reach the rungs.
		tween.tween_property(self, "global_position", ladder.climb_point(ladder.height + 0.05), 0.75)
		tween.parallel().tween_property(_head, "rotation:x", -0.3, 0.75)
		tween.tween_callback(_hold_rails.bind(ladder.height + 0.05))
		tween.tween_interval(Hands.SWITCH_TIME)
		tween.tween_method(_slide_on_ladder, ladder.height + 0.05, highest, 0.9)
	else:
		tween.tween_property(self, "global_position",
				ladder.climb_point(clampf(y, 0.05, highest)), 0.5)
	var yaw := rotation.y + angle_difference(rotation.y, ladder.global_rotation.y)
	create_tween().tween_property(self, "rotation:y", yaw, 0.6)
	tween.tween_callback(func() -> void: state = State.LADDER)


func _climb_ladder(delta: float) -> void:
	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("interact"):
		_leave_ladder(_ladder.global_basis.z * 1.5)
		return
	var climb := Input.get_axis("move_back", "move_forward")
	var y := _ladder.to_local(global_position).y
	# Pull, reach, pull: the body moves in steps from rung to rung.
	var pull := absf(sin(PI * y / Ladder.RUNG_SPACING))
	y += climb * ladder_speed * _pace() * (0.6 + 0.7 * pull) * delta
	if y >= _ladder.highest_step() and climb > 0.0:
		_climb_off_top()
		return
	if y <= 0.0 and climb < 0.0:
		_leave_ladder(Vector3.ZERO)
		return
	global_position = _ladder.climb_point(y)
	_lean = sin(PI * y / Ladder.RUNG_SPACING) * 0.018
	_hands.hold_rungs(_ladder, y + HAND_HEIGHT, delta)
	var rung := floori(y / Ladder.RUNG_SPACING)
	if rung != _last_rung:
		_last_rung = rung
		_noise(&"rung", 0.18)


func _climb_off_top() -> void:
	var ladder := _ladder
	var tween := _begin_scripted_move()
	tween.tween_method(_slide_on_ladder, ladder.to_local(global_position).y, ladder.height + 0.05, 0.95)
	tween.tween_callback(_hands.release)
	tween.tween_property(self, "global_position", ladder.top_exit(), 0.6)
	tween.tween_callback(_leave_ladder.bind(Vector3.ZERO))


func _slide_on_ladder(y: float) -> void:
	global_position = _ladder.climb_point(y)
	_hold_rails(y)


func _hold_rails(y: float) -> void:
	_hands.hold_rails(_ladder, minf(y + HAND_HEIGHT, _ladder.height + RAIL_GRIP))


func _leave_ladder(push: Vector3) -> void:
	_hands.release()
	_lean = 0.0
	_ladder = null
	velocity = push
	state = State.WALK


# --- Hiding ------------------------------------------------------------------

func hide_in(locker: Locker) -> void:
	_locker = locker
	_found = false
	_noise(&"locker_open", 0.3)
	locker.swing(true, 0.6)
	var tween := _begin_scripted_move()
	tween.tween_property(self, "global_position", locker.front_point(), 0.6)
	# Backs in while turning around to face the door.
	tween.tween_property(self, "global_position", locker.inside_point(), 0.9)
	var yaw := rotation.y + angle_difference(rotation.y, locker.global_rotation.y + PI)
	tween.parallel().tween_property(self, "rotation:y", yaw, 0.9)
	tween.parallel().tween_property(_head, "rotation:x", 0.0, 0.9)
	tween.tween_callback(func() -> void:
		_noise(&"locker_close", 0.25)
		locker.swing(false, 0.7))
	tween.tween_interval(0.7)
	tween.tween_callback(func() -> void:
		state = State.HIDE
		breathing.start())


func _update_hiding() -> void:
	if Input.is_action_just_pressed("jump"):
		breathing.press()
	if Input.is_action_just_pressed("flashlight"):
		equipment.toggle_flashlight()
	if Input.is_action_just_pressed("hide_item"):
		equipment.toggle_shown()
	if Input.is_action_just_pressed("interact"):
		_leave_locker()


func _leave_locker() -> void:
	var locker := _locker
	breathing.stop()
	_noise(&"locker_open", 0.3)
	locker.swing(true, 0.6)
	var tween := _begin_scripted_move()
	tween.tween_interval(0.45)
	tween.tween_property(self, "global_position", locker.front_point(), 0.8)
	tween.tween_callback(func() -> void:
		_noise(&"locker_close", 0.2)
		locker.swing(false, 0.7)
		_locker = null
		state = State.WALK)


# --- Talking and reading -----------------------------------------------------

## Shows yellow text at the bottom of the screen, without stopping the player.
func read_text(pages: Array[String]) -> void:
	_hud.dialog.show_text(pages)


## Stands still and listens until everything is said. A hit ends it early.
func talk(dialog: Dialog, talker: Talker) -> void:
	state = State.TALK
	_talker = talker
	_hud.dialog.open(dialog)


func is_talking_to(talker: Talker) -> bool:
	return state == State.TALK and _talker == talker


## The other one has more urgent things to do.
func break_off_talk() -> void:
	_hud.dialog.close()


## Stays in place, but still falls.
func _stand(delta: float) -> void:
	velocity = Vector3(0.0, 0.0 if is_on_floor() else velocity.y - _gravity * delta, 0.0)
	move_and_slide()


func _talk(delta: float) -> void:
	_stand(delta)
	var way := _talker.face_position() - _head.global_position
	var turn := minf(delta * 5.0, 1.0)
	rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), turn)
	_head.rotation.x = lerpf(_head.rotation.x, atan2(way.y, Vector2(way.x, way.z).length()), turn)

	if Input.is_action_just_pressed("move_forward") or Input.is_action_just_pressed("ui_up"):
		_hud.dialog.choose(-1)
	if Input.is_action_just_pressed("move_back") or Input.is_action_just_pressed("ui_down"):
		_hud.dialog.choose(1)
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") \
			or (Input.is_action_just_pressed("hit") and not is_using_menu):
		_hud.dialog.press()


func _stop_talking() -> void:
	if state == State.TALK:
		state = State.WALK


# --- Menu and healing --------------------------------------------------------

## What the mouse should do right now. The menus draw their own pointer.
func mouse_mode() -> Input.MouseMode:
	return Input.MOUSE_MODE_CONFINED_HIDDEN if _hud.has_menu() else Input.MOUSE_MODE_CAPTURED


## The menu on Esc. Whatever the player is doing goes on from there afterwards.
func _open_options() -> void:
	_run.save()
	_hud.options.save_path = RunSave.shown_path()
	_hud.options.open()
	_hud.pause(true)
	Input.mouse_mode = mouse_mode()


func _resume() -> void:
	_hud.pause(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_using_menu else mouse_mode()


func _reset_run() -> void:
	_run.erase()
	get_tree().reload_current_scene()


func _open_menu() -> void:
	if state != State.WALK or _door:
		return
	state = State.MENU
	_hud.menu.open(_belongings(), coins, health, _last_item, _hat.is_worn, mask)
	_hud.pause(true)
	Input.mouse_mode = mouse_mode()


func _open_map() -> void:
	var maps := items.filter(func(item: ItemInfo) -> bool: return item.is_map())
	if state != State.WALK or _door or maps.is_empty():
		return
	state = State.MENU
	_hud.menu.open_map(maps[-1])
	_hud.pause(true)
	Input.mouse_mode = mouse_mode()


func _leave_menu() -> void:
	if _hud.menu.chosen_item():
		_last_item = _hud.menu.chosen_item()
	state = State.WALK
	_resume()


## Everything the player carries.
func _belongings() -> Array[ItemInfo]:
	var all := items.duplicate()
	if equipment.item == Equipment.Item.LANTERN:
		all.append(_gear_item("Lantern", "It dies when it wants to. Any fire lights it again.",
				"res://scenes/items/lantern_model.tscn"))
	elif equipment.item == Equipment.Item.FLASHLIGHT:
		all.append(_gear_item("Flashlight", "Bright. You are not the only one who sees it.",
				"res://scenes/items/flashlight_model.tscn"))
	if pistol.owned:
		all.append(_gear_item("Pistol", "Loaded: %d\nSpare rounds: %d" % [pistol.loaded, pistol.reserve],
				"res://scenes/items/pistol_model.tscn"))
	return all


func _gear_item(gear_name: String, text: String, model: String) -> ItemInfo:
	if gear_name not in _gear:
		_gear[gear_name] = ItemInfo.create(gear_name, text, ItemInfo.Kind.GEAR, model)
	_gear[gear_name].description = text
	return _gear[gear_name]


func _use_item(item: ItemInfo) -> void:
	if item.is_hat:
		change_hat()
		return
	if item.mask > 0:
		change_mask(item)
		return
	state = State.HEAL
	_treated_with = item
	_treatment.start(item)


func _finish_treatment() -> void:
	items.erase(_treated_with)
	health = maxi(health - _treated_with.strength(), 0) as Health
	_hud.mend(health)
	state = State.WALK


## Puts the hat on, or takes it off again.
func change_hat() -> void:
	state = State.HEAL
	_hat.change()


## Puts a mask on, or takes it off if it is the one the player wears.
func change_mask(item: ItemInfo) -> void:
	state = State.HEAL
	_hud.mask.is_worn = false
	_mask.change(null if item == mask else item)


## The view narrows to the eye holes of whatever mask is on the face now.
func _look_through_mask() -> void:
	mask = _mask.worn
	_hud.mask.is_worn = mask != null


## Drops whatever both hands are doing. Nothing is used up.
func _free_hands() -> void:
	_treatment.cancel()
	_hat.cancel()
	_mask.cancel()
	_look_through_mask()
	state = State.WALK


# --- Pistol ------------------------------------------------------------------

func _toggle_pistol() -> void:
	pistol.toggle()
	if pistol.drawn and equipment.is_showing_lantern():
		equipment.toggle_shown()


func _shoot() -> void:
	var aimed := pistol.direction()
	if not pistol.shoot():
		return
	shake(1.0)
	var spread := AIM_SPREAD if pistol.aiming else HIP_SPREAD
	var stray := Vector2.from_angle(randf() * TAU) * randf() * spread
	var side := _camera.global_basis.x * stray.x + _camera.global_basis.y * stray.y
	var direction := (aimed + side).normalized()
	var from := _camera.global_position
	var hit := _ray(from, from + direction * SHOT_RANGE, SOLID_MASK | ENEMY_MASK)
	_recoil += 0.06 if pistol.aiming else 0.09
	if hit.is_empty():
		return
	if hit.collider is Stalker:
		(hit.collider as Stalker).be_shot(global_position, hit.position)
		return
	# Attached to what it hit, so that holes in a door swing along with it.
	var impact: Node3D = IMPACT.instantiate()
	hit.collider.add_child(impact)
	var up := Vector3.RIGHT if absf(hit.normal.y) > 0.9 else Vector3.UP
	impact.global_transform = Transform3D(Basis.looking_at(hit.normal, up), hit.position)


# --- Using things and doors --------------------------------------------------

func _interact(delta: float) -> void:
	if Input.is_action_just_pressed("flashlight"):
		equipment.toggle_flashlight()
	if Input.is_action_just_pressed("hide_item"):
		equipment.toggle_shown()
	if Input.is_action_just_pressed("weapon"):
		_toggle_pistol()

	if _door:
		_hold_door(delta)
		return
	if Input.is_action_just_pressed("hit") and not is_using_menu:
		if pistol.drawn:
			_shoot()
		else:
			_hud.dialog.press()

	if _work_on_planks(delta):
		return

	var door := Door.from_collider(_focus)
	if Input.is_action_just_pressed("interact"):
		if door:
			_use_door(door)
		elif _focus is Ladder:
			_mount_ladder(_focus)
		elif _focus is Interactable and _focus.can_interact(self):
			_focus.interact(self)
			_run.check_collected()
		else:
			_hud.dialog.press()
	elif pistol.drawn:
		if Input.is_action_just_pressed("reload"):
			pistol.reload()
	elif Input.is_action_just_pressed("peek") and door and door.is_closed():
		_start_peek(door)


## Holding E at boards turns their screws, for as long as the player looks at them.
func _work_on_planks(delta: float) -> bool:
	var planks := _focus as Planks
	var door := Door.from_collider(_focus)
	if door and door.barred:
		planks = Planks.of(door)
	if not planks or planks.is_off() or not Input.is_action_pressed("interact") or not find_tool(ItemInfo.Tool.WRENCH) \
			or not (_planks or Input.is_action_just_pressed("interact")):
		_put_wrench_away()
		return false
	_planks = planks
	var aim: Vector3 = _look_ray(interact_reach, LOOK_MASK).get("position", planks.global_position)
	planks.unscrew(aim, _camera.to_global(Vector3(0.35, -0.55, 0.1)), delta)
	return true


func _put_wrench_away() -> void:
	if _planks:
		_planks.rest()
		_planks = null


func _use_door(door: Door) -> void:
	if door.locked and door.design in keys:
		door.unlock()
		return
	_door = door
	_door_hold = 0.0


func _hold_door(delta: float) -> void:
	if global_position.distance_to(_door.global_position) > DOOR_LET_GO_DISTANCE:
		_let_go_of_door()
		return
	if _door.is_stuck():
		_door.rattle(_is_sneaking())  # Keeps rattling for as long as the handle is held.
		if not Input.is_action_pressed("interact"):
			_door = null
		return
	if not Input.is_action_pressed("interact"):
		if _door_hold < DOOR_HOLD_TIME:
			_door.toggle(global_position, _is_sneaking())
		_let_go_of_door()
		return
	_door_hold += delta
	if _door_hold >= DOOR_HOLD_TIME and not _door_grabbed:
		_door_grabbed = true
		_door.grab(global_position)
		_grab_distance = clampf(_flat_to_handle().length(), 0.65, 1.0)
	if _door_grabbed:
		_door.push(Input.get_axis("move_back", "move_forward"), _is_sneaking(), delta)


## While holding a door the player steps along with the handle instead of walking freely.
func _walk_with_door(delta: float) -> void:
	var to_handle := _flat_to_handle()
	var gap := to_handle.length() - _grab_distance
	var step := to_handle.normalized() * clampf(gap * 8.0, -1.2, 1.2) if absf(gap) > 0.03 \
			else Vector3.ZERO
	velocity.x = step.x
	velocity.z = step.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()


func _flat_to_handle() -> Vector3:
	var offset := _door.handle_point(global_position) - global_position
	return Vector3(offset.x, 0.0, offset.z)


func _let_go_of_door() -> void:
	_door_grabbed = false
	_door = null


# --- Items -------------------------------------------------------------------

func add_key(design: LockDesign) -> void:
	if design not in keys:
		keys.append(design)
		_hud.add_key(design)
		var item := ItemInfo.create(design.name + " key", "Fits every lock with this sign on it.",
				ItemInfo.Kind.KEY, "res://scenes/items/key.tscn")
		item.design = design
		take_item(item)


## Something that shows up in the menu, such as a book or a bandage.
func take_item(item: ItemInfo) -> void:
	if item.pickup_sound():
		_noise(item.pickup_sound(), 0.15)
	else:
		Sounds.make_noise(global_position, 0.05)
	items.append(item)
	_last_item = item
	_hud.pickups.add_item(item.name)


func take_coins(amount: int) -> void:
	_noise(&"coins", 0.15)
	coins += amount
	_hud.pickups.add_coins(amount)


## Picks up a light and returns the one that has to be left behind, if any.
func take_light(item: Equipment.Item) -> Equipment.Item:
	_noise(&"pickup_metal", 0.2)
	return equipment.take(item)


func take_pistol() -> void:
	_noise(&"pickup_metal", 0.2)
	pistol.take()
	# Goes straight into the hand, unless that would cost the player a lit lantern.
	if not equipment.is_showing_lantern():
		pistol.drawn = true


func take_magazine() -> void:
	_noise(&"pickup_metal", 0.2)
	pistol.add_magazine()


# --- Saving ------------------------------------------------------------------

## Everything the player has, for run_save.gd.
func describe() -> Dictionary:
	return {
		"keys": keys.map(func(design: LockDesign) -> String: return design.resource_path),
		"items": items.map(func(item: ItemInfo) -> Dictionary: return item.to_data()),
		"coins": coins, "hat": _hat.is_worn, "mask": mask.resource_path if mask else "", "light": equipment.item,
		"pistol": [pistol.owned, pistol.loaded, pistol.reserve],
	}


func restore(data: Dictionary, saved_health: int) -> void:
	for path: String in data.get("keys", []):
		if ResourceLoader.exists(path):
			keys.append(load(path))
			_hud.add_key(keys[-1])
	for item: Dictionary in data.get("items", []):
		if ResourceLoader.exists(item.get("file", item.get("model", ""))):
			items.append(ItemInfo.from_data(item))
	coins = data.get("coins", 0)
	_hat.wear(data.get("hat", false))
	for item in items:
		if item.mask > 0 and item.resource_path == data.get("mask", ""):
			_mask.wear(item)
			_look_through_mask()
	if data.get("light", Equipment.Item.NONE) != Equipment.Item.NONE:
		equipment.take(data.light)
	var gun: Array = data.get("pistol", [false, 0, 0])
	pistol.owned = gun[0]
	pistol.loaded = mini(gun[1], Pistol.MAGAZINE_SIZE)
	pistol.reserve = gun[2]
	health = clampi(saved_health, 0, Health.BROKEN) as Health
	if health != Health.NORMAL:
		_hud.show_health(health)


# --- Keyholes ----------------------------------------------------------------

func _start_peek(door: Door) -> void:
	state = State.PEEK
	velocity = Vector3.ZERO
	_peek_door = door
	_peek_look = Vector2.ZERO
	_peek_ready = false
	_hands.visible = false
	equipment.visible = false
	_peek_camera.global_transform = _camera.global_transform
	_peek_camera.fov = LOOK_FOV
	_peek_camera.make_current()

	var view := door.keyhole_view(global_position, false)
	_peek_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_peek_tween.tween_property(_peek_camera, "global_transform", view, 0.4)
	_peek_tween.parallel().tween_property(_peek_camera, "fov", KEYHOLE_FOV, 0.4)
	_peek_tween.tween_callback(func() -> void:
		var far_side := door.keyhole_view(global_position, true)
		_peek_basis = far_side.basis
		_peek_camera.global_transform = far_side
		_hud.show_keyhole(true)
		_peek_ready = true)


func _update_peek() -> void:
	var leave := not _peek_door.is_closed()
	for action in ["peek", "interact", "move_back", "jump"]:
		leave = leave or Input.is_action_just_pressed(action)
	if leave:
		_stop_peeking()
	elif _peek_ready:
		_peek_camera.global_basis = _peek_basis \
				* Basis.from_euler(Vector3(_peek_look.y, _peek_look.x, 0.0))


func _stop_peeking() -> void:
	_peek_tween.kill()
	_peek_door = null
	_hud.show_keyhole(false)
	_hands.visible = true
	equipment.visible = true
	_camera.make_current()
	state = State.WALK


# --- On-screen hints ---------------------------------------------------------

func _update_prompt() -> void:
	if Engine.get_physics_frames() % 6 != 0:
		return
	var icon := HandIcon.Kind.NONE
	var lines: Array[String] = []
	if state == State.WALK and not pistol.aiming:
		if _door_grabbed or _planks:
			pass  # Nothing may block the view of what the hands do.
		elif Door.from_collider(_focus) or _focus is Ladder:
			icon = HandIcon.Kind.USE
		elif _focus is Interactable:
			if _focus.can_interact(self):
				var label: String = _focus.label(self)
				if label:
					lines.append(label)
				else:
					icon = HandIcon.Kind.USE
	_hud.show_ammo(pistol.drawn and state not in [State.TALK, State.MENU, State.HEAL], pistol.loaded)
	_hud.pickups.visible = state not in [State.MENU, State.HEAL]
	_hud.show_state(icon, "\n".join(lines), state not in [State.PEEK, State.HIDE, State.TALK, State.MENU, State.HEAL] and not pistol.aiming and not _door_grabbed)
