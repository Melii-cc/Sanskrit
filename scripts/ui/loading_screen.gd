class_name LoadingScreen
extends Control
## A small symbol that spins in the bottom right corner, and a bar that grows from there to the middle.

const COLOR := Color(0.93, 0.91, 0.88)
const ACCENT := Color(0.93, 0.2, 0.32)
const SYMBOL := 15.0  ## Radius.
const MARGIN := Vector2(46.0, 42.0)  ## From the corner to the middle of the symbol.
const BAR_HEIGHT := 3.0
const SPIN := 2.6  ## Radians per second.

var progress := 0.0

var _shown := 0.0  ## Follows the progress smoothly.
var _time := 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_shown = 0.0 if progress == 0.0 else lerpf(_shown, progress, minf(delta * 9.0, 1.0))
	queue_redraw()


func _draw() -> void:
	var middle := size - MARGIN
	# Three blades around a dot. Every turn starts with a push.
	var turn := _time * SPIN + sin(_time * SPIN) * 0.6
	for i in 3:
		var angle := turn + i * TAU / 3.0
		draw_arc(middle, SYMBOL, angle, angle + 1.35, 14, COLOR, 3.0, true)
		draw_arc(middle, SYMBOL * 0.55, angle + 0.35, angle + 1.0, 8, Color(COLOR, 0.55), 3.0, true)
	draw_circle(middle, 2.6 + sin(_time * 5.0) * 0.5, ACCENT, true, -1.0, true)

	var right := middle.x - SYMBOL - 18.0
	var length := right - size.x * 0.5
	var y := roundf(middle.y - BAR_HEIGHT * 0.5)
	draw_rect(Rect2(right - length, y, length, BAR_HEIGHT), Color(COLOR, 0.13))
	draw_rect(Rect2(right - length * _shown, y, length * _shown, BAR_HEIGHT), COLOR)
	if _shown > 0.0:
		draw_rect(Rect2(right - length * _shown, y - 1.0, 3.0, BAR_HEIGHT + 2.0), ACCENT)
