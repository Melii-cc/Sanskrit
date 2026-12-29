class_name Treatment
extends Node3D
## Patching up the left arm: a bandage goes around it, or a syringe into it.

signal finished

const ARM_HELD := Vector3(-0.05, -0.15, -0.5)
const ARM_TURN := Vector3(0.12, 0.35, 0.22)
const LOWERED := Vector3(-0.25, -0.42, 0.12)  ## Added while the arm is out of view.
const TURNS := 5.0  ## How often the bandage goes around.
const BANDAGE_TIME := 4.4
const WRAP_START := 0.6
const WRAP_END := 3.4
const SYRINGE_TIME := 3.4
const STICK := 1.1  ## The needle goes in,
const PUSH_END := 2.1  ## and everything in it follows until here.
const VEIN := Vector3(-0.03, 0.036, 0.015)  ## Where, on the arm.
const GRIP := 0.06  ## How far up the syringe the hand holds it.
const NEEDLE_WAY := Vector3(0.42, 0.72, 0.55)  ## Which way the syringe points out of it.

var is_active := false

var _item: ItemInfo
var _time := 0.0
var _played := 0  ## Sounds so far.
var _wraps: Array[Node3D] = []

@onready var _arm: Node3D = $Arm
@onready var _wound: Node3D = $Arm/Wound
@onready var _spot: Node3D = $Arm/Spot
@onready var _hand: Node3D = $Arm/Hand
@onready var _bandage: Node3D = $Arm/Hand/Bandage
@onready var _syringe: Node3D = $Arm/Hand/Syringe
@onready var _liquid: Node3D = $Arm/Hand/Syringe/Liquid
@onready var _plunger: Node3D = $Arm/Hand/Syringe/Plunger
@onready var _strip: Node3D = $Arm/Strip


func _ready() -> void:
	Viewmodel.prepare(self)
	visible = false
	for band in $Arm/Wraps.get_children():
		_wraps.append(band)


func start(item: ItemInfo) -> void:
	_item = item
	_time = 0.0
	_played = 0
	is_active = true
	visible = true
	var with_bandage := item.treatment == ItemInfo.Treatment.BANDAGE
	_bandage.visible = with_bandage
	_strip.visible = false
	_syringe.visible = not with_bandage
	_wound.visible = with_bandage and not Settings.hide_blood
	_spot.visible = false
	for band in _wraps:
		band.visible = false
	_pose()


func cancel() -> void:
	is_active = false
	visible = false


func _physics_process(delta: float) -> void:
	if not is_active:
		return
	_time += delta
	_pose()
	if _time >= (BANDAGE_TIME if _bandage.visible else SYRINGE_TIME):
		cancel()
		finished.emit()


func _pose() -> void:
	var length := BANDAGE_TIME if _bandage.visible else SYRINGE_TIME
	var up := smoothstep(0.0, 0.5, _time) * (1.0 - smoothstep(length - 0.45, length, _time))
	_arm.position = ARM_HELD + LOWERED * (1.0 - up)
	_arm.rotation = ARM_TURN + Vector3(0.0, 0.0, (1.0 - up) * -0.5)
	if _bandage.visible:
		_wrap_up()
	else:
		_inject()


func _wrap_up() -> void:
	var done := clampf(inverse_lerp(WRAP_START, WRAP_END, _time), 0.0, 1.0)
	# Quick over the top, slower where the hand has to reach underneath.
	var turn := done * TURNS * TAU
	turn += sin(turn) * 0.35
	var along := lerpf(-0.115, 0.075, done)
	var way := Vector3(0.0, cos(turn), sin(turn))
	var tug := smoothstep(WRAP_END + 0.05, WRAP_END + 0.25, _time)
	var away := smoothstep(WRAP_END + 0.3, WRAP_END + 0.65, _time)
	var coming := 1.0 - smoothstep(0.25, WRAP_START, _time)
	_hand.position = Vector3(along, 0.0, 0.0) + way * (0.105 + tug * 0.05) \
			+ Vector3(0.25, -0.05, 0.2) * maxf(away, coming)
	_hand.rotation = Vector3(sin(turn) * 0.35, 0.0, 0.0)
	_bandage.rotation.x = -turn * 2.0
	_bandage.scale = Vector3.ONE * lerpf(1.0, 0.5, done)
	for i in _wraps.size():
		var share := clampf(done * _wraps.size() - i, 0.0, 1.0)
		_wraps[i].visible = share > 0.0
		_wraps[i].scale = Vector3(1.0, lerpf(0.9, 1.0, share), lerpf(0.9, 1.0, share))
	_wound.visible = done < 0.5 and not Settings.hide_blood
	_strip.visible = _time > WRAP_START and away == 0.0
	var from := Vector3(along, 0.0, 0.0) + way.rotated(Vector3.RIGHT, -1.0) * 0.045
	_stretch_strip(from, Vector3(along, 0.0, 0.0) + (_hand.position - Vector3(along, 0.0, 0.0)) * 0.9)
	# The arm gives way a little with every turn, and jerks when the end is pulled tight.
	_arm.rotation.x += sin(turn) * 0.05 * (1.0 - away)
	_arm.position += Vector3(0.02, 0.015, 0.0) * sin(tug * PI)
	_sound_at([WRAP_START, 1.3, 2.0, 2.7], &"bandage", 0.2)
	if _played == 4 and _time > WRAP_END + 0.05:
		_played += 1
		Sounds.play(&"rip", global_position, 0.15)


func _stretch_strip(from: Vector3, to: Vector3) -> void:
	var way := to - from
	var up := way.normalized()
	_strip.transform = Transform3D(Basis(Vector3.RIGHT, up * way.length(), Vector3.RIGHT.cross(up)), (from + to) * 0.5)


func _inject() -> void:
	var out := NEEDLE_WAY.normalized()
	var near := smoothstep(0.3, 0.8, _time)
	var stuck := smoothstep(STICK - 0.09, STICK, _time) * (1.0 - smoothstep(PUSH_END + 0.15, PUSH_END + 0.3, _time))
	var away := smoothstep(PUSH_END + 0.35, PUSH_END + 0.8, _time)
	var pushed := smoothstep(STICK + 0.2, PUSH_END, _time)
	# Hovers over the vein and trembles, until it finally goes in.
	var gap := 0.055 + (1.0 - near) * 0.25 + away * 0.3
	var tremble := Vector3(sin(_time * 29.0), sin(_time * 23.0), sin(_time * 31.0)) * 0.002 * (1.0 - stuck)
	_syringe.position.y = -GRIP
	_hand.position = VEIN + out * (GRIP + lerpf(gap, -0.028, stuck)) + tremble
	var side := Vector3.FORWARD.cross(out).normalized()
	_hand.basis = Basis(side, out, side.cross(out))
	_liquid.scale.y = maxf(1.0 - pushed, 0.01)
	_plunger.position.y = lerpf(0.16, 0.075, pushed)
	_spot.visible = _time > PUSH_END + 0.2 and not Settings.hide_blood
	var flinch := smoothstep(STICK - 0.02, STICK + 0.03, _time) * (1.0 - smoothstep(STICK + 0.05, STICK + 0.4, _time))
	_arm.position.y -= flinch * 0.018
	_arm.rotation.z -= flinch * 0.05
	_sound_at([STICK], &"inject", 0.1)
	if _played == 1 and _time > PUSH_END + 0.3:
		_played += 1
		Sounds.play(&"ouch", global_position, 0.25)


func _sound_at(times: Array, sound: StringName, loudness: float) -> void:
	if _played < times.size() and _time > times[_played]:
		_played += 1
		Sounds.play(sound, global_position, loudness)
