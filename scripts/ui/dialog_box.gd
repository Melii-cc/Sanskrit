class_name DialogBox
extends Control
## Text that appears letter by letter: either yellow at the bottom of the screen, or in a box
## with the speaker's name and, after a question, a menu of answers.

signal closed

const LETTER_TIME := 0.036  ## Seconds per letter.
const PRESS_DELAY := 0.3  ## Between showing all of a text and going on to the next one.
const SKIP_DELAY := 0.12  ## Between a new text and showing all of it.
const LINE_HEIGHT := 9.0
const LINES := 3  ## Per page. Longer texts are spread over more pages.
const READING_TIME := 1.6  ## Yellow text moves on by itself after this long,
const READING_TIME_PER_LETTER := 0.045  ## plus this for each letter.
const SUBTITLE_LIFT := 26.0  ## Keeps clear of the bars and messages at the very bottom.
const FACE_ROOM := 13.0
const MARGIN := 5.0
const PADDING := 5.0
const VOICE_PITCH := 0.62  ## Of the click that voices are made of, for a dialog with a voice of 1.
const NARRATOR := 0.8  ## The voice of the yellow text.
const NOTES: Array[float] = [0.0, 7.0, 3.0, 10.0, 5.0, 12.0, 2.0, 8.0, -2.0]  ## Half tones, by letter.
const INK := Color(0.88, 0.85, 0.74)
const BACK := Color(0.03, 0.025, 0.03, 0.94)

var choice := 0

var _dialog: Dialog  ## Only set for the box.
var _questions: Array[Dialog] = []  ## The ones that led here, the latest last.
var _asked := {}  ## Answers that were chosen before.
var _pages: Array[PackedStringArray] = []  ## The lines of each page.
var _page := 0
var _letters := 0  ## How many of the page are shown.
var _next_letter := 0.0
var _wait := 0.0
var _read := 0.0
var _time := 0.0


func _ready() -> void:
	visible = false


## Yellow text that doesn't stop the player.
func show_text(texts: Array[String]) -> void:
	_dialog = null
	_begin(texts, clampf(size.x - 40.0, 40.0, 180.0))


func open(dialog: Dialog) -> void:
	_questions.clear()
	_say(dialog)


func _say(dialog: Dialog) -> void:
	_dialog = dialog
	if not dialog.answers.is_empty():
		_questions.append(dialog)
	_begin(dialog.pages, _box().size.x - PADDING * 2.0)


## Asks the latest question once more, but keeps it short.
func _ask_again() -> void:
	_dialog = _questions[-1]
	var short: Array[String] = [_dialog.again if _dialog.again else _dialog.pages[-1]]
	_begin(short, _box().size.x - PADDING * 2.0)


func close() -> void:
	if visible:
		visible = false
		_dialog = null
		closed.emit()


func has_box() -> bool:
	return visible and _dialog != null


func is_asking() -> bool:
	return has_box() and _page == _pages.size() - 1 and _is_complete() \
			and not _dialog.answers.is_empty()


## Shows the rest of the page at once, or else goes on to the next one.
func press() -> void:
	if not visible or _wait > 0.0:
		return
	if not _is_complete():
		_letters = _length()
		_wait = PRESS_DELAY
	elif is_asking():
		Sounds.play_flat(&"ui_click", 0.5)
		var answer := _dialog.answers[choice]
		_asked[answer] = true
		if answer.then:
			_say(answer.then)
		elif answer.goes_back and _questions.size() > 1:
			_questions.pop_back()
			_ask_again()
		else:
			close()
	else:
		_turn_page()


func choose(step: int) -> void:
	if is_asking():
		choice = posmod(choice + step, _dialog.answers.size())
		Sounds.play_flat(&"ui_click", 0.5, 1.5)


func _begin(texts: Array[String], width: float) -> void:
	_pages.clear()
	for text in texts:
		var lines := wrap_text(text, width)
		for i in range(0, lines.size(), LINES):
			_pages.append(lines.slice(i, i + LINES))
	if _pages.is_empty():
		_pages.append(PackedStringArray([""]))
	choice = 0
	visible = true
	_start_page(0)


func _start_page(page: int) -> void:
	_page = page
	_letters = 0
	_next_letter = 0.0
	_read = 0.0
	_wait = SKIP_DELAY


func _turn_page() -> void:
	if _page + 1 < _pages.size():
		_start_page(_page + 1)
	elif _dialog and _dialog.asks_again and not _questions.is_empty():
		_ask_again()
	else:
		close()


func _length() -> int:
	return "".join(_pages[_page]).length()


func _is_complete() -> bool:
	return _letters >= _length()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_wait = maxf(_wait - delta, 0.0)
	_next_letter -= delta
	while _next_letter <= 0.0 and not _is_complete():
		var letter := "".join(_pages[_page])[_letters]
		_letters += 1
		_next_letter += LETTER_TIME
		if letter in ".!?":
			_next_letter += LETTER_TIME * 5.0
		elif letter == ",":
			_next_letter += LETTER_TIME * 3.0
		else:
			_speak(letter)
	if not _dialog and _is_complete():
		_read += delta
		if _read > READING_TIME + READING_TIME_PER_LETTER * _length():
			_turn_page()
	queue_redraw()


## Every letter has a note of its own, so that words sound as if they were babbled.
func _speak(letter: String) -> void:
	var code := letter.to_upper().unicode_at(0)
	if letter == " " or letter.to_upper() not in PixelText.GLYPHS or letter in "'\"-()[]:<>_\\/":
		return
	var note := NOTES[code % NOTES.size()] + randf_range(-0.4, 0.4)
	var voice := _dialog.voice if _dialog else NARRATOR
	Sounds.play_flat(&"talk", 0.45 if _dialog else 0.25, voice * VOICE_PITCH * pow(2.0, note / 12.0))


## Breaks a text into lines that are at most [param width] dots wide.
static func wrap_text(text: String, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph in text.strip_edges().split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			while PixelText.line_width(word) > width:
				if line:
					lines.append(line)
					line = ""
				var fits := word.length() - 1
				while fits > 1 and PixelText.line_width(word.left(fits)) > width:
					fits -= 1
				lines.append(word.left(fits))
				word = word.substr(fits)
			if line and PixelText.line_width(line + " " + word) > width:
				lines.append(line)
				line = word
			else:
				line = word if not line else line + " " + word
		lines.append(line)
	return lines


# --- Drawing -----------------------------------------------------------------

func _box() -> Rect2:
	var box_size := Vector2(minf(size.x - MARGIN * 2.0, 220.0), LINES * LINE_HEIGHT + PADDING * 2.0)
	return Rect2(Vector2(floorf((size.x - box_size.x) * 0.5), size.y - MARGIN - box_size.y), box_size)


func _draw() -> void:
	var lines := _pages[_page] if _page < _pages.size() else PackedStringArray()
	if not _dialog:
		var top := size.y - SUBTITLE_LIFT - lines.size() * LINE_HEIGHT
		_draw_lines(lines, top, Palette.highlight, func(line: String) -> float:
				return floorf((size.x - PixelText.line_width(line)) * 0.5))
		return
	var box := _box()
	if _dialog.speaker:
		var tag := Rect2(box.position + Vector2(4, -10), Vector2(PixelText.line_width(_dialog.speaker) + 7.0, 11))
		_draw_panel(tag)
		PixelText.draw_line_at(self, _dialog.speaker, tag.position + Vector2(4, 3), Palette.highlight)
	_draw_panel(box)
	_draw_lines(lines, box.position.y + PADDING + 1.0, INK,
			func(_line: String) -> float: return box.position.x + PADDING)
	if is_asking():
		_draw_answers(box)
	elif _is_complete():
		_draw_arrow(box.end - Vector2(10, 7 - roundf(sin(_time * 7.0))))


func _draw_lines(lines: PackedStringArray, top: float, color: Color, left: Callable) -> void:
	var rest := _letters
	for i in lines.size():
		PixelText.draw_line_at(self, lines[i].left(maxi(rest, 0)),
				Vector2(left.call(lines[i]), top + i * LINE_HEIGHT), color)
		rest -= lines[i].length()


func _draw_panel(rect: Rect2) -> void:
	draw_rect(rect, INK)
	draw_rect(rect.grow(-1.0), BACK)


## The small arrow that shows that there is more.
func _draw_arrow(at: Vector2) -> void:
	for row in 3:
		draw_rect(Rect2(at + Vector2(row, row), Vector2(5 - row * 2, 1)), Palette.highlight)


func _draw_answers(box: Rect2) -> void:
	var rows: Array[PackedStringArray] = []
	var count := 0
	var widest := 0.0
	# Stays right of the middle, where the face of the speaker is.
	var room := box.end.x - (size.x * 0.5 + FACE_ROOM) - 16.0
	for answer in _dialog.answers:
		rows.append(wrap_text(answer.text, room))
		count += rows[-1].size()
		for line in rows[-1]:
			widest = maxf(widest, PixelText.line_width(line))
	var panel_size := Vector2(widest + 16.0, count * LINE_HEIGHT + 6.0)
	var panel := Rect2(box.end.x - panel_size.x, box.position.y - panel_size.y - 3.0,
			panel_size.x, panel_size.y)
	_draw_panel(panel)
	var y := panel.position.y + 5.0
	for i in rows.size():
		var chosen := i == choice
		if chosen:
			PixelText.draw_line_at(self, ">", Vector2(panel.position.x + 4.0 + roundf(sin(_time * 7.0) * 0.6), y), Palette.highlight)
		for line in rows[i]:
			PixelText.draw_line_at(self, line, Vector2(panel.position.x + 11.0, y),
					Palette.highlight if chosen else INK.darkened(0.55 if _asked.has(_dialog.answers[i]) else 0.2))
			y += LINE_HEIGHT
