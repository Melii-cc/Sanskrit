class_name Pistol
extends Node3D
## The pistol in the right hand: drawing, aiming, firing and reloading.
## Where the bullet goes is up to the player script.

const MAGAZINE_SIZE := 2
const HIP := Vector3(0.2, -0.2, -0.5)
const AIM := Vector3(0.0, -0.079, -0.36)  ## Puts the sights in the middle of the view.
const RELOADING := Vector3(0.1, -0.06, -0.52)  ## Held up, to see what the hands are doing.
const LOWERED := Vector3(0.26, -0.75, -0.25)
const SHOT_GAP := 0.55  ## Time to get the pistol back under control.
const FLASH_TIME := 0.06
const TREMBLE_HIP := 0.008  ## How far the hands stray, in radians.
const TREMBLE_AIM := 0.0055
const MAGAZINE_DROP := 0.24

var owned := false
var drawn := false
var lowered := false  ## Hands are busy with something else.
var aiming := false
var loaded := 0
var reserve := 0  ## Spare rounds from the magazines found.
var is_reloading := false

var _wait := 0.0
var _flash_left := 0.0
var _kick := 0.0
var _tilt := 0.0  ## 0 to 1, how far the pistol is turned for reloading.
var _time := 0.0
var _reload: Tween
var _magazine_rest := Vector3.ZERO
var _slide_rest := Vector3.ZERO

@onready var _slide: Node3D = $Model/Slide
@onready var _magazine: Node3D = $Model/Magazine
@onready var _left_hand: Node3D = $LeftHand
@onready var _flash: Node3D = $Flash


func _ready() -> void:
	Viewmodel.prepare(self)
	_magazine_rest = _magazine.position
	_slide_rest = _slide.position
	position = LOWERED
	visible = false
	_flash.visible = false
	_left_hand.visible = false


func _physics_process(delta: float) -> void:
	_time += delta
	_wait = maxf(_wait - delta, 0.0)
	if is_reloading and (lowered or not drawn):
		_cancel_reload()
	var rest := LOWERED
	if drawn and not lowered:
		rest = RELOADING if is_reloading else (AIM if aiming else HIP)
	position = position.lerp(rest, minf(delta * 6.0, 1.0))
	visible = owned and (drawn or position.distance_to(LOWERED) > 0.05)

	_kick = lerpf(_kick, 0.0, minf(delta * 7.0, 1.0))
	$Model.position.z = _kick * 0.07
	rotation = Vector3(_kick * 0.3 + _tilt * 0.35, 0.0, _tilt * 0.5) + _tremble()
	if not is_reloading:
		_slide.position.z = _slide_rest.z + _kick * 0.05
	_left_hand.position = _magazine.position + Vector3(0.0, -0.06, 0.0)


func _process(delta: float) -> void:
	# Checked before counting down, so that even a slow frame shows the flash once.
	_flash.visible = _flash_left > 0.0
	_flash_left -= delta


## Slow drifting with a nervous shiver on top. Shots follow it, see direction().
func _tremble() -> Vector3:
	var drift := Vector2(sin(_time * 1.3) + 0.5 * sin(_time * 2.9), sin(_time * 1.7 + 1.0)
			+ 0.5 * sin(_time * 3.7))
	var shiver := Vector2(sin(_time * 23.0), sin(_time * 19.0 + 2.0)) * 0.18
	var stray := (drift + shiver) * (TREMBLE_AIM if aiming else TREMBLE_HIP)
	return Vector3(stray.y, stray.x, 0.0)


## Where the barrel points.
func direction() -> Vector3:
	return -global_basis.z


func take() -> void:
	owned = true
	loaded = MAGAZINE_SIZE


func toggle() -> void:
	drawn = owned and not drawn


func holster() -> void:
	drawn = false


func add_magazine() -> void:
	reserve += MAGAZINE_SIZE


## Tries to fire. Returns true if a bullet left the barrel.
func shoot() -> bool:
	if not drawn or lowered or is_reloading or _wait > 0.0:
		return false
	_wait = SHOT_GAP
	if loaded == 0:
		Sounds.make_noise(global_position, 0.1)
		return false
	loaded -= 1
	_kick = 1.0
	_flash_left = FLASH_TIME
	_flash.rotation.z = randf() * TAU
	Sounds.play(&"shot", global_position, 1.0)
	Sounds.play_flat(&"tinnitus", 0.5)
	return true


func reload() -> void:
	if not drawn or lowered or is_reloading or loaded == MAGAZINE_SIZE or reserve == 0:
		return
	is_reloading = true
	_left_hand.visible = true
	# The end keeps time with the sound: the magazine clicks in after 0.12 seconds of it, and the slide
	# snaps back after 0.38.
	_reload = create_tween().set_trans(Tween.TRANS_SINE)
	_reload.tween_property(self, "_tilt", 1.0, 0.25)
	_reload.tween_property(_magazine, "position:y", _magazine_rest.y - MAGAZINE_DROP, 0.25)
	_reload.tween_interval(0.2)
	_reload.tween_property(_magazine, "position:y", _magazine_rest.y - 0.1, 0.2)
	_reload.tween_callback(func() -> void: Sounds.play(&"reload", global_position, 0.3))
	_reload.tween_property(_magazine, "position:y", _magazine_rest.y, 0.12)
	_reload.tween_callback(func() -> void:
		var rounds := mini(MAGAZINE_SIZE - loaded, reserve)
		loaded += rounds
		reserve -= rounds
		_left_hand.visible = false)
	_reload.tween_interval(0.06)
	_reload.tween_property(_slide, "position:z", _slide_rest.z + 0.05, 0.16)
	_reload.tween_property(_slide, "position:z", _slide_rest.z, 0.04)
	_reload.tween_interval(0.08)
	_reload.tween_property(self, "_tilt", 0.0, 0.3)
	_reload.tween_callback(func() -> void: is_reloading = false)


func _cancel_reload() -> void:
	_reload.kill()
	is_reloading = false
	_tilt = 0.0
	_magazine.position = _magazine_rest
	_slide.position = _slide_rest
	_left_hand.visible = false
