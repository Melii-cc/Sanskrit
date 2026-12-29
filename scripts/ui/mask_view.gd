class_name MaskView
extends ColorRect
## The view through the eye holes of a mask, drawn by mask_view.gdshader. It lies right on top of the
## world, so that cracks in the screen and the rest of the interface stay in front of it.

const SLIDE_TIME := 0.3
const SWAY := 0.0011  ## How far the holes stay behind for each unit of mouse movement,
const MOST_SWAY := 0.05  ## up to this far.

var is_worn := false

var _shown := 0.0
var _sway := Vector2.ZERO


func _process(delta: float) -> void:
	_shown = move_toward(_shown, 1.0 if is_worn else 0.0, delta / SLIDE_TIME)
	visible = _shown > 0.0
	if not visible:
		return
	_sway = _sway.lerp(Vector2.ZERO, minf(delta * 7.0, 1.0))
	material.set_shader_parameter(&"amount", _shown)
	material.set_shader_parameter(&"aspect", size.x / maxf(size.y, 1.0))
	material.set_shader_parameter(&"sway", _sway)


## The head has turned by [param motion].
func turned(motion: Vector2) -> void:
	_sway = (_sway + motion * SWAY).limit_length(MOST_SWAY)
