class_name BookView
extends Control
## An open book. It comes up from below, opens, and its pages bend as they are turned.

signal closed

const RISE_TIME := 0.3
const OPEN_TIME := 0.65
const TURN_TIME := 0.55
const LINE_HEIGHT := 8.0
const PADDING := 7.0
const STRIPS := 8  ## Pieces that a turning page is bent into.
const BEND := 0.75  ## How far the edge of a turning page lags behind.
const LIFT := 0.24  ## How much a page that stands up seems to rise.
const PAPER := Color(0.78, 0.71, 0.55)
const LEATHER := Color(0.3, 0.08, 0.06)
const GOLD := Color(0.8, 0.6, 0.22)
const INK := Color(0.16, 0.1, 0.07)

var is_open := false

var _title := ""
var _texts: Array[String] = []
var _faces: Array[PackedVector2Array] = []  ## The inked dots of each page, from its top left corner.
var _cover := PackedVector2Array()
var _plain_faces: Array[Array] = []  ## The same as lines with their places, for the plain font. Then there are no dots.
var _plain_cover := []
var _spread := 0  ## Counts pairs of pages.
var _rise := 0.0  ## Seconds, like _opened.
var _opened := 0.0
var _turn := -1.0  ## From 0 to 1 while a page is turning.
var _way := 1  ## 1 turns forwards, -1 back.


func _ready() -> void:
	visible = false
	resized.connect(_write)
	Settings.changed.connect(_write)


func open(title: String, texts: Array[String]) -> void:
	_title = title
	_texts = texts
	_spread = 0
	_rise = 0.0
	_opened = 0.0
	_turn = -1.0
	is_open = true
	visible = true
	_write()
	Sounds.play_flat(&"menu", 0.35)


func close() -> void:
	is_open = false


func hide_now() -> void:
	is_open = false
	visible = false


func spreads() -> int:
	return ceili(_faces.size() / 2.0)


## Turns a page if there is one in that direction.
func turn(way: int) -> void:
	if not is_open or _opened < OPEN_TIME or _turn >= 0.0 \
			or _spread + way < 0 or _spread + way >= spreads():
		return
	_way = way
	_turn = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	if is_open:
		_rise = minf(_rise + delta, RISE_TIME)
		if _rise == RISE_TIME:
			_opened = minf(_opened + delta, OPEN_TIME)
	else:
		_opened = maxf(_opened - delta * 1.7, 0.0)
		if _opened == 0.0:
			_rise = maxf(_rise - delta * 1.4, 0.0)
			if _rise == 0.0:
				visible = false
				closed.emit()
	if _turn >= 0.0:
		_turn += delta / TURN_TIME
		if _turn >= 1.0:
			_turn = -1.0
			_spread += _way
	queue_redraw()


# --- Text --------------------------------------------------------------------

func _page_size() -> Vector2:
	return Vector2(minf(floorf(size.x * 0.5) - 9.0, 96.0), size.y - 27.0)


## Lays out all texts and works out which dots are inked. The first page has the title.
func _write() -> void:
	if _texts.is_empty():
		return
	var page := _page_size()
	var width := page.x - PADDING * 2.0
	var lines_per_page := floori((page.y - PADDING * 2.0 - 6.0) / LINE_HEIGHT)
	_faces.clear()
	_plain_faces.clear()
	_add_face(_centered(_title, page, page.y * 0.4))
	_plain_cover = _centered(_title, page, page.y * 0.32)
	_cover = _dots(_plain_cover)
	for text in _texts:
		var lines := DialogBox.wrap_text(text, width)
		for i in range(0, lines.size(), lines_per_page):
			var written := []
			for row in mini(lines_per_page, lines.size() - i):
				written.append([lines[i + row], Vector2(PADDING, PADDING + row * LINE_HEIGHT)])
			var number := str(_faces.size())
			written.append([number, Vector2(floorf((page.x - PixelText.line_width(number)) * 0.5), page.y - 8.0)])
			_add_face(written)
	_spread = clampi(_spread, 0, spreads() - 1)


func _add_face(written: Array) -> void:
	_plain_faces.append(written)
	_faces.append(_dots(written))


static func _dots(written: Array) -> PackedVector2Array:
	var dots := PackedVector2Array()
	if not Settings.plain_font:
		for line: Array in written:
			dots.append_array(PixelText.dots_of(line[0], line[1]))
	return dots


func _centered(text: String, page: Vector2, top: float) -> Array:
	var written := []
	var lines := DialogBox.wrap_text(text, page.x - PADDING * 2.0)
	for i in lines.size():
		var left := floorf((page.x - PixelText.line_width(lines[i])) * 0.5)
		written.append([lines[i], Vector2(left, floorf(top) + i * LINE_HEIGHT)])
	return written


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	var page := _page_size()
	var up := ease(_rise / RISE_TIME, 0.35)
	var opening := smoothstep(0.0, 1.0, _opened / OPEN_TIME)
	# Closed, only the right half is there, so the book slides over while it opens.
	var spine := Vector2(roundf(size.x * 0.5 - page.x * 0.5 * (1.0 - opening)),
			roundf(6.0 + (1.0 - up) * size.y))
	var is_ajar := opening < 1.0

	draw_rect(Rect2(spine + Vector2(-1, -3), Vector2(page.x + 5.0, page.y + 6.0)), LEATHER)
	if not is_ajar:
		draw_rect(Rect2(spine + Vector2(-page.x - 4.0, -3), Vector2(page.x + 4.0, page.y + 6.0)), LEATHER)
	var left := _spread * 2
	var right := left + 1
	var angle := 0.0
	var front := right
	if _turn >= 0.0:
		var share := smoothstep(0.0, 1.0, _turn)
		if _way > 0:
			right += 2
			angle = share * PI
		else:
			left -= 2
			front = left + 1
			angle = (1.0 - share) * PI
	_draw_page(right, spine, page, 1.0)
	if not is_ajar:
		_draw_page(left, spine - Vector2(page.x, 0.0), page, -1.0)
	if is_ajar:
		_draw_leaf(spine, page, opening * PI, true, 0, 0)
	elif _turn >= 0.0:
		_draw_leaf(spine, page, angle, false, front, front + 1)


## A page that lies flat. [param side] is 1 on the right and -1 on the left.
func _draw_page(face: int, corner: Vector2, page: Vector2, side: float) -> void:
	# The edges of the pages below, more of them the thicker that side of the book is.
	var below := _spread if side < 0.0 else spreads() - 1 - _spread
	for i in clampi(below + 1, 1, 3):
		draw_rect(Rect2(corner + Vector2(side * (3 - i) * 0.8, 3 - i).round(), page), PAPER.darkened(0.35 - i * 0.08))
	draw_rect(Rect2(corner, page), PAPER)
	# Shadow towards the spine.
	for i in 6:
		var x := float(i) if side > 0.0 else page.x - 1.0 - i
		draw_rect(Rect2(corner + Vector2(x, 0.0), Vector2(1.0, page.y)), Color(0.2, 0.1, 0.05, 0.32 - i * 0.05))
	if face >= 0 and face < _faces.size():
		for dot in _faces[face]:
			draw_rect(Rect2(corner + dot, Vector2.ONE), INK)
		if Settings.plain_font:
			for line: Array in _plain_faces[face]:
				PixelText.ink_plain(self, line[0], corner + line[1], 1.0, INK)


## Where a point of a turning page is on the screen. It lies on the right at an angle of 0 and
## on the left at PI, and its free edge follows a little late.
func _bent(spine: Vector2, page: Vector2, angle: float, point: Vector2, stiff: bool) -> Vector2:
	var here := _angle_at(angle, point.x / page.x, stiff)
	return spine + Vector2(cos(here) * point.x, point.y - sin(here) * point.x * LIFT)


func _angle_at(angle: float, along: float, stiff: bool) -> float:
	var bend := 0.0 if stiff else BEND * sin(angle) * along * along
	return angle - bend * (1.0 if _way > 0 else -1.0)


func _draw_leaf(spine: Vector2, page: Vector2, angle: float, is_cover: bool, front: int, back: int) -> void:
	var grown := page + (Vector2(4, 6) if is_cover else Vector2.ZERO)
	var top := Vector2(0, -3) if is_cover else Vector2.ZERO
	for i in STRIPS:
		var from := grown.x * i / STRIPS
		var to := grown.x * (i + 1) / STRIPS
		var here := _angle_at(angle, (i + 0.5) / STRIPS, is_cover)
		var color := PAPER
		if is_cover and here < PI * 0.5:
			color = LEATHER.lightened(0.06)
		color = color.darkened(sin(here) * 0.42)
		var corners := PackedVector2Array([
				_bent(spine, grown, angle, top + Vector2(from, 0), is_cover),
				_bent(spine, grown, angle, top + Vector2(to, 0), is_cover),
				_bent(spine, grown, angle, top + Vector2(to, grown.y), is_cover),
				_bent(spine, grown, angle, top + Vector2(from, grown.y), is_cover)])
		draw_primitive(corners, [color, color, color, color], [])
	# The text bends along. Its back is seen mirrored from here, so it counts from the free edge.
	for is_back: bool in [false, true]:
		var face := back if is_back else front
		var dots: PackedVector2Array = _cover if is_cover and not is_back else \
				(_faces[face] if face < _faces.size() else PackedVector2Array())
		var ink := GOLD if is_cover and not is_back else INK
		for dot in dots:
			var point := Vector2(page.x - 1.0 - dot.x, dot.y) if is_back else dot
			if (_angle_at(angle, point.x / page.x, is_cover) > PI * 0.5) == is_back:
				draw_rect(Rect2(_bent(spine, page, angle, point, is_cover).round(), Vector2.ONE), ink)
		if Settings.plain_font:
			var written: Array = _plain_cover if is_cover and not is_back else \
					(_plain_faces[face] if face < _plain_faces.size() else [])
			for line: Array in written:
				_bend_line(line, spine, page, angle, is_cover, is_back, ink)
	draw_set_transform(Vector2.ZERO)


## Writes a plain line onto a turning page, with every letter as slanted as the paper below it.
func _bend_line(line: Array, spine: Vector2, page: Vector2, angle: float, is_cover: bool, is_back: bool, ink: Color) -> void:
	var words: String = line[0]
	var at: Vector2 = line[1]
	for letter in words:
		var point := Vector2(page.x - at.x if is_back else at.x, at.y)
		var here := _angle_at(angle, point.x / page.x, is_cover)
		if (here > PI * 0.5) == is_back:
			var along := Vector2(cos(here), -sin(here) * LIFT) * (-1.0 if is_back else 1.0)
			draw_set_transform_matrix(Transform2D(along, Vector2.DOWN, _bent(spine, page, angle, point, is_cover)))
			PixelText.ink_plain(self, letter, Vector2.ZERO, 1.0, ink)
		at.x += PixelText.line_width(letter)
