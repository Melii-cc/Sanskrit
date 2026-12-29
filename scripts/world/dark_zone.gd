class_name DarkZone
extends Area3D
## Takes away the faint light that is everywhere else while the player is inside, so that
## only real light sources are left. Fades, like eyes getting used to the dark.

@export var fade_time := 1.2
## How much of the normal ambient light and fog glow remains.
@export_range(0.0, 1.0, 0.01) var remaining := 0.03

var _ambient := 0.0
var _fog := 0.0
var _tween: Tween

@onready var _environment: Environment = get_world_3d().environment


func _ready() -> void:
	_ambient = _environment.ambient_light_energy
	_fog = _environment.fog_light_energy
	body_entered.connect(func(_body: Node3D) -> void: _fade(remaining))
	body_exited.connect(func(_body: Node3D) -> void: _fade(1.0))


func _exit_tree() -> void:
	_environment.ambient_light_energy = _ambient
	_environment.fog_light_energy = _fog


func _fade(amount: float) -> void:
	if not is_inside_tree():
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(_environment, "ambient_light_energy", _ambient * amount, fade_time)
	_tween.tween_property(_environment, "fog_light_energy", _fog * amount, fade_time)
