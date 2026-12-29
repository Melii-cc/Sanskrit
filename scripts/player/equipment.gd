class_name Equipment
extends Node3D
## The one light the player can carry: either the lantern or the flashlight.

enum Item { NONE, LANTERN, FLASHLIGHT }

const LANTERN_HELD := Vector3(-0.38, -0.12, -0.75)
const LANTERN_LOWERED := Vector3(-0.3, -0.8, -0.2)
const FLASHLIGHT_HELD := Vector3(0.25, -0.2, -0.42)
const FLASHLIGHT_LOWERED := Vector3(0.25, -0.65, -0.1)
const LIGHT_OFFSET := Vector3(0.0, -0.1, 0.0)  ## The lantern light, measured from the hand.
const FLAME_FRAMES := 14.0  ## The flame moves in steps, like everything in this style.
const BURNING_DB := -27.0  ## How loud the flame is. Hardly at all.
const GUTTER_TIME := 1.6  ## The flame sputters this long before it dies.

## The lantern dies by itself after a random time between these two, in seconds.
@export var burn_time_min := 45.0
@export var burn_time_max := 120.0
@export var lantern_energy := 2.4

var item := Item.NONE
var shown := false  ## In the hand, as opposed to hidden away.
var lantern_lit := false
var flashlight_on := false
var left_handed := false  ## The right hand holds the pistol, so the flashlight moves over.
var lowered := false  ## Hands are busy: keep the light, but move the item out of view.

var _burn_left := 0.0
var _time := 0.0
var _last_spot := Vector3.ZERO
var _flame_lean := Vector3.ZERO
var _burning: AudioStreamPlayer

@onready var _lantern: Node3D = $Lantern
@onready var _lantern_light: OmniLight3D = $Lantern/Light
@onready var _flame: Node3D = $Lantern/Flame
@onready var _flashlight: Node3D = $Flashlight
@onready var _beam: SpotLight3D = $Beam


func _ready() -> void:
	Viewmodel.prepare(self)
	_beam.light_cull_mask &= ~Viewmodel.RENDER_LAYER
	_lantern.position = LANTERN_LOWERED
	_flashlight.position = FLASHLIGHT_LOWERED
	_burning = AudioStreamPlayer.new()
	_burning.stream = Sounds.loop_stream(&"lantern_burn")
	_burning.volume_db = BURNING_DB
	_burning.bus = &"SFX"
	add_child(_burning)
	_refresh()


func _physics_process(delta: float) -> void:
	_time += delta
	if lantern_lit:
		_burn_left -= delta
		if _burn_left <= 0.0:
			_put_out()
		_lantern_light.light_energy = lantern_energy * _flicker()
	var speed := minf(delta * 5.5, 1.0)
	var up := shown and not lowered
	_lantern.position = _lantern.position.lerp(LANTERN_HELD if up else LANTERN_LOWERED, speed)
	var mirror := Vector3(-1.0 if left_handed else 1.0, 1.0, 1.0)
	_flashlight.position = _flashlight.position.lerp(
			(FLASHLIGHT_HELD if up else FLASHLIGHT_LOWERED) * mirror, speed)
	if lantern_lit:
		_keep_light_out_of_walls()
		_move_flame(delta)


## The lantern can reach into a wall when standing close. Its light must stay on this side.
func _keep_light_out_of_walls() -> void:
	var spot := _lantern.global_transform * LIGHT_OFFSET
	var way := spot - global_position
	var query := PhysicsRayQueryParameters3D.create(global_position,
			spot + way.normalized() * 0.15, Player.SOLID_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var room := maxf(global_position.distance_to(hit.position) - 0.15, 0.0)
		spot = global_position + way.normalized() * room
	_lantern_light.global_position = spot


## Licks and flickers, and leans back when the lantern is carried along.
func _move_flame(delta: float) -> void:
	var spot := _lantern.global_position
	var speed := (_lantern.global_basis.inverse() * (spot - _last_spot) / delta).limit_length(3.0)
	_last_spot = spot
	_flame_lean = _flame_lean.lerp(-speed * 0.006, minf(delta * 6.0, 1.0))
	var time := floorf(_time * FLAME_FRAMES) / FLAME_FRAMES
	for i in _flame.get_child_count():
		var part: Node3D = _flame.get_child(i)
		var lick := Vector3(sin(time * 13.0 - i * 1.1), 0.0, cos(time * 9.7 - i * 0.9)) * 0.0045
		part.position = Vector3(0.0, i * 0.024, 0.0) + (lick + _flame_lean) * i
		part.scale.y = 1.0 + 0.3 * sin(time * 17.0 + i * 2.0)


## Whether a burning light gives the player away.
func gives_light() -> bool:
	return shown and (lantern_lit or flashlight_on)


func is_showing_lantern() -> bool:
	return item == Item.LANTERN and shown


## Takes a new item in hand and returns the one it replaces.
func take(new_item: Item) -> Item:
	var old_item := item
	item = new_item
	shown = true
	lantern_lit = false
	flashlight_on = false
	_lantern.position = LANTERN_LOWERED
	_flashlight.position = FLASHLIGHT_LOWERED
	_refresh()
	return old_item


## Hides the item or brings it back. Hiding the lantern puts its flame out.
func toggle_shown() -> void:
	if item == Item.NONE:
		return
	shown = not shown
	if not shown and lantern_lit:
		_put_out()
	_refresh()


func toggle_flashlight() -> void:
	if item != Item.FLASHLIGHT:
		return
	# Pressing the switch while it is hidden brings it out, switched on.
	flashlight_on = not flashlight_on or not shown
	shown = true
	Sounds.play(&"flashlight_on" if flashlight_on else &"flashlight_off", global_position, 0.048)
	_refresh()


func needs_fire() -> bool:
	return item == Item.LANTERN and not lantern_lit


func light_lantern() -> void:
	if not needs_fire():
		return
	lantern_lit = true
	shown = true
	_burn_left = randf_range(burn_time_min, burn_time_max)
	Sounds.play(&"lantern_on", global_position, 0.25)
	_refresh()


func _put_out() -> void:
	lantern_lit = false
	Sounds.play(&"fire_off", global_position, 0.18)
	_refresh()


func _flicker() -> float:
	if _burn_left < GUTTER_TIME:
		return 0.9 if sin(_time * 31.0) + sin(_time * 47.0) > 0.0 else 0.15
	return 1.0 + 0.07 * sin(_time * 11.0) + 0.05 * sin(_time * 27.0)


func _refresh() -> void:
	_lantern.visible = item == Item.LANTERN
	_flashlight.visible = item == Item.FLASHLIGHT
	_lantern_light.visible = lantern_lit
	_flame.visible = lantern_lit
	if lantern_lit != _burning.playing:
		_burning.playing = lantern_lit
	_beam.visible = flashlight_on and shown
