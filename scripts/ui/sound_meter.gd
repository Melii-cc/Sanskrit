class_name SoundMeter
extends Control
## Shows how loud the player is being. Jumps up with each noise and then falls away.

const BARS := 16
const FALL_SPEED := 0.9
const QUIET := Color(0.75, 0.8, 0.78)

var level := 0.0

var _shown := 0.0
var _drawn := -1


func _ready() -> void:
	Sounds.noise_made.connect(func(_at: Vector3, loudness: float) -> void:
		level = maxf(level, clampf(loudness, 0.0, 1.0)))


func _process(delta: float) -> void:
	level = move_toward(level, 0.0, FALL_SPEED * delta)
	_shown = lerpf(_shown, level, minf(delta * 25.0, 1.0))
	if _lit_bars() != _drawn:
		queue_redraw()


func _lit_bars() -> int:
	return ceili(_shown * BARS - 0.5)


func _draw() -> void:
	_drawn = _lit_bars()
	var step := floorf(size.x / BARS)
	for i in BARS:
		var amount := float(i + 1) / BARS
		var height := roundf(lerpf(0.3, 1.0, amount) * size.y)
		var color := QUIET.lerp(Palette.warning, smoothstep(0.35, 0.8, amount))
		color.a = 0.95 if i < _drawn else 0.15
		draw_rect(Rect2(i * step, size.y - height, step - 1.0, height), color)
