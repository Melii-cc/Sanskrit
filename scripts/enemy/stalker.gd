class_name Stalker
extends CharacterBody3D
## Hunts the player by sight and sound. A hit costs them one level of health, and slows him
## down for long enough to get away.
## Where he patrols is decided by the PatrolGrid.

enum State {
	PATROL,  ## Walking to whichever block he is least sure about.
	INVESTIGATE,  ## Going to a noise.
	SEARCH,  ## Checking the blocks around the last sign of the player.
	CHASE,
	LOST,  ## Running to where he last saw the player.
	LISTEN,  ## Standing still there, with sharper ears.
	HUNCH,  ## Found nothing, and wanders off in roughly the right direction.
	CHECK_LOCKER,
	# He sees the player but has no way to them:
	CUT_OFF,  ## Trying the tiles around them one by one.
	GO_BACK,  ## Returning to where he last saw them from.
	WAIT,  ## Staring at them from there.
	RETREAT,  ## Pretending to leave.
	AMBUSH,  ## Coming back to catch them off guard.
	STRIKE,
}

const SIGHT_MASK := 1 | 4 | 32  ## Walls, doors, and the seals around doors.
const IGNORED_LEVELS := 3  ## Bars on the sound meter that he only notices from close by.
const EARSHOT := 40.0  ## Metres that the loudest possible sound carries. Quieter ones less.
const CHASE_GRACE := 0.7  ## Seconds out of sight before he has lost the player.
const LISTEN_TIME := 4.0
const SEARCH_SPOTS := 4
const STRIKE_DISTANCE := 1.4
const STRIKE_REACH := 1.9  ## How far away a hit still lands once he has started it.
const STRIKE_HEIGHT := 1.8  ## How far above or below him he can hit, enough for any spot on stairs.
const STRIKE_WINDUP := 0.35
const STRIKE_TIME := 0.8
const STRIKE_COOLDOWN := 1.2  ## Seconds after a hit before he can raise his arm again,
const LOCKER_COOLDOWN := 3.0  ## or after dragging someone out of a locker, who can't run right away.
const LUNGE_DISTANCE := 0.9  ## He keeps coming this close while raising his arm.
const SLOW_TIME := 3.0  ## After a hit he is slowed for this long,
const SLOW_PACE := 0.3  ## to this share of his speed.
const SLASH_START := 0.27  ## The arm comes down between these two moments of a strike,
const SLASH_END := 0.38
const RECOVER_START := 0.5  ## and then he straightens up again.
const CENSOR_RADIUS := 0.25  ## Size of the mosaic over his head.
const EYES := Vector3(0.0, 1.76, -0.12)  ## Where he sees from, however he bends.
const THINK_TIME := 0.1  ## Seconds between updates of the patrol grid.
const NO_WAY_TIME := 0.7  ## Seconds without a way to the player before he tries something else.
const PLOYS: Array[State] = [State.CUT_OFF, State.GO_BACK, State.WAIT, State.RETREAT, State.AMBUSH]
const WAIT_TIME := 2.5
const RETREAT_TILES := 5
const BORED_TIME := 25.0  ## After all that, seconds without falling for it again.
const LOCKER_DOUBT := 35.0  ## Below this percentage he looks inside of lockers,
const HURRY_DOUBT := 30.0  ## and below this one he runs there.

@export var patrol_speed := 1.3
@export var alert_speed := 1.9
@export var hurry_speed := 2.3
@export var chase_speed := 2.7
@export var turn_speed := 4.5

@export_group("Sight")
@export var sight_range := 13.0
@export var sight_range_lit := 18.0  ## When the player carries a burning light.
@export var crouch_factor := 0.6
@export var sight_angle := 55.0  ## Degrees to each side.
@export var close_range := 1.6  ## Notices the player from any side.

## Set from the debug menu: he neither sees nor hears the player.
var ignores_player := false:
	set(value):
		ignores_player = value
		if value and state != State.PATROL:
			_enter(State.PATROL)

var state := State.PATROL
var sees_player := false
var notice := 0.0  ## Rises to 1 while the player is in view, then he is sure.
var clue := Vector3.INF  ## The last place he saw or heard the player.
var last_noise := ""  ## For the debug menu.
var path := PackedVector3Array()

var _step := 0  ## The next point on the path.
var _pause := 0.0
var _timer := 0.0
var _unseen := 0.0
var _repath := 0.0
var _seen_place := Vector3i.MAX
var _spots: Array[int] = []
var _hurried := false
var _has_struck := false
var _side := 1.0  ## Which arm he strikes with: 1 for the right, -1 for the left.
var _slow := 0.0
var _cooldown := 0.0
var _think := 0.0
var _place := Vector3i.MAX
var _no_way := 0.0
var _tried: Array[int] = []
var _vantage := Vector3.ZERO  ## Where he last saw the player from, while he can't reach them.
var _bored := 0.0
var _reach_check := 0.0
var _lockers: Array[Locker] = []  ## Still to be looked into.
var _locker: Locker
var _locker_open := false
var _resume := State.PATROL
var _stuck_time := 0.0
var _stuck_at := Vector3.ZERO
var _walked := 0.0
var _time := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _player: Player
var _walkable: Walkable
var _grid: PatrolGrid

@onready var _model: Node3D = $Model
@onready var _head: Node3D = $Model/Head
@onready var _limbs: Array[Node3D] = [$Model/LegLeft, $Model/LegRight, $Model/ArmRight, $Model/ArmLeft]


func _ready() -> void:
	add_to_group(&"stalker")
	Sounds.noise_made.connect(_hear)
	# The rest of the level may not be ready yet.
	await get_tree().physics_frame
	_player = get_tree().get_first_node_in_group(&"player")
	_grid = get_tree().get_first_node_in_group(&"patrol_grid")
	_walkable = get_tree().get_first_node_in_group(&"walkable")
	_walkable.changed.connect(_learn_map)
	if _walkable.is_built:
		_learn_map()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"censored_head", Vector4.ZERO)


func _process(_delta: float) -> void:
	# ps2_filter.gdshader draws the mosaic there.
	var at := _head.global_position
	RenderingServer.global_shader_parameter_set(&"censored_head",
			Vector4(at.x, at.y, at.z, CENSOR_RADIUS))


func _learn_map() -> void:
	_grid.survey(_walkable, global_position)
	if not path.is_empty():
		_go_to(path[-1])


func _physics_process(delta: float) -> void:
	if not _grid or not _grid.is_known:
		return
	_time += delta
	_bored = maxf(_bored - delta, 0.0)
	_slow = maxf(_slow - delta, 0.0)
	_cooldown = maxf(_cooldown - delta, 0.0)
	_note_lockers()
	_think += delta
	var place := _grid.place_at(global_position)
	if _think >= THINK_TIME or place != _place:
		_place = place
		_grid.tick(_think, global_position)
		_think = 0.0
	_watch(delta)

	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	if state == State.CHASE:
		_chase(delta)
	elif state == State.STRIKE:
		_strike(delta)
	elif _pause > 0.0:
		_pause -= delta
	else:
		_act(delta)
	move_and_slide()
	_animate(delta)


# --- Deciding ----------------------------------------------------------------

func _enter(new_state: State) -> void:
	if _locker_open:
		_locker_open = false
		if _player.hiding_place() != _locker:
			_locker.swing(false, 0.8)
	state = new_state
	_pause = 0.0
	path.clear()
	match state:
		State.CHASE:
			_unseen = 0.0
			_repath = 0.0
			_no_way = 0.0
		State.INVESTIGATE, State.LOST:
			_go_to(clue)
		State.LISTEN:
			_timer = LISTEN_TIME
		State.SEARCH:
			_spots = _grid.close_to(clue, SEARCH_SPOTS)
			for locker: Locker in get_tree().get_nodes_in_group(&"lockers"):
				var place := _grid.place_at(locker.global_position)
				if PatrolGrid.steps_between(place, _grid.place_at(clue)) <= 2:
					_doubt_locker(locker)
		State.HUNCH:
			var tile := _grid.roughly_towards(global_position, _player.global_position)
			if tile < 0:
				tile = _grid.most_doubtful(global_position)
			_go_to_tile(tile)
		State.CHECK_LOCKER:
			_timer = 0.0
			_go_to(_locker.check_point())
		State.CUT_OFF:
			_vantage = global_position
			_tried.clear()
			_try_next_tile()
		State.GO_BACK:
			_go_to(_vantage)
		State.WAIT:
			_timer = 0.0
		State.RETREAT:
			_go_to_tile(_grid.step_back(global_position, clue, RETREAT_TILES))
		State.STRIKE:
			_timer = 0.0
			_has_struck = false
			_side = -_side
			_go_to(clue)
		State.AMBUSH:
			_timer = 0.0
			_go_to_tile(_grid.closest_beside(clue, global_position, []))


func _act(delta: float) -> void:
	match state:
		State.PATROL:
			if _start_locker_check():
				return
			if _follow_path(_pace(patrol_speed), delta):
				_go_to_tile(_grid.most_doubtful(global_position))
				if randf() < 0.3:
					_pause = randf_range(0.8, 2.0)
		State.INVESTIGATE:
			if _follow_path(_pace(alert_speed), delta):
				_enter(State.SEARCH)
				_pause = 1.5
		State.LOST:
			if _follow_path(chase_speed, delta):
				_enter(State.LISTEN)
		State.LISTEN:
			_timer -= delta
			if _timer <= 0.0:
				_enter(State.SEARCH)
		State.SEARCH:
			if _follow_path(_pace(alert_speed), delta):
				if _start_locker_check():
					return
				if _spots.is_empty():
					_enter(State.HUNCH)
				else:
					_go_to(_grid.spot(_spots.pop_front()))
					_pause = 1.0
		State.HUNCH:
			if _follow_path(_pace(patrol_speed), delta):
				_enter(State.PATROL)
				_pause = 1.5
		State.CHECK_LOCKER:
			if _follow_path(_pace(alert_speed), delta):
				_check_locker(delta)
		State.CUT_OFF:
			if _follow_path(hurry_speed, delta):
				_try_next_tile()
		State.GO_BACK:
			if _follow_path(alert_speed, delta):
				_enter(State.WAIT)
		State.WAIT:
			_turn_to(clue, delta)
			_timer += delta
			if _timer > WAIT_TIME:
				_enter(State.RETREAT if sees_player else State.PATROL)
			elif _timer > WAIT_TIME * 0.5 and not sees_player:
				_enter(State.PATROL)
		State.RETREAT:
			if _follow_path(patrol_speed, delta):
				_enter(State.AMBUSH)
				_pause = 1.5
		State.AMBUSH:
			if _follow_path(hurry_speed, delta):
				_turn_to(clue, delta)
				_timer += delta
				if _timer > 2.0:
					_bored = BORED_TIME
					_enter(State.PATROL)


## Picks a new goal right away if he is only patrolling.
func reconsider() -> void:
	if state == State.PATROL:
		path.clear()
		_pause = 0.0


## He runs towards places he strongly doubts.
func _pace(normal: float) -> float:
	return hurry_speed if _hurried else normal


## Walks to the next tile around the player that he has not tried yet.
func _try_next_tile() -> void:
	var tile := _grid.closest_beside(clue, global_position, _tried)
	if tile < 0:
		_enter(State.GO_BACK)
		return
	_tried.append(tile)
	_go_to_tile(tile)


# --- Lockers -----------------------------------------------------------------

## Entering a tile makes him sure about it, so its lockers have to be noted just before that.
func _note_lockers() -> void:
	for locker: Locker in get_tree().get_nodes_in_group(&"lockers"):
		if _grid.place_at(locker.global_position) == _grid.place_at(global_position):
			_doubt_locker(locker)


func _doubt_locker(locker: Locker) -> void:
	if _grid.percent_at(locker.global_position) < LOCKER_DOUBT and locker not in _lockers:
		_lockers.append(locker)


func _start_locker_check() -> bool:
	while not _lockers.is_empty():
		_locker = _lockers.pop_front()
		if _walkable.can_reach(global_position, _locker.check_point()):
			_resume = state
			_enter(State.CHECK_LOCKER)
			return true
	return false


func _check_locker(delta: float) -> void:
	_turn_to(_locker.global_position, delta)
	_timer += delta
	if _timer > 0.6 and not _locker_open:
		_locker_open = true
		_locker.swing(true, 0.6)
		Sounds.play(&"creak_short", _locker.global_position, 0.5, false)
	if _timer > 1.3 and _player.hiding_place() == _locker and not ignores_player:
		_player.find_in_locker()
		notice = 1.0
		clue = _player.global_position
		_enter(State.CHASE)
	elif _timer > 2.6:
		var spots := _spots
		_enter(_resume)
		_spots = spots  # Goes on with the search where he left it.


func _chase(delta: float) -> void:
	_unseen = 0.0 if sees_player else _unseen + delta
	if _unseen > CHASE_GRACE:
		_enter(State.LOST)
		return
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.25
		_go_to(clue)
		_no_way = 0.0 if _walkable.can_reach(global_position, clue) else _no_way + 0.25
		if sees_player and _no_way > NO_WAY_TIME:
			_enter(State.CUT_OFF)
			return
	if sees_player and _no_way == 0.0 and _is_within(STRIKE_DISTANCE):
		_turn_to(clue, delta)
		if _cooldown == 0.0:
			_enter(State.STRIKE)
		return
	_follow_path(chase_speed, delta)


## Whether his arm gets to the player. Height is separate, so that stairs don't shorten his reach.
func _is_within(reach: float) -> bool:
	var way := _player.global_position - global_position
	return _flat(way).length() < reach and absf(way.y) < STRIKE_HEIGHT


func _strike(delta: float) -> void:
	_turn_to(clue, delta)
	_timer += delta
	if _timer >= STRIKE_WINDUP and not _has_struck:
		_has_struck = true
		Sounds.play(&"whoosh", global_position, 0.8, false)
		if sees_player and _is_within(STRIKE_REACH):
			_cooldown = LOCKER_COOLDOWN if _player.hiding_place() else STRIKE_COOLDOWN
			_player.be_hit()
			_slow = SLOW_TIME
	elif not _has_struck and not _is_within(LUNGE_DISTANCE):
		_follow_path(chase_speed, delta)
	elif _timer >= STRIKE_TIME:
		_enter(State.CHASE)


# --- Senses ------------------------------------------------------------------

func _watch(delta: float) -> void:
	sees_player = not ignores_player and _can_see_player()
	if not sees_player:
		notice = maxf(notice - delta * 0.5, 0.0)
		_seen_place = Vector3i.MAX
		return
	var distance := global_position.distance_to(_player.global_position)
	notice += delta / lerpf(0.2, 1.3, clampf(distance / sight_range, 0.0, 1.0))
	if notice < 1.0 and state not in [State.CHASE, State.STRIKE, State.LOST] and state not in PLOYS:
		return
	notice = 1.0
	_reach_check -= delta
	var has_way := false
	if (state in PLOYS or _bored > 0.0) and _reach_check <= 0.0:
		_reach_check = 0.25
		has_way = _walkable.can_reach(global_position, _player.global_position)
	if _bored > 0.0 and state not in [State.CHASE, State.STRIKE] and not has_way:
		return
	clue = _player.global_position
	var place := _grid.place_at(clue)
	if place != _seen_place:
		_seen_place = place
		_grid.seen(clue)
		_lockers.clear()
	if state == State.CUT_OFF:
		_vantage = global_position
	if state not in [State.CHASE, State.STRIKE] and (has_way or state not in PLOYS):
		_enter(State.CHASE)


func _can_see_player() -> bool:
	if _player.is_out_of_sight():
		return false
	var eyes := to_global(EYES)
	var reach := sight_range_lit if _player.equipment.gives_light() \
			else sight_range * (crouch_factor if _player.is_crouching else 1.0)
	var way := _player.eye_position() - eyes
	if way.length() > reach:
		return false
	# While chasing he keeps his eyes on the player.
	var angle := 85.0 if state in [State.CHASE, State.STRIKE] else sight_angle
	if way.length() > close_range \
			and _flat(-_head.global_basis.z).angle_to(_flat(way)) > deg_to_rad(angle):
		return false
	return _is_clear(eyes, _player.eye_position()) \
			or _is_clear(eyes, _player.global_position + Vector3.UP * 0.5)


## Whether nothing blocks the view. Windows don't.
func _is_clear(from: Vector3, to: Vector3) -> bool:
	return _look_along(from, to) == to


## How far he can see at an angle to where his head is turned, for the debug menu.
func view_end(angle: float) -> Vector3:
	var eyes := to_global(EYES)
	var way := _flat(-_head.global_basis.z).normalized().rotated(Vector3.UP, -angle)
	return _look_along(eyes, eyes + way * sight_range)


## Follows a line of sight and returns where something blocks it, or else its end.
func _look_along(from: Vector3, to: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from, to, SIGHT_MASK, [get_rid()])
	# Only reached with someone inside of a locker once he has opened it.
	if _player.hiding_place():
		query.exclude += [_player.hiding_place().get_rid()]
	for i in 4:
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return to
		if not (hit.collider as Node).is_in_group(&"see_through"):
			return hit.position
		query.exclude += [hit.rid]
	return from


func _hear(at: Vector3, loudness: float) -> void:
	if ignores_player or not _grid or not _grid.is_known or process_mode == PROCESS_MODE_DISABLED:
		return
	var level := roundi(loudness * SoundMeter.BARS)
	if level == 0:
		return
	var blocks := PatrolGrid.steps_between(_grid.place_at(at), _grid.place_at(global_position))
	var is_heard := global_position.distance_to(at) < loudness * EARSHOT
	if level <= IGNORED_LEVELS:
		is_heard = blocks <= (2 if state == State.LISTEN else 1)
	last_noise = "level %d, %s, %s" % [level,
			"other floor" if blocks == PatrolGrid.UNRELATED else "%d tiles away" % blocks, "heard" if is_heard else "ignored"]
	if not is_heard:
		return
	_grid.heard(at)
	if state in [State.CHASE, State.STRIKE]:
		return  # He is already looking at them.
	clue = at
	if state not in PLOYS:
		_enter(State.INVESTIGATE)


# --- Moving ------------------------------------------------------------------

func _go_to(point: Vector3) -> void:
	path = _walkable.path(global_position, point)
	_hurried = _grid.percent_at(point) < HURRY_DOUBT
	_step = 1
	_stuck_time = 0.0


func _go_to_tile(tile: int) -> void:
	if tile >= 0:
		_go_to(_grid.spot(tile))


## Takes a step along the path. Returns true once it is finished.
func _follow_path(speed: float, delta: float) -> bool:
	while _step < path.size():
		# Corners have to be met closely, or his shoulders would cut through them.
		var near := 0.25 if _step == path.size() - 1 else 0.08
		if _flat(path[_step] - global_position).length() > near:
			break
		_step += 1
	if _step >= path.size():
		return true
	_turn_to(path[_step], delta)
	_stuck_time += delta
	if _stuck_time > 2.5:
		path.clear()
		return true
	if _open_door_ahead():
		return false

	var way := _flat(path[_step] - global_position).normalized()
	# Slows down in turns instead of sliding sideways.
	var facing := maxf(way.dot(_flat(-global_basis.z)), 0.0)
	var pace := speed * facing * (SLOW_PACE if _slow > 0.0 else 1.0)
	velocity.x = way.x * pace
	velocity.z = way.z * pace

	if global_position.distance_to(_stuck_at) > (0.1 if _slow > 0.0 else 0.3):
		_stuck_at = global_position
		_stuck_time = 0.0
	return false


## Opens a door that is in the way. Returns true while he has to wait for it.
func _open_door_ahead() -> bool:
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if absf(door.global_position.y - global_position.y) > 1.5:
			continue
		var panel := door.panel_transform()
		var hinge := _flat(panel.origin)
		var edge := _flat(panel * Vector3(1.0, 0.0, 0.0))
		var from := _flat(global_position)
		if Geometry3D.get_closest_point_to_segment(from, hinge, edge).distance_to(from) > 1.1:
			continue
		for i in range(_step, mini(_step + 2, path.size())):
			var to := _flat(path[i])
			var closest := Geometry3D.get_closest_points_between_segments(from, to, hinge, edge)
			var gap := closest[0].distance_to(closest[1])
			if door.is_wide_open():
				# Just swung into his way. The map is about to lead him around it.
				if gap < 0.28 and not _walkable.is_up_to_date():
					return true
			elif gap < 0.35:
				door.push_open(global_position)
				return true
			from = to
	return false


func _turn_to(point: Vector3, delta: float) -> void:
	var way := _flat(point - global_position)
	if way.length() > 0.01:
		rotation.y = rotate_toward(rotation.y, atan2(-way.x, -way.z), turn_speed * delta)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


# --- Body --------------------------------------------------------------------

func _animate(delta: float) -> void:
	var speed := _flat(velocity).length()
	var before := floori(_walked)
	_walked += speed * delta / 0.75
	if floori(_walked) != before:
		Sounds.play(&"step", global_position, 0.6 if speed > 2.0 else 0.4, false)
	var swing := sin(_walked * PI) * minf(speed * 0.35, 0.7)
	for i in _limbs.size():
		_limbs[i].rotation.x = lerpf(_limbs[i].rotation.x, swing if i % 2 == 0 else -swing, 0.2)

	_pose_strike(delta)

	# Looks around when standing, sways a little when walking, and stares when chasing.
	var look := sin(_time * 1.5) * (1.2 if speed < 0.1 else 0.35)
	if state in [State.CHASE, State.STRIKE, State.WAIT, State.CHECK_LOCKER]:
		look = 0.0
		look = -_model.rotation.y  # The face stays on the player while the body twists.
	_head.rotation.y = lerpf(_head.rotation.y, look, minf(delta * (25.0 if state == State.STRIKE else 5.0), 1.0))


## Rears up with one arm far back, throws his whole body into the blow and hangs there bent over.
func _pose_strike(delta: float) -> void:
	var rear := 0.0
	var slash := 0.0
	if state == State.STRIKE:
		var rest := smoothstep(RECOVER_START, STRIKE_TIME, _timer)
		slash = smoothstep(SLASH_START, SLASH_END, _timer) * (1.0 - rest)
		rear = smoothstep(0.0, SLASH_START * 0.8, _timer) * (1.0 - smoothstep(SLASH_START, SLASH_END, _timer))
	var arm: Node3D = _limbs[2] if _side > 0.0 else _limbs[3]
	var other: Node3D = _limbs[3] if _side > 0.0 else _limbs[2]
	var speed := minf(delta * (60.0 if state == State.STRIKE else 9.0), 1.0)
	_model.rotation.x = lerpf(_model.rotation.x, rear * 0.16 - slash * 0.1, speed)
	_model.rotation.y = lerpf(_model.rotation.y, _side * (slash * 0.4 - rear * 0.55), speed)
	_model.position.z = lerpf(_model.position.z, rear * 0.12 - slash * 0.02, speed)
	_head.rotation.z = lerpf(_head.rotation.z, _side * (rear * 0.45 - slash * 0.3), speed)
	_head.rotation.x = lerpf(_head.rotation.x, slash * 0.3, speed)
	arm.rotation.z = lerpf(arm.rotation.z, _side * (rear * 0.7 - slash * 0.95), speed)
	other.rotation.z = lerpf(other.rotation.z, -_side * (rear * 0.35 + slash * 0.5), speed)
	# His arms get longer than they should be.
	arm.scale.y = lerpf(arm.scale.y, 1.0 + (rear + slash) * 0.12, speed)
	other.scale.y = lerpf(other.scale.y, 1.0, speed)
	if state == State.STRIKE:
		arm.rotation.x = lerpf(arm.rotation.x, rear * 2.5 + slash * 1.15, speed)
		other.rotation.x = lerpf(other.rotation.x, rear * 0.7 - slash * 0.8, speed)
		_limbs[0].rotation.x = lerpf(_limbs[0].rotation.x, _side * (slash * 0.55 - rear * 0.2), speed)
		_limbs[1].rotation.x = lerpf(_limbs[1].rotation.x, -_side * (slash * 0.55 - rear * 0.2), speed)
