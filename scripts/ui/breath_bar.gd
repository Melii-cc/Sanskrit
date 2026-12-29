class_name BreathBar
extends Control
## The breathing bar at the bottom of the screen, with the microphone's loudness above it.

const MIC_HEIGHT := 3.0
const BAR_TOP := 5.0
const INK := Color(0.88, 0.85, 0.74)
const BACK := Color(0.04, 0.03, 0.03, 0.9)
const RED := Color(0.62, 0.05, 0.04)
const LOUD := Color(0.95, 0.16, 0.1)
const FEEDBACK_TIME := 0.35

var breathing: Breathing


func _process(_delta: float) -> void:
	visible = breathing != null and breathing.active
	if visible:
		queue_redraw()


func _draw() -> void:
	if not breathing:
		return
	var fresh := breathing.since_breath < FEEDBACK_TIME
	var bar := Rect2(0.0, BAR_TOP, roundf(size.x), size.y - BAR_TOP)
	var frame := INK
	if fresh and not breathing.was_quiet:
		# A loud breath rattles the bar.
		bar.position.y += 1.0 if fmod(breathing.since_breath, 0.1) < 0.05 else -1.0
		frame = LOUD
	draw_rect(bar, frame)
	var inside := bar.grow(-1.0)
	draw_rect(inside, BACK)

	var zone_width := roundf(inside.size.x * Breathing.ZONE)
	var zone := Rect2(roundf(inside.get_center().x - zone_width * 0.5), inside.position.y,
			zone_width, inside.size.y)
	draw_rect(zone, INK if fresh and breathing.was_quiet else RED)
	var x := roundf(inside.position.x + breathing.line * (inside.size.x - 2.0))
	draw_rect(Rect2(x - 1.0, bar.position.y - 2.0, 4.0, bar.size.y + 4.0), Color.BLACK)
	draw_rect(Rect2(x, bar.position.y - 2.0, 2.0, bar.size.y + 4.0), Color.WHITE)

	if breathing.microphone.is_heard:
		_draw_microphone(bar.size.x)


func _draw_microphone(width: float) -> void:
	draw_rect(Rect2(0.0, 0.0, width, MIC_HEIGHT), BACK)
	var level := breathing.microphone.level
	draw_rect(Rect2(0.0, 0.0, roundf(level * width), MIC_HEIGHT),
			LOUD if level > Breathing.MIC_LIMIT else INK)
	draw_rect(Rect2(roundf(width * Breathing.MIC_LIMIT), 0.0, 1.0, MIC_HEIGHT), RED)
