class_name KeyIcons
extends HBoxContainer
## The signs of all keys in the top right corner. They sway like the rounds of the pistol, only a lot
## slower, and most of the time not at all.

const FRAMES_PER_SECOND := 9.0

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	var time := floorf(_time * FRAMES_PER_SECOND) / FRAMES_PER_SECOND
	for i in get_child_count():
		(get_child(i) as Control).position.y = roundf(sin(time * 1.7 + i * 1.4) * 0.62)
