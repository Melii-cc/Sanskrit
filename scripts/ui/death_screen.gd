class_name DeathScreen
extends Control
## What is left after the screen has shattered. The clicks are caught by a real button that
## hud.gd lays over it, because the mouse can't reach into the tiny screen this is drawn on.

signal button_shown

const TITLE := "YOU DIED"
const TITLE_PIXEL := 4.0
const TITLE_START := 0.45
const LETTER_TIME := 0.09
const SLAM_TIME := 0.07  ## Each letter falls into place from slightly above.
const LINE_START := 1.4
const BUTTON_START := 1.7
const BUTTON_SIZE := Vector2(46, 13)
const BUTTON_DROP := 22.0  ## Distance below the middle of the screen.
const FRAMES_PER_SECOND := 9.0
const SPLINTERS := 26

const INK := Color(0.88, 0.85, 0.74)
const HOVER := Color(0.55, 0.05, 0.04)
const BLOOD := Color(0.7, 0.05, 0.04)
const GLOW := Color(0.3, 0.012, 0.01)
const SHAPE := Color(0.018, 0.004, 0.005)  ## The monster in front of the glow.
const EYES := Color(1.0, 0.9, 0.68)
const SKIN := Color(0.2, 0.13, 0.12)
const BLOCK := 5.0  ## The face stays censored here as well.
const GLASS := Color(0.6, 0.68, 0.72)

const MONSTER_LINES: Array[String] = ["It was right behind you", "It never stopped listening",
		"It will remember where you hide", "You should have run"]
const OTHER_LINES: Array[String] = ["Nobody heard you", "The dark keeps you", "Not much of you is left"]

var hovered := false
var by_monster := false  ## Then it looks back at the player.

var _time := 0.0
var _title := BLOOD  ## Without blood, everything red turns pale.
var _glow := GLOW
var _line := ""
var _button_shown := false
var _drips: Array[Vector3] = []  ## Column in the title, length and start of each drop of blood.
var _splinters: Array[Vector4] = []  ## Position as a share of the screen, speed and phase.


func _ready() -> void:
	set_process(false)


func button_rect() -> Rect2:
	var corner := (size * 0.5).floor() + Vector2(-BUTTON_SIZE.x * 0.5, BUTTON_DROP)
	return Rect2(corner, BUTTON_SIZE)


func start() -> void:
	set_process(true)
	if Settings.hide_blood:
		_title = INK.darkened(0.15)
		_glow = Color(0.09, 0.11, 0.14)
	_line = (MONSTER_LINES if by_monster else OTHER_LINES).pick_random()
	for letter in TITLE.length():
		var rows: String = PixelText.GLYPHS.get(TITLE[letter], "00000")
		for column in 3:
			# Blood only runs from where a letter touches the bottom.
			if rows[4].to_int() & (4 >> column) and randf() < 0.6 and not Settings.hide_blood and not Settings.plain_font:
				_drips.append(Vector3(letter * 4 + column + randi_range(0, 3) * 0.25,
						randf_range(2.0, 8.0), randf_range(0.0, 1.5)))
	for i in SPLINTERS:
		_splinters.append(Vector4(randf(), randf(), randf_range(0.015, 0.06), randf() * TAU))


func _process(delta: float) -> void:
	_time += delta
	if not _button_shown and _time >= BUTTON_START:
		_button_shown = true
		button_shown.emit()
	queue_redraw()


func _draw() -> void:
	var middle := (size * 0.5).floor()
	_draw_glow(middle)
	if by_monster:
		_draw_monster(middle)
	_draw_splinters()
	var left := middle.x - (_letter_place(TITLE.length()) - 1.0) * TITLE_PIXEL * 0.5
	_draw_title(Vector2(left, middle.y - 18.0))
	if _time > LINE_START:
		# Typed out like everything else that is said in the game.
		var letters := int((_time - LINE_START) / 0.03)
		PixelText.draw_line_at(self, _line.left(letters),
				Vector2(floorf(middle.x - PixelText.line_width(_line) * 0.5), middle.y + 11.0), INK.darkened(0.25))
	if _button_shown:
		_draw_button()


## A red light behind everything that beats like a slowing heart.
func _draw_glow(middle: Vector2) -> void:
	var strength := smoothstep(0.0, 1.2, _time)
	var beat := pow(maxf(sin(_time * 2.6), 0.0), 8.0) + 0.6 * pow(maxf(sin(_time * 2.6 - 0.9), 0.0), 8.0)
	draw_set_transform(middle + Vector2(0, -8), 0.0, Vector2(1.5, 0.9))
	for i in 7:
		var radius := (0.62 - i * 0.08) * size.y * (1.0 + beat * 0.05)
		draw_circle(Vector2.ZERO, radius, Color(_glow, 0.24 * strength * (1.0 + beat * 0.35)))
	draw_set_transform(Vector2.ZERO)


## Head and shoulders behind the title, with a restless mosaic instead of a face.
func _draw_monster(middle: Vector2) -> void:
	var sway := roundf(sin(_time * 0.7) * 1.4)
	var top := middle + Vector2(sway, -47.0)
	draw_rect(Rect2(top + Vector2(-10, 0), Vector2(20, 28)), SHAPE)
	draw_rect(Rect2(top + Vector2(-5, 26), Vector2(10, 8)), SHAPE)
	draw_rect(Rect2(top + Vector2(-27, 32), Vector2(54, 40)), SHAPE)
	draw_rect(Rect2(top + Vector2(-23, 30), Vector2(46, 3)), SHAPE)
	if _time < 0.9:
		return
	var tick := floorf(_time * 11.0)
	for y in 6:
		for x in 5:
			var is_corner := x in [0, 4] and y in [0, 5]
			if is_corner and _noise(x, y, floorf(_time * 3.0)) < 0.6:
				continue
			var color := SKIN * lerpf(0.35, 1.1, _noise(x, y, tick))
			# What is left of the eyes jumps between blocks.
			if y == 2 and x in [1, 3] and _noise(x, 9, tick) > 0.12:
				color = color.lerp(EYES, lerpf(0.35, 0.8, _noise(x, 8, tick)))
			color.a = 1.0
			draw_rect(Rect2(top + Vector2(-12.0 + x * BLOCK, -1.0 + y * BLOCK), Vector2(BLOCK, BLOCK)), color)


func _noise(x: float, y: float, tick: float) -> float:
	return fposmod(sin(x * 12.99 + y * 78.23 + tick * 37.72) * 43758.55, 1.0)


## Bits of the broken screen that still sink through the dark.
func _draw_splinters() -> void:
	for splinter in _splinters:
		var y := fmod(splinter.y + _time * splinter.z, 1.0)
		var x := splinter.x + sin(_time * 0.6 + splinter.w) * 0.012
		var glint := pow(absf(sin(_time * 1.3 + splinter.w)), 6.0)
		draw_rect(Rect2((Vector2(x, y) * size).floor(), Vector2(1.0 + roundf(splinter.z * 20.0), 1.0)),
				Color(GLASS, 0.18 + 0.7 * glint))


## Where a letter of the title starts, in its own dots.
func _letter_place(index: int) -> float:
	if not Settings.plain_font:
		return index * 4.0
	# Measured at its real size, because small letters are rounded.
	return PixelText.plain(false).get_string_size(TITLE.left(index), HORIZONTAL_ALIGNMENT_LEFT, -1,
			roundi(PixelText.PLAIN_SIZE * TITLE_PIXEL)).x / TITLE_PIXEL + index * 0.15


func _draw_title(corner: Vector2) -> void:
	for i in TITLE.length():
		var since := _time - TITLE_START - i * LETTER_TIME
		if since < 0.0:
			break
		var fall := roundf((1.0 - clampf(since / SLAM_TIME, 0.0, 1.0)) * -9.0)
		# Now and then a letter twitches.
		var twitch := 1.0 if not Settings.plain_font and sin(floorf(_time * FRAMES_PER_SECOND) * 12.9 + i * 78.2) > 0.985 else 0.0
		PixelText.draw_glyph(self, TITLE[i],
				corner + Vector2(_letter_place(i) * TITLE_PIXEL + twitch, fall), TITLE_PIXEL, _title)
	var landed := TITLE_START + TITLE.length() * LETTER_TIME
	for drip in _drips:
		var length := drip.y * (1.0 - exp(-maxf(_time - landed - drip.z, 0.0) * 0.8))
		if length >= 1.0:
			var at := corner + Vector2(drip.x * TITLE_PIXEL, 5.0 * TITLE_PIXEL)
			draw_rect(Rect2(at.floor(), Vector2(1.0, floorf(length))), BLOOD)
			draw_rect(Rect2(at.floor() + Vector2(0.0, floorf(length)), Vector2(1.0, 1.0)), BLOOD.lightened(0.15))


func _draw_button() -> void:
	var rect := button_rect()
	draw_rect(rect, INK)
	draw_rect(rect.grow(-1.0), HOVER if hovered else Color(0.02, 0.005, 0.005))
	PixelText.draw_line_at(self, "RESPAWN", rect.position + Vector2(floorf((rect.size.x - PixelText.line_width("RESPAWN") + 1.0) * 0.5), 4), Color.WHITE if hovered else INK)
