class_name AmmoBlocks
extends Control
## One white block per round in the pistol, restless like the text. Fired ones stay as a shadow.

const BLOCK := Vector2(4, 7)
const GAP := 2.0
const FRAMES_PER_SECOND := 9.0
const FULL := Color(0.95, 0.94, 0.9)
const SPENT := Color(0.95, 0.94, 0.9, 0.16)
const SHADOW := Color(0.0, 0.0, 0.0, 0.8)

var loaded := 0:
	set(value):
		if value != loaded:
			loaded = value
			queue_redraw()

var _time := 0.0


func _process(delta: float) -> void:
	var before := floorf(_time * FRAMES_PER_SECOND)
	_time += delta
	if floorf(_time * FRAMES_PER_SECOND) != before:
		queue_redraw()


func _draw() -> void:
	var time := floorf(_time * FRAMES_PER_SECOND) / FRAMES_PER_SECOND
	var left := size.x - Pistol.MAGAZINE_SIZE * (BLOCK.x + GAP) + GAP
	for i in Pistol.MAGAZINE_SIZE:
		var corner := Vector2(left + i * (BLOCK.x + GAP), size.y - BLOCK.y - 1.0)
		if i < loaded:
			corner.y += roundf(sin(time * 5.0 + i * 1.4) * 0.9)
			draw_rect(Rect2(corner + Vector2.ONE, BLOCK), SHADOW)
			draw_rect(Rect2(corner, BLOCK), FULL)
		else:
			draw_rect(Rect2(corner, BLOCK), SPENT)
