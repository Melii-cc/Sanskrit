class_name MaskView
extends Control
## The view through the eye holes of a mask, drawn in big pixels: its inside covers the edges of the
## screen, and a ridge for the nose comes up from below.

const INSIDE := Color(0.03, 0.028, 0.026)
const RIM := Color(0.12, 0.11, 0.1)
const SLIDE_TIME := 0.25

var is_worn := false

var _shown := 0.0
var _rows: Array[Vector4] = []  ## For each row of dots: left and right end of the hole, and of the nose.
var _drawn_for := Vector2.ZERO


func _process(delta: float) -> void:
	var before := _shown
	_shown = move_toward(_shown, 1.0 if is_worn else 0.0, delta / SLIDE_TIME)
	visible = _shown > 0.0
	if _shown != before or size != _drawn_for:
		queue_redraw()


## Two round holes that nearly touch, seen from very close.
func _cut_holes() -> void:
	_rows.clear()
	_drawn_for = size
	var open := lerpf(1.7, 1.0, ease(_shown, 0.4))
	var hole := Vector2(size.x * 0.27, size.y * 0.47) * open
	var apart := size.x * 0.235
	for y in int(size.y):
		var up := absf(y - size.y * 0.47) / hole.y
		var half := hole.x * sqrt(maxf(1.0 - pow(up, 2.6), 0.0))
		var nose := 0.0
		if up >= 1.0:
			_rows.append(Vector4(size.x * 0.5, size.x * 0.5, 0.0, 0.0))
			continue
		var gap := maxf(apart - half, 0.0)
		if y > size.y * 0.47:
			nose = maxf(gap, (y / size.y - 0.62) * size.x * 0.2)
		else:
			nose = gap
		_rows.append(Vector4(size.x * 0.5 - apart - half, size.x * 0.5 + apart + half,
				size.x * 0.5 - nose, size.x * 0.5 + nose).round())


func _draw() -> void:
	_cut_holes()
	for y in _rows.size():
		var row := _rows[y]
		_line(0.0, row.x, y)
		_line(row.y, size.x, y)
		_line(row.z, row.w, y)
		if row.y > row.x:
			_dot(row.x, y)
			_dot(row.y - 1.0, y)
			if row.w > row.z:
				_dot(row.z - 1.0, y)
				_dot(row.w, y)


func _line(from: float, to: float, y: int) -> void:
	if to > from:
		draw_rect(Rect2(from, y, to - from, 1.0), INSIDE)


func _dot(x: float, y: int) -> void:
	draw_rect(Rect2(x, y, 1.0, 1.0), RIM)
