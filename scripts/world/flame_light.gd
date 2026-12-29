extends OmniLight3D
## Makes a light flicker like fire.

@export var flicker := 0.25

var _base := 0.0
var _time := randf() * 100.0


func _ready() -> void:
	_base = light_energy


func _process(delta: float) -> void:
	_time += delta
	var wave := sin(_time * 9.0) * 0.5 + sin(_time * 23.0) * 0.3 + sin(_time * 4.1) * 0.2
	light_energy = _base * (1.0 + wave * flicker)
