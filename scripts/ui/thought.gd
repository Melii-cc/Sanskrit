class_name Thought
extends Control
## A line of yellow text in the middle of a black screen, with an arrow below that asks for any key.

signal passed

const DOT := 6.0  ## Size of a big pixel, the same as in the game.
const LETTER_TIME := 0.055
const FRAMES_PER_SECOND := 9.0

var _words := ""
var _time := 0.0


func show_words(words: String) -> void:
	_words = words
	_time = 0.0
	modulate.a = 1.0
	visible = true
	await passed
	Sounds.play_flat(&"ui_click", 0.4)
	await create_tween().tween_property(self, "modulate:a", 0.0, 0.5).finished
	visible = false


func _is_complete() -> bool:
	return _time > _words.length() * LETTER_TIME + 0.3


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) \
			and event.is_pressed() and not event.is_echo():
		if _is_complete():
			passed.emit()
		else:
			_time = _words.length() * LETTER_TIME + 0.31  # All of it at once.


func _draw() -> void:
	var unit := DOT / get_viewport().get_final_transform().get_scale().x
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)
	var area := (size / unit).floor()
	var at := Vector2(floorf((area.x - PixelText.line_width(_words)) * 0.5), floorf(area.y * 0.5) - 6.0)
	var time := floorf(_time * FRAMES_PER_SECOND) / FRAMES_PER_SECOND
	for i in mini(_words.length(), floori(_time / LETTER_TIME)):
		var bob := 0.0 if Settings.plain_font else roundf(sin(time * 3.0 + i * 0.8) * 0.7)
		PixelText.draw_glyph(self, _words[i], at + Vector2(0.0, bob), 1.0, Palette.highlight)
		at.x += PixelText.line_width(_words[i])
	if _is_complete():
		var tip := Vector2(floorf(area.x * 0.5) - 2.0, floorf(area.y * 0.5) + 8.0 + roundf(sin(_time * 7.0)))
		for row in 3:
			draw_rect(Rect2(tip + Vector2(row, row), Vector2(5 - row * 2, 1)), Palette.highlight)
