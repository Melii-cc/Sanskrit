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
	LEAVE,  ## Walking far away. The first time he comes back from there, the second time he doesn't.
	RETURN,  ## Coming back once.
	STRIKE,
	STARE,  ## Has seen the player through a window, and watches them through it for a while.
	FEED,  ## Eating somebody else.
	STUNNED,  ## Shot, and lying on the floor for a while.
}

const SIGHT_MASK := 1 | 4 | 32  ## Walls, doors, and the seals around doors.
const IGNORED_LEVELS := 3  ## Bars on the sound meter that he only notices from close by.
const HEARING := 3  ## Tiles that ordinary sounds carry,
const LOCKER_HEARING := 2  ## and those from inside of a locker, however loud.
const LOUD := 0.38  ## From this loudness on (landing from a fall, shots) sounds carry further:
const EARSHOT := 40.0  ## this many metres for the loudest possible one, and less for others.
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
const SLOW_TIME := 4.2  ## After a hit he is slowed for this long,
const SLOW_PACE := 0.1  ## to this share of his speed.
const SLASH_START := 0.27  ## The arm comes down between these two moments of a strike,
const SLASH_END := 0.38
const RECOVER_START := 0.5  ## and then he straightens up again.
const CENSOR_RADIUS := 0.25  ## Size of the mosaic over his head.
const EYES := Vector3(0.0, 1.76, -0.12)  ## Where he sees from, however he bends.
const FALL_TIME := 0.5  ## Seconds until he is on the floor after a shot or a stab,
const DOWN_TIME := 6.0  ## until he starts to get up after a shot,
const RISE_TIME := 1.8  ## and that he needs for it.
const STAB_TIME := 4.0  ## Seconds that a knife stops him for, all in all.
const KNIFE := preload("res://scenes/items/knife_model.tscn")
const KNIFE_PLACE := Vector3(0.05, 1.28, -0.2)  ## Where it sticks in him.
const BODY_LAYER := 16
const DOOR_PATIENCE := 3.0  ## Seconds he tries to shove an open door out of his way,
const DOOR_ROOM := 1.45  ## from this far away from its hinge.
const THINK_TIME := 0.1  ## Seconds between updates of the patrol grid.
const NO_WAY_TIME := 0.7  ## Seconds without a way to the player before he tries something else.
const GIVING_UP: Array[State] = [State.LEAVE, State.RETURN]
const LEAVE_TILES := 10  ## How far away from the player he goes at least, if there is room.
const TRUST_TILES := 5  ## When he leaves for good, all tiles this close to the player
const TRUST_GAIN := 90.0  ## get so many percent.
const BORED_TIME := 45.0  ## After that, seconds without caring about a player he can't get to.
const FOOLED_AFTER := 10.0  ## Seconds of patrolling until somebody in a mask passes for a mannequin.
const STIR_RANGE := 6.0  ## How close he notices a mannequin that moves, in metres.
const STARE_TIME := 4.5
const STARE_GAP := 0.7  ## Metres he keeps from the glass.
const STARE_PAUSE := 25.0  ## Seconds before he does that again instead of coming right away.
const PREY_SIGHT := 9.0
const FEED_PRIVACY := 1.5  ## Over a body, he only cares about a player closer than this.
const FEED_LOUD := 0.9  ## Only a shot makes him look up.
const FEED_REACH := 0.8  ## Metres from him to somebody he grabs,
const MEAL_REACH := 1.35  ## and to a body on the floor.
const GRAB_TIME := 0.45  ## Moments of a meal, in seconds.
const KILL_TIME := 1.7
const FEAST_TIME := 2.9
const BITE_GAP := 0.85
const CLIMB_SPEED := 0.42  ## He is no good on ladders.
const MOUNT_SPEED := 0.75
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
		if value and state not in [State.PATROL, State.STUNNED]:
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
var _window: Node3D  ## The window he sees the player through, if any.
var _stare_wait := 0.0
var _prey: Talker
var _prey_wait := 0.0
var _bites := 0
var _ladder: Ladder  ## The one he is on.
var _climb: Array[Vector3] = []  ## The points he still has to pass on it.
var _climbed := 0.0
var _swipe := 0.0
var _down_time := DOWN_TIME  ## When he starts to get up this time.
var _knife: Node3D  ## Sticks in him until he is up again.
var _door_to_shut: Door
var _door_wait := 0.0
var _has_lost_them := false  ## Was right behind the player a moment ago.
var _fall_turn := 0.0  ## How far his body turns while it falls,
var _fall_lean := 0.0  ## and how far it tips over, up to lying on whatever is there.
var _fall_shift := Vector3.ZERO  ## Away from a wall that he would lie in.
var _goal := Vector3.ZERO
var _full_at := INF  ## When the meal was over, on the same clock as the moments above.
var _think := 0.0
var _place := Vector3i.MAX
var _no_way := 0.0
var _has_left := false  ## Once already, because he can't get to the player.
var _bored := 0.0
var _patrolled := 0.0  ## How long he has been patrolling without a break.
var _is_fooled := false  ## He takes the player for a mannequin.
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
@onready var _smear: Node3D = $Model/Head/Ketchup
@onready var _bloody: Array[Node3D] = [$Model/ArmLeft/Blood, $Model/ArmRight/Blood]
@onready var _limbs: Array[Node3D] = [$Model/LegLeft, $Model/LegRight, $Model/ArmRight, $Model/ArmLeft]


func _ready() -> void:
	add_to_group(&"stalker")
	for blood: Node3D in _bloody:
		Ketchup.stain(blood)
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
	if _grid.is_known:
		if not path.is_empty():
			_go_to(path[-1])
		_grid.survey(_walkable, _footing())
		return
	await _grid.survey(_walkable, _footing())
	if _grid.is_known and state == State.PATROL:
		_go_to_tile(_grid.random_indoors())  # Nobody can know where he is at the start.


## Where he stands. Halfway up a ladder there is no floor to start from.
func _footing() -> Vector3:
	return _ladder.bottom_point() if _ladder else global_position


func _physics_process(delta: float) -> void:
	if not _grid or not _grid.is_known:
		return
	_time += delta
	_bored = maxf(_bored - delta, 0.0)
	_slow = maxf(_slow - delta, 0.0)
	_cooldown = maxf(_cooldown - delta, 0.0)
	_stare_wait = maxf(_stare_wait - delta, 0.0)
	_prey_wait = maxf(_prey_wait - delta, 0.0)
	_think += delta
	var place := _grid.place_at(global_position)
	if _think >= THINK_TIME or place != _place:
		_note_lockers()
		if place != _place and not _ladder and _grid.is_mistaken(global_position):
			_grid.survey(_walkable, _footing(), true)  # Obviously he can get here.
		_place = place
		_grid.tick(_think, global_position)
		_think = 0.0
	if state == State.STUNNED:
		_lie(delta)
		return
	_watch(delta)

	if _ladder:
		_climb_on(delta)
		_animate(delta)
		return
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
			Sounds.play(&"locker_close", _locker.global_position, 0.5, false)
	if state == State.FEED:
		_prey.let_go()
	if state == State.STUNNED:
		collision_layer = BODY_LAYER
		if _knife:
			_knife.queue_free()
			_knife = null
	state = new_state
	_door_to_shut = null
	_pause = 0.0
	path.clear()
	match state:
		State.CHASE:
			_unseen = 0.0
			_repath = 0.0
			_no_way = 0.0
		State.INVESTIGATE, State.LOST:
			_has_lost_them = state == State.LOST
			_go_to(clue)
		State.LISTEN:
			_timer = LISTEN_TIME
		State.SEARCH:
			_spots = _grid.close_to(clue, SEARCH_SPOTS)
			_suspect_lockers()
			_has_lost_them = false
		State.HUNCH:
			var tile := _grid.roughly_towards(global_position, _player.global_position)
			if tile < 0:
				tile = _grid.most_doubtful(global_position)
			_go_to_tile(tile)
		State.CHECK_LOCKER:
			_timer = 0.0
			_go_to(_locker.check_point())
		State.LEAVE:
			if _has_left:
				_bored = BORED_TIME
				_grid.trust(clue, TRUST_TILES, TRUST_GAIN)
			_go_to_tile(_grid.far_from(clue, global_position, LEAVE_TILES))
		State.RETURN:
			_go_to_tile(_grid.closest_beside(clue, global_position))
		State.STRIKE:
			_timer = 0.0
			_has_struck = false
			_side = -_side
			_go_to(clue)
		State.STARE:
			_timer = 0.0
			_unseen = 0.0
			_go_to(_stare_point())
		State.FEED:
			_timer = 0.0
			_bites = 0
			_full_at = INF
			var way := _flat(global_position - _prey.meal_point()).normalized()
			_go_to(_prey.meal_point() + way * _meal_distance())
		State.STUNNED:
			_timer = 0.0
			collision_layer = 0  # Nobody bumps into where he was standing.
			sees_player = false
			notice = 0.0


func _act(delta: float) -> void:
	match state:
		State.PATROL:
			if _find_prey() or _start_locker_check():
				return
			if _follow_path(_pace(patrol_speed), delta):
				_go_to_tile(_grid.most_doubtful(global_position))
				if randf() < 0.3:
					_pause = randf_range(0.8, 2.0)
		State.INVESTIGATE:
			if _find_prey(true):
				return
			if _follow_path(_pace(alert_speed), delta):
				_enter(State.SEARCH)
				_pause = 1.5
		State.LOST:
			if _find_prey(true):
				return
			if _follow_path(chase_speed, delta):
				_enter(State.LISTEN)
		State.LISTEN:
			_timer -= delta
			if _timer <= 0.0:
				_enter(State.SEARCH)
		State.SEARCH:
			if _find_prey(true):
				return
			if _follow_path(_pace(alert_speed), delta):
				if _start_locker_check():
					return
				if _spots.is_empty():
					_enter(State.HUNCH)
				else:
					_go_to(_grid.spot(_spots.pop_front()))
					_pause = 1.0
		State.HUNCH:
			if _find_prey():
				return
			if _follow_path(_pace(patrol_speed), delta):
				_enter(State.PATROL)
				_pause = 1.5
		State.CHECK_LOCKER:
			if _follow_path(_pace(alert_speed), delta):
				_check_locker(delta)
		State.STARE:
			_stare(delta)
		State.FEED:
			_feed(delta)
		State.LEAVE:
			if _follow_path(alert_speed, delta):
				var is_for_good := _has_left
				_has_left = not _has_left
				_enter(State.PATROL if is_for_good else State.RETURN)
				_pause = 1.5
		State.RETURN:
			if _follow_path(alert_speed, delta):
				# Somebody may have opened a door in the meantime.
				_enter(State.INVESTIGATE if _walkable.can_reach(global_position, clue) else State.LEAVE)
				_pause = 1.0


## Picks a new goal right away if he is only patrolling.
func reconsider() -> void:
	if state == State.PATROL:
		path.clear()
		_pause = 0.0


## He runs towards places he strongly doubts.
func _pace(normal: float) -> float:
	return hurry_speed if _hurried else normal


# --- Lockers -----------------------------------------------------------------

## Entering a tile makes him sure about it, so its lockers have to be noted just before that.
func _note_lockers() -> void:
	for locker: Locker in get_tree().get_nodes_in_group(&"lockers"):
		if _grid.place_at(locker.global_position) == _grid.place_at(global_position):
			_doubt_locker(locker)


func _doubt_locker(locker: Locker) -> void:
	if _grid.percent_at(locker.global_position) < LOCKER_DOUBT and locker not in _lockers:
		_lockers.append(locker)


## Before a search: the lockers around the last sign of the player, the closest one first. Someone who
## vanished right in front of him can only be in there. Neither does he need to know the tile for it.
func _suspect_lockers() -> void:
	var there := _grid.place_at(clue)
	for locker: Locker in get_tree().get_nodes_in_group(&"lockers"):
		var steps := PatrolGrid.steps_between(_grid.place_at(locker.global_position), there)
		if (steps <= 1 and _has_lost_them) or (steps <= 2 and _grid.is_mistaken(locker.global_position)):
			if locker not in _lockers:
				_lockers.append(locker)
		elif steps <= 2:
			_doubt_locker(locker)
	_lockers.sort_custom(func(a: Locker, b: Locker) -> bool:
		return a.global_position.distance_squared_to(clue) < b.global_position.distance_squared_to(clue))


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
		Sounds.play(&"locker_open", _locker.global_position, 0.6, false)
	if _timer > 1.3 and _player.hiding_place() == _locker and not ignores_player:
		_player.find_in_locker()
		notice = 1.0
		clue = _player.global_position
		_enter(State.CHASE)
	elif _timer > 2.6:
		var spots := _spots
		var lockers := _lockers.duplicate()
		_enter(_resume)
		_spots = spots  # Goes on with the search where he left it.
		_lockers = lockers


func _chase(delta: float) -> void:
	_unseen = 0.0 if sees_player else _unseen + delta
	if _unseen > CHASE_GRACE:
		_enter(State.LOST)
		return
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.25
		if _find_prey(true):
			return
		_go_to(clue)
		_no_way = 0.0 if _walkable.can_reach(global_position, clue) else _no_way + 0.25
		if sees_player and _no_way > NO_WAY_TIME:
			_enter(State.LEAVE)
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
		if sees_player and _is_within(STRIKE_REACH):
			_cooldown = LOCKER_COOLDOWN if _player.hiding_place() else STRIKE_COOLDOWN
			_land_hit()
	elif not _has_struck and not _is_within(LUNGE_DISTANCE):
		_follow_path(chase_speed, delta)
	elif _timer >= STRIKE_TIME:
		_enter(State.CHASE)


## Costs the player health and him his speed, unless they have a knife.
func _land_hit() -> void:
	if not _player.fight_back(self):
		_player.be_hit()
		_slow = SLOW_TIME


# --- Staring through windows -------------------------------------------------

## In front of the window, on his side of it.
func _stare_point() -> Vector3:
	var out := _flat(_window.global_basis.z).normalized()
	if out.dot(global_position - _window.global_position) < 0.0:
		out = -out
	var point := _window.global_position + out * STARE_GAP
	point.y = global_position.y
	return point if _walkable.can_reach(global_position, point) else global_position


func _stare(delta: float) -> void:
	_unseen = 0.0 if sees_player else _unseen + delta
	if _unseen > 2.5:
		_enter(State.LOST)
		return
	if not _follow_path(_pace(alert_speed), delta):
		return
	_turn_to(clue, delta)
	_timer += delta
	if _timer > STARE_TIME:
		_stare_wait = STARE_PAUSE
		_enter(State.CHASE)


# --- Eating people -----------------------------------------------------------

## Goes for somebody he can see. Returns true if there is one. While he is after the player, anyone
## else will do: they are easier to get.
func _find_prey(on_the_hunt := false) -> bool:
	if _prey_wait > 0.0:
		return false
	for prey: Talker in get_tree().get_nodes_in_group(&"prey"):
		if not prey.is_prey(on_the_hunt):
			continue
		var eyes := _eyes()
		var way := prey.face_position() - eyes
		if way.length() > PREY_SIGHT or (way.length() > 3.0
				and _flat(-_head.global_basis.z).angle_to(_flat(way)) > deg_to_rad(sight_angle)):
			continue
		if _look_along(eyes, prey.face_position()).distance_to(prey.face_position()) < 0.5:
			_prey = prey
			_enter(State.FEED)
			return true
	return false


func _meal_distance() -> float:
	return FEED_REACH if _prey.fate == Talker.Fate.ALIVE else MEAL_REACH


func _feed(delta: float) -> void:
	if _timer == 0.0:
		_prey.fear(global_position)
		if not _follow_path(hurry_speed, delta):
			return
		if _flat(_prey.meal_point() - global_position).length() > _meal_distance() + 0.6:
			_prey_wait = 10.0  # There is no way to them.
			_enter(State.PATROL)
			return
		if _prey.fate == Talker.Fate.DEAD:
			_timer = FEAST_TIME - 0.5  # Comes back to finish.
	_turn_to(_prey.meal_point(), delta)
	_timer += delta
	if _full_at < INF:
		if _timer > _full_at + 1.6:
			_enter(State.PATROL)
			_walkable.rebuild()  # Nobody is standing there any more.
		return
	if _prey.fate == Talker.Fate.ALIVE and _timer > GRAB_TIME:
		_prey.seize(self)
	elif _prey.fate == Talker.Fate.HELD and _timer > KILL_TIME:
		_prey.die()
		Ketchup.stain(_smear)
		Sounds.play(&"eat", global_position, 0.9, false)
	elif _prey.fate == Talker.Fate.DEAD and _timer > FEAST_TIME + _bites * BITE_GAP:
		_bites += 1
		Sounds.play(&"eat", global_position, 0.7, false)
		if not _prey.lose_part():
			_full_at = _timer


# --- Senses ------------------------------------------------------------------

func _watch(delta: float) -> void:
	_patrolled = _patrolled + delta if state == State.PATROL else 0.0
	sees_player = not ignores_player and _can_see_player()
	var was_fooled := _is_fooled
	_is_fooled = _patrolled >= FOOLED_AFTER and _player.poses_as_mannequin()
	if _is_fooled:
		sees_player = false
	elif was_fooled and not ignores_player:
		# Mannequins don't do that. Up close he notices even without looking right at it.
		sees_player = sees_player or _player.global_position.distance_to(global_position) < STIR_RANGE \
				and _is_clear(_eyes(), _player.eye_position())
		if sees_player:
			notice = 1.0
	if not sees_player:
		notice = maxf(notice - delta * 0.5, 0.0)
		_seen_place = Vector3i.MAX
		return
	var distance := global_position.distance_to(_player.global_position)
	if state == State.FEED and (_prey.fate != Talker.Fate.DEAD or distance > FEED_PRIVACY):
		return
	notice += delta / lerpf(0.2, 1.3, clampf(distance / sight_range, 0.0, 1.0))
	if notice < 1.0 and state not in [State.CHASE, State.STRIKE, State.LOST] and state not in GIVING_UP:
		return
	notice = 1.0
	_reach_check -= delta
	var has_way := false
	if (state in GIVING_UP or _bored > 0.0) and _reach_check <= 0.0:
		_reach_check = 0.25
		has_way = _walkable.can_reach(global_position, _player.global_position)
	if (_bored > 0.0 and state not in [State.CHASE, State.STRIKE] or state in GIVING_UP) and not has_way:
		return
	_has_left = false
	_bored = 0.0
	clue = _player.global_position
	var place := _grid.place_at(clue)
	if place != _seen_place:
		_seen_place = place
		_grid.seen(clue)
		_lockers.clear()
	if state in [State.CHASE, State.STRIKE]:
		return
	if _window and _stare_wait == 0.0 and state != State.LOST and state not in GIVING_UP:
		if state != State.STARE:
			_enter(State.STARE)
	else:
		_enter(State.CHASE)


func _can_see_player() -> bool:
	if _player.is_out_of_sight():
		return false
	var eyes := _eyes()
	var reach := sight_range_lit if _player.equipment.gives_light() \
			else sight_range * (crouch_factor if _player.is_crouching else 1.0)
	var way := _player.eye_position() - eyes
	if way.length() > reach:
		return false
	# While chasing he keeps his eyes on the player.
	var angle := 85.0 if state in [State.CHASE, State.STRIKE, State.STARE] else sight_angle
	if way.length() > close_range \
			and _flat(-_head.global_basis.z).angle_to(_flat(way)) > deg_to_rad(angle):
		return false
	return _is_clear(eyes, _player.eye_position()) \
			or _is_clear(eyes, _player.global_position + Vector3.UP * 0.5)


func _eyes() -> Vector3:
	return to_global(EYES)


## Whether nothing blocks the view. Windows don't, but he remembers them.
func _is_clear(from: Vector3, to: Vector3) -> bool:
	var windows: Array[Node3D] = []
	var is_clear := _look_along(from, to, windows) == to
	_window = windows[0] if is_clear and not windows.is_empty() else null
	return is_clear


## How far he can see at an angle to where his head is turned, for the debug menu.
func view_end(angle: float) -> Vector3:
	var eyes := _eyes()
	var way := _flat(-_head.global_basis.z).normalized().rotated(Vector3.UP, -angle)
	return _look_along(eyes, eyes + way * sight_range)


## Follows a line of sight and returns where something blocks it, or else its end. The windows
## on the way are added to [param windows].
func _look_along(from: Vector3, to: Vector3, windows: Array[Node3D] = []) -> Vector3:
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
		windows.append(hit.collider)
		query.exclude += [hit.rid]
	return from


func _hear(at: Vector3, loudness: float) -> void:
	if ignores_player or not _grid or not _grid.is_known or process_mode == PROCESS_MODE_DISABLED \
			or state == State.STUNNED:
		return
	var level := roundi(loudness * SoundMeter.BARS)
	if level == 0 or (state == State.FEED and loudness < FEED_LOUD):
		return
	var blocks := PatrolGrid.steps_between(_grid.place_at(at), _grid.place_at(global_position))
	var reach := HEARING
	if level <= IGNORED_LEVELS:
		reach = 2 if state == State.LISTEN else 1
	elif Sounds.heard_from > 0:
		reach = Sounds.heard_from
	var is_heard := blocks <= reach
	if _player.hiding_place():
		is_heard = blocks <= mini(reach, LOCKER_HEARING)
	elif loudness >= LOUD and Sounds.heard_from == 0:
		is_heard = is_heard or global_position.distance_to(at) < loudness * EARSHOT
	last_noise = "level %d, %s, %s" % [level,
			"other floor" if blocks == PatrolGrid.UNRELATED else "%d tiles away" % blocks, "heard" if is_heard else "ignored"]
	if not is_heard or (state in GIVING_UP and not _walkable.can_reach(global_position, at)):
		return
	_grid.heard(at)
	if state in [State.CHASE, State.STRIKE, State.STARE]:
		return  # He is already looking at them.
	var hideout := _player.hiding_place()
	if state == State.CHECK_LOCKER and hideout and _locker == hideout:
		return  # That is where he is going.
	clue = at
	# Right next to a locker, he can tell that the noise came out of it.
	if hideout and level > IGNORED_LEVELS and blocks == 0 and at.distance_to(_player.global_position) < 0.5 \
			and _walkable.can_reach(global_position, hideout.check_point()):
		_locker = hideout
		_resume = State.SEARCH
		_enter(State.CHECK_LOCKER)
		return
	_enter(State.INVESTIGATE)


# --- Moving ------------------------------------------------------------------

func _go_to(point: Vector3) -> void:
	_goal = point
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
	var ladder := _walkable.ladder_between(path[_step - 1], path[_step])
	if ladder:
		_get_on(ladder, path[_step].y > path[_step - 1].y)
		return false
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


func _get_on(ladder: Ladder, up: bool) -> void:
	_ladder = ladder
	_climb = [ladder.climb_point(0.0), ladder.climb_point(ladder.height), ladder.top_point()]
	if not up:
		_climb = [ladder.climb_point(ladder.height), ladder.climb_point(0.0), ladder.bottom_point()]
	velocity = Vector3.ZERO
	path.clear()


## Climbs rung by rung, and goes on to wherever he was going once he is off the ladder.
func _climb_on(delta: float) -> void:
	_swipe = maxf(_swipe - delta, 0.0)
	rotation.y = rotate_toward(rotation.y, _ladder.global_rotation.y, turn_speed * delta)
	if _player.climbed_ladder() == _ladder and not ignores_player \
			and absf(_player.global_position.y - global_position.y) < STRIKE_HEIGHT:
		if _cooldown == 0.0:
			_cooldown = STRIKE_COOLDOWN
			_swipe = 0.5
			_land_hit()
		return
	var way := _climb[0] - global_position
	var is_climbing := absf(way.y) > 0.05
	var step := (CLIMB_SPEED if is_climbing else MOUNT_SPEED) * (SLOW_PACE if _slow > 0.0 else 1.0) * delta
	global_position = global_position.move_toward(_climb[0], step)
	if is_climbing:
		var before := floori(_climbed / Ladder.RUNG_SPACING)
		_climbed += step
		if floori(_climbed / Ladder.RUNG_SPACING) != before:
			Sounds.play(&"rung", global_position, 0.4, false)
	if global_position.distance_to(_climb[0]) < 0.01:
		_climb.pop_front()
		if _climb.is_empty():
			_ladder = null
			_go_to(_goal)


## Opens a door that is in the way. Returns true while he has to wait for it.
func _open_door_ahead() -> bool:
	if _door_to_shut and _shut_door():
		return true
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
			if door.is_wide_open() or door.is_closing():
				if gap < 0.28 and _door_wait < DOOR_PATIENCE:
					# If it has just swung into his way, the map is about to lead him around it.
					if _walkable.is_up_to_date():
						_door_to_shut = door
					return true
			elif gap < 0.35:
				door.push_open(global_position)
				return true
			from = to
	_door_wait = maxf(_door_wait - get_physics_process_delta_time() * 0.5, 0.0)
	return false


func _turn_to(point: Vector3, delta: float) -> void:
	var way := _flat(point - global_position)
	if way.length() > 0.01:
		rotation.y = rotate_toward(rotation.y, atan2(-way.x, -way.z), turn_speed * delta)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


## Steps back from a door that leaves no way around it, until he can swing it shut. Returns false
## once that is done, or if it takes too long.
func _shut_door() -> bool:
	_door_wait += get_physics_process_delta_time()
	if _door_to_shut.is_closed() or _door_wait > DOOR_PATIENCE:
		if _door_to_shut.is_closed():
			_door_wait = 0.0
		_door_to_shut = null
		return false
	_stuck_time = 0.0
	var away := _flat(global_position - _door_to_shut.global_position)
	if away.length() < DOOR_ROOM:
		velocity = away.normalized() * alert_speed * 0.6 + Vector3.UP * velocity.y
	_door_to_shut.push_shut()
	return true


# --- Being shot and stabbed --------------------------------------------------

## One bullet knocks him over. [param from] is where the shooter stands and [param at] the wound.
func be_shot(from: Vector3, at: Vector3) -> void:
	Ketchup.burst(self, at, 30, 3.2)
	_knock_down(from, DOWN_TIME)


## The knife stays in him while he is down. [param from] is where the player stands.
func be_stabbed(from: Vector3) -> void:
	Ketchup.burst(self, _model.to_global(KNIFE_PLACE), 34, 2.6)
	if state != State.STUNNED:
		_knock_down(from, STAB_TIME - RISE_TIME)
		_knife = KNIFE.instantiate()
		_model.add_child(_knife)
		# Up to the handle.
		_knife.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.25), KNIFE_PLACE)


func _knock_down(from: Vector3, down_time: float) -> void:
	if state == State.STUNNED:
		return
	_down_time = down_time
	_ladder = null
	_climb.clear()
	_plan_fall(_flat(global_position - from).normalized())
	_enter(State.STUNNED)
	clue = from


## He falls away from the shot, or wherever there is room for him to lie.
func _plan_fall(away: Vector3) -> void:
	if away == Vector3.ZERO:
		away = global_basis.z
	var space := get_world_3d().direct_space_state
	var best := away
	var most := -1.0
	for way: Vector3 in [away, -away, away.cross(Vector3.UP), -away.cross(Vector3.UP)]:
		var from := global_position + Vector3.UP * 0.5
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 2.1, 1 | 4))
		var free := from.distance_to(hit.position) if hit else 2.1
		if free > most + 0.05:
			best = way
			most = free
	_fall_shift = global_basis.inverse() * -best * minf(2.1 - most, 1.0)
	# On stairs he lies along them.
	var above := global_position + best * minf(1.5, most) + Vector3.UP * 0.9
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 2.4, 1))
	var rise: float = (ground.position.y - global_position.y) if ground else 0.0
	var lean := PI * 0.5 - atan2(rise, 1.5)
	# Backwards or on his face, whichever is less of a turn.
	var local := global_basis.inverse() * best
	_fall_turn = atan2(local.x, local.z)
	_fall_lean = lean
	if absf(_fall_turn) > PI * 0.5 + 0.01:
		_fall_turn = atan2(-local.x, -local.z)
		_fall_lean = -lean


func _lie(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, delta * 4.0)
	velocity.z = move_toward(velocity.z, 0.0, delta * 4.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	_timer += delta
	if not is_on_floor():
		_timer = minf(_timer, FALL_TIME * 0.7)  # Shot off a ladder.
	move_and_slide()
	_pose_fall(delta)
	if _timer > _down_time + RISE_TIME:
		_enter(State.PATROL if ignores_player else State.INVESTIGATE)


# --- For the ending ----------------------------------------------------------

## Stops thinking and stands wherever he is told to, looking at a point.
func act(at: Vector3, towards: Vector3) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_physics_process(false)
	collision_layer = 0
	global_position = at
	rotation.y = atan2(at.x - towards.x, at.z - towards.z)
	_model.transform = Transform3D.IDENTITY
	_head.rotation = Vector3.ZERO
	for limb in _limbs:
		limb.rotation = Vector3.ZERO
		limb.scale = Vector3.ONE


func head_position() -> Vector3:
	return _head.global_position


## Both arms shoot forward. [param amount] runs from 0 to 1.
func pose_push(amount: float) -> void:
	for i: int in [2, 3]:
		_limbs[i].rotation.x = amount * 1.6
	_model.rotation.x = -amount * 0.22
	_limbs[0].rotation.x = amount * 0.5
	_limbs[1].rotation.x = amount * -0.4


## Bends over an edge with hanging arms, and tilts his head. [param amount] runs from 0 to 1.
func pose_look_down(amount: float) -> void:
	_model.rotation.x = -amount * 0.5
	_head.rotation = Vector3(-amount * 0.65, 0.0, amount * 0.35)
	for i: int in [2, 3]:
		_limbs[i].rotation.x = amount * 0.5
	_limbs[0].rotation.x = 0.0
	_limbs[1].rotation.x = 0.0


# --- Body --------------------------------------------------------------------

func _animate(delta: float) -> void:
	var speed := _flat(velocity).length()
	var before := floori(_walked)
	_walked += speed * delta / 0.75
	if floori(_walked) != before:
		Sounds.play(&"monster_step", global_position, 0.6 if speed > 2.0 else 0.4, false)
	var swing := sin(_walked * PI) * minf(speed * 0.35, 0.7)
	if _ladder:
		_pose_climb(delta)
	elif state == State.FEED and _timer > 0.0:
		_pose_feed(delta)
	else:
		for i in _limbs.size():
			_limbs[i].rotation.x = lerpf(_limbs[i].rotation.x, swing if i % 2 == 0 else -swing, 0.2)
		_pose_strike(delta)

	# Looks around when standing, sways a little when walking, and stares when chasing.
	var look := sin(_time * 1.5) * (1.2 if speed < 0.1 else 0.35)
	if state in [State.CHASE, State.STRIKE, State.CHECK_LOCKER, State.FEED] or _ladder:
		look = -_model.rotation.y  # The face stays on the player while the body twists.
	elif state == State.STARE:
		var way := to_local(clue)
		look = clampf(atan2(-way.x, -way.z), -1.4, 1.4)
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
	_model.position.y = lerpf(_model.position.y, 0.0, speed)
	# At a window his head slowly tips over.
	var tilt := smoothstep(0.8, 3.5, _timer) * 0.6 if state == State.STARE else 0.0
	_head.rotation.z = lerpf(_head.rotation.z, _side * (rear * 0.45 - slash * 0.3 + tilt), speed)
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


## Topples over like a tree, twitches on the floor, and comes back up stiffly.
func _pose_fall(delta: float) -> void:
	var speed := minf(delta * 25.0, 1.0)
	var fall := minf(_timer / FALL_TIME, 1.0)
	var rise := clampf((_timer - _down_time) / RISE_TIME, 0.0, 1.0)
	# In three jerks.
	rise = (floorf(rise * 3.0) + smoothstep(0.25, 0.8, fposmod(rise * 3.0, 1.0))) / 3.0 if rise < 1.0 else 1.0
	var down := fall * fall * (1.0 - rise)
	var bounce := sin(clampf((_timer - FALL_TIME) / 0.25, 0.0, 1.0) * PI) * 0.06
	var way := signf(_fall_lean)
	var twitch := sin(_timer * 46.0) * 0.12 * maxf(sin(_timer * 2.6) - 0.75, 0.0) * 4.0 if _timer > FALL_TIME else 0.0
	_model.rotation = _model.rotation.lerp(
			Vector3(_fall_lean * down - way * bounce, _fall_turn * minf(down * 2.0, 1.0), 0.0), speed)
	_model.position = _model.position.lerp(_fall_shift * down + Vector3.UP * down * 0.13, speed)
	_head.rotation.x = lerpf(_head.rotation.x, 0.0, speed)
	_head.rotation.y = lerpf(_head.rotation.y, 0.0, speed)
	_head.rotation.z = lerpf(_head.rotation.z, 0.55 * down + twitch, speed)
	var flail := sin(fall * PI)
	for i in _limbs.size():
		var side := 1.0 if i % 2 == 0 else -1.0
		var lift := (flail * 1.8 + twitch) * way if i >= 2 else (flail * 0.5 + (0.3 if i == 1 else 0.0) * down) * way
		_limbs[i].rotation.x = lerpf(_limbs[i].rotation.x, lift, speed)
		var spread := side * (1.0 + twitch) if i >= 2 else -side * 0.16
		_limbs[i].rotation.z = lerpf(_limbs[i].rotation.z, spread * down, speed)
		_limbs[i].scale.y = lerpf(_limbs[i].scale.y, 1.0, speed)


## One long arm after the other, pressed flat against the ladder.
func _pose_climb(delta: float) -> void:
	var speed := minf(delta * 10.0, 1.0)
	var pull := sin(_climbed / Ladder.RUNG_SPACING * PI * 0.5)
	_model.rotation = _model.rotation.lerp(Vector3(0.0, 0.0, pull * 0.07), speed)
	_model.position = _model.position.lerp(Vector3(0.0, absf(pull) * 0.05, 0.0), speed)
	_head.rotation.x = lerpf(_head.rotation.x, 0.45, speed)
	_head.rotation.z = lerpf(_head.rotation.z, -pull * 0.2, speed)
	for i in _limbs.size():
		var side := 1.0 if i % 2 == 0 else -1.0
		var angle := 0.45 + side * pull * 0.5 if i < 2 else 2.5 - side * pull * 0.42
		if i == 2 and _swipe > 0.0:
			angle = 2.9 - sin(_swipe / 0.5 * PI) * 1.5
		_limbs[i].rotation.x = lerpf(_limbs[i].rotation.x, angle, speed)
		_limbs[i].rotation.z = lerpf(_limbs[i].rotation.z, 0.0, speed)


## Grabs his prey with both arms and bites, then goes down on all fours to eat.
func _pose_feed(delta: float) -> void:
	var speed := minf(delta * 14.0, 1.0)
	var hold := smoothstep(0.05, GRAB_TIME, _timer) * (1.0 - smoothstep(KILL_TIME + 0.2, KILL_TIME + 0.5, _timer))
	var bite := smoothstep(KILL_TIME - 0.18, KILL_TIME, _timer) * (1.0 - smoothstep(KILL_TIME + 0.1, KILL_TIME + 0.4, _timer))
	var crouch := smoothstep(KILL_TIME + 0.4, FEAST_TIME - 0.2, _timer)
	if _full_at < INF:
		crouch *= 1.0 - smoothstep(_full_at + 0.5, _full_at + 1.4, _timer)
	# Tears at it: down into every bite, then up with a shake.
	var chew := 0.0
	if _timer > FEAST_TIME and _full_at == INF:
		chew = sin((_timer - FEAST_TIME) / BITE_GAP * TAU + PI * 0.5)
	_model.rotation.x = lerpf(_model.rotation.x, hold * 0.08 - bite * 0.3 - crouch * (1.0 + chew * 0.09), speed)
	_model.rotation.y = lerpf(_model.rotation.y, 0.0, speed)
	_model.position.y = lerpf(_model.position.y, crouch * -0.15, speed)
	_model.position.z = lerpf(_model.position.z, 0.0, speed)
	_head.rotation.x = lerpf(_head.rotation.x, crouch * 0.25 - bite * 0.5, speed)
	_head.rotation.z = lerpf(_head.rotation.z, sin(_timer * 23.0) * 0.35 * crouch * maxf(-chew, 0.0), speed)
	for i: int in [2, 3]:
		var side := 1.0 if i == 2 else -1.0
		var tear := crouch * chew * 0.25 * side
		_limbs[i].rotation.x = lerpf(_limbs[i].rotation.x, hold * 1.6 + crouch * 1.85 + tear, speed)
		_limbs[i].rotation.z = lerpf(_limbs[i].rotation.z, side * (crouch * 0.25 - hold * 0.12), speed)
		_limbs[i].scale.y = lerpf(_limbs[i].scale.y, 1.0, speed)
	_limbs[0].rotation.x = lerpf(_limbs[0].rotation.x, crouch * 2.1, speed)
	_limbs[1].rotation.x = lerpf(_limbs[1].rotation.x, crouch * -0.15, speed)
