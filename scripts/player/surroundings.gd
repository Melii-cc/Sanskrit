class_name Surroundings
extends Node
## Knows whether the player is outside, in a house or under the ground. That decides how footsteps
## sound, which ambience plays, and whether the house makes noises of its own now and then.
##
## Works in any level: whatever is above the player counts as a roof. The only thing to set up is the
## group "dirt" for the ground outside.

enum Place { OUTSIDE, HOUSE, UNDERGROUND }

const DIRT := &"dirt"
const CHECK_TIME := 0.25
const ROOF_HEIGHT := 15.0
const ROOF_FROM := 6.0  ## Metres above zero. Up there, the wind is all there is to hear.
const EVERY := 60.0  ## Seconds inside between two chances for a strange noise.
## What can happen then, and how likely each is compared to the others.
const NOISES := {&"": 10.0, &"inside_a": 20.0, &"inside_b": 20.0, &"inside_c": 20.0, &"inside_rare": 10.0}
const NOISE_LOUDNESS := 0.75
const NOISE_NEAR := 4.0  ## It comes from this far away,
const NOISE_FAR := 9.0  ## up to this far.

const CLEARER := 3.0  ## The fog reaches this many times further away inside of a building,
const DARKER := 0.3  ## and only has this much of its brightness.
const FOG_SPEED := 0.8  ## How fast it closes in or clears up.

var place := Place.OUTSIDE
var is_on_dirt := false
var is_on_roof := false

var _check := 0.0
var _inside := 0.0
var _air: Environment
var _fog_end := 0.0  ## Outside, like the color.
var _fog_color := Color.BLACK
var _clear := 0.0  ## 0 is the fog outside, 1 the air inside.

@onready var _body: CharacterBody3D = get_parent()
@onready var _eyes: Array[Camera3D] = [$"../Head/Camera", $"../PeekCamera"]


func _ready() -> void:
	_air = _body.get_world_3d().environment
	if _air and _air.fog_enabled:
		_fog_end = _air.fog_depth_end
		_fog_color = _air.fog_light_color
		_set_fog(0.0)


func _exit_tree() -> void:
	_set_fog(0.0)  # The next run may use the same environment.


func _set_fog(clear: float) -> void:
	_clear = clear
	if _fog_end > 0.0:
		_air.fog_depth_end = _fog_end * lerpf(1.0, CLEARER, _clear)
		_air.fog_light_color = _fog_color * lerpf(1.0, DARKER, _clear)
		_air.background_color = _air.fog_light_color
		# Whatever is behind that has the colour of the fog anyway.
		for eye in _eyes:
			eye.far = _air.fog_depth_end + 0.5


func _physics_process(delta: float) -> void:
	var clear := 0.0 if place == Place.OUTSIDE else 1.0
	if clear != _clear:
		_set_fog(move_toward(_clear, clear, delta * FOG_SPEED))
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_TIME
		_look_around()
	if place != Place.OUTSIDE:
		_inside += delta
		if _inside >= EVERY:
			_inside = 0.0
			_make_noise(pick_noise())


func step_sound() -> StringName:
	return &"step_dirt" if is_on_dirt else &"step_house"


func _look_around() -> void:
	var from := _body.global_position + Vector3.UP * 0.5
	var ground := _hit(from, from + Vector3.DOWN * 1.2)
	var roof := _hit(from, from + Vector3.UP * ROOF_HEIGHT)
	var is_dirt_above := roof and roof.is_in_group(DIRT)
	place = Place.OUTSIDE if not roof else (Place.UNDERGROUND if is_dirt_above else Place.HOUSE)
	# A house can stand right on the ground without a floor of its own.
	is_on_dirt = ground and ground.is_in_group(DIRT) and place != Place.HOUSE
	is_on_roof = place == Place.OUTSIDE and not is_on_dirt and from.y > ROOF_FROM
	Sounds.openness = 1.0 if place == Place.OUTSIDE and not is_on_roof else 0.0
	Sounds.windiness = 1.0 if is_on_roof else 0.0


func _hit(from: Vector3, to: Vector3) -> Node:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [_body.get_rid()])
	return _body.get_world_3d().direct_space_state.intersect_ray(query).get("collider")


## One of NOISES, or nothing.
static func pick_noise() -> StringName:
	var total := 0.0
	for noise: StringName in NOISES:
		total += NOISES[noise]
	var roll := randf() * total
	for noise: StringName in NOISES:
		roll -= NOISES[noise]
		if roll < 0.0:
			return noise
	return &""


## Somewhere around the player. It is none of the enemy's business.
func _make_noise(noise: StringName) -> void:
	if noise:
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(NOISE_NEAR, NOISE_FAR)
		Sounds.play(noise, _body.global_position + way + Vector3.UP * 2.0, NOISE_LOUDNESS, false)
