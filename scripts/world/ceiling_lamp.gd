@tool
class_name CeilingLamp
extends Node3D
## A lamp whose origin is on the ceiling: a flat fluorescent one like in a school, or a bulb under a
## shade on a cord, which sways a little. It hums, and some flicker now and then.

enum Kind { TUBES, HANGING }

@export var kind := Kind.TUBES
@export var color := Color(1.0, 0.94, 0.74)
@export var energy := 1.0
@export var reach := 7.0
@export var cord := 0.7  ## Length of the cord of a hanging lamp.
@export_range(0.0, 1.0) var trouble := 0.0  ## How often it flickers. 0 is never, 1 is nearly all the time.

const HUM_DB := -30.0
const HUM_REACH := 7.0
const SWAY := 0.035
const SWAY_RANGE := 10.0
const DIM := 0.12  ## What is left of the light in the dark moments.

var _light: OmniLight3D
var _glow: StandardMaterial3D
var _swinging: Node3D
var _time := randf() * 50.0
var _calm := 0.0  ## Seconds until it flickers again.
var _fit := 0.0  ## Seconds that it still goes on flickering.
var _next := 0.0
var _is_lit := true


func _ready() -> void:
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_swinging = Node3D.new()
	add_child(_swinging)
	var metal := _paint(Color(0.55, 0.55, 0.5))
	if kind == Kind.TUBES:
		_add_box(Vector3(1.3, 0.06, 0.42), Vector3(0.0, -0.03, 0.0), metal)
		for side: float in [-0.1, 0.1]:
			_add_box(Vector3(1.18, 0.035, 0.12), Vector3(0.0, -0.075, side), _glow)
		for side: float in [-0.62, 0.62]:
			_add_box(Vector3(0.05, 0.07, 0.4), Vector3(side, -0.08, 0.0), metal)
	else:
		var dark := _paint(Color(0.12, 0.16, 0.14))
		_add_box(Vector3(0.12, 0.03, 0.12), Vector3(0.0, -0.015, 0.0), dark)
		_add_box(Vector3(0.015, cord, 0.015), Vector3(0.0, -cord * 0.5, 0.0), dark)
		_add_round(0.05, 0.24, 0.17, Vector3(0.0, -cord - 0.07, 0.0), dark)
		_add_round(0.035, 0.045, 0.1, Vector3(0.0, -cord - 0.16, 0.0), _glow)
	_light = OmniLight3D.new()
	_light.position.y = -0.22 if kind == Kind.TUBES else -cord - 0.24
	_light.light_color = color
	_light.omni_range = reach
	_light.omni_attenuation = 0.9
	_light.light_size = 0.0
	_light.shadow_enabled = true
	_light.shadow_bias = 0.06
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 24.0
	_light.distance_fade_shadow = 17.0
	_light.distance_fade_length = 6.0
	_swinging.add_child(_light)
	_calm = randf_range(1.0, 6.0)
	_shine(true)
	if not Engine.is_editor_hint():
		Sounds.hum(&"light_hum", _light, HUM_DB + (2.0 if trouble > 0.0 else 0.0), HUM_REACH)


func _process(delta: float) -> void:
	_time += delta
	# Every sway means drawing its shadows anew, so it hangs still while nobody is near.
	var eye := get_viewport().get_camera_3d()
	if kind == Kind.HANGING and eye and eye.global_position.distance_to(global_position) < SWAY_RANGE:
		_swinging.rotation = Vector3(sin(_time * 0.9), 0.0, sin(_time * 1.3 + 1.0)) * SWAY
	if trouble <= 0.0 or Engine.is_editor_hint():
		return
	if _fit <= 0.0:
		_calm -= delta
		if _calm <= 0.0:
			_fit = randf_range(0.5, 1.8)
			_calm = randf_range(3.0, 9.0) / trouble
		return
	_fit -= delta
	_next -= delta
	if _fit <= 0.0:
		_shine(true)
	elif _next <= 0.0:
		_next = randf_range(0.04, 0.2)
		_shine(not _is_lit)


func _shine(lit: bool) -> void:
	if lit and not _is_lit:
		Sounds.play(&"light_flicker", _light.global_position, 0.12, false)
	_is_lit = lit
	var share := 1.0 if lit else DIM
	_light.light_energy = energy * share
	_glow.albedo_color = color.lightened(0.4) * lerpf(0.3, 1.0, share)


func _paint(albedo: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = albedo
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint


func _add_box(size: Vector3, at: Vector3, look: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add_part(box, at, look)


func _add_round(top: float, bottom: float, height: float, at: Vector3, look: Material) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = top
	cone.bottom_radius = bottom
	cone.height = height
	cone.radial_segments = 10
	cone.cap_bottom = look == _glow
	_add_part(cone, at, look)


func _add_part(mesh: PrimitiveMesh, at: Vector3, look: Material) -> void:
	mesh.material = look
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	if look == _glow or kind == Kind.TUBES:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swinging.add_child(part)
