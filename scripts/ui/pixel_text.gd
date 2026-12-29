class_name PixelText
extends Control
## Very chunky text that never sits still. Lines are stacked in the bottom right corner.
## With "plain_font" in the settings, everything that is written through here becomes a calm, sharp sans-serif.

## Each glyph is 3 pixels wide and 5 tall: one digit per row, whose three bits are the pixels.
const GLYPHS := {
	"A": "25755", "B": "65656", "C": "34443", "D": "65556", "E": "74647", "F": "74644",
	"G": "34553", "H": "55755", "I": "72227", "J": "11152", "K": "55655", "L": "44447",
	"M": "57755", "N": "65555", "O": "25552", "P": "65644", "Q": "25563", "R": "65655",
	"S": "34216", "T": "72222", "U": "55557", "V": "55552", "W": "55775", "X": "55255",
	"Y": "55222", "Z": "71247", "0": "75557", "1": "26227", "2": "71747", "3": "71717",
	"4": "55711", "5": "74717", "6": "74757", "7": "71122", "8": "75757", "9": "75717",
	"/": "11244", "-": "00700", ".": "00002", "[": "64446", "]": "31113", "+": "02720",
	",": "00024", "!": "22202", "?": "71202", "'": "22000", "\"": "55000", ":": "02020",
	"(": "24442", ")": "21112", ">": "42124", "<": "12421", "%": "51245", "_": "00007", "\\": "44211", "Ä": "52575", "Ö": "52552", "Ü": "50557",
}
## Letters that can't be told apart in 3 pixels: their width, then one number per row.
const WIDE_GLYPHS := {
	"M": [5, 17, 27, 21, 17, 17], "N": [4, 9, 13, 11, 9, 9], "W": [5, 17, 17, 21, 27, 17],
}
const FRAMES_PER_SECOND := 9.0
const PLAIN_SIZE := 7  ## Makes capitals as tall as the pixelated ones.
const SHARPNESS := 6  ## Real pixels for each dot, see DOT in hud.gd.
const OWN_FONT := &"own_font"  ## Where a label keeps the font it normally has.

@export var pixel := 1.0
@export var centered := false
@export var color := Color(0.88, 0.85, 0.74)

@export var text := "":
	set(value):
		text = value
		queue_redraw()

var lift := 0.0:  ## Distance kept from the bottom.
	set(value):
		if value != lift:
			lift = value
			queue_redraw()

var _time := 0.0


func _process(delta: float) -> void:
	var before := floorf(_time * FRAMES_PER_SECOND)
	_time += delta
	if text and floorf(_time * FRAMES_PER_SECOND) != before:
		queue_redraw()


func _draw() -> void:
	var lines := text.split("\n", false)
	for i in lines.size():
		var from_bottom := lines.size() - i
		_draw_line(lines[i], size.y - lift - from_bottom * 9.0 * pixel)


func _draw_line(line: String, y: float) -> void:
	var time := floorf(_time * FRAMES_PER_SECOND) / FRAMES_PER_SECOND
	var x := size.x - line_width(line) * pixel
	if centered:
		x = floorf(x * 0.5)
	for i in line.length():
		# Every letter bobs by whole pixels, slightly after the one before it.
		var bob := 0.0 if Settings.plain_font else roundf(sin(time * 5.0 + i * 0.8) * 0.9)
		draw_glyph(self, line[i], Vector2(x, y + bob * pixel), pixel, color)
		x += line_width(line[i]) * pixel


## Draws a line of small text that stands still, starting at its top left corner.
static func draw_line_at(canvas: CanvasItem, line: String, at: Vector2, ink: Color) -> void:
	if Settings.plain_font:
		_write_plain(canvas, line, at, 1.0, ink)
		return
	for character in line.to_upper():
		draw_glyph(canvas, character, at, 1.0, ink)
		at.x += line_width(character)


## In dots, with the gap after each letter.
static func line_width(line: String) -> float:
	if Settings.plain_font:
		return plain(false).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, PLAIN_SIZE).x
	var width := 0.0
	for character in line.to_upper():
		width += WIDE_GLYPHS[character][0] + 1.0 if character in WIDE_GLYPHS else 4.0
	return width


## The dots that make up a line of text, without a shadow.
static func dots_of(line: String, at: Vector2) -> PackedVector2Array:
	var dots := PackedVector2Array()
	for character in line.to_upper():
		var wide: Array = WIDE_GLYPHS.get(character, [])
		var rows: String = GLYPHS.get(character, "00000")
		var columns: int = wide[0] if wide else 3
		for row in 5:
			var bits: int = wide[row + 1] if wide else rows[row].to_int()
			for column in columns:
				if bits & (1 << (columns - 1 - column)):
					dots.append(at + Vector2(column, row))
		at.x += line_width(character)
	return dots


static func draw_glyph(canvas: CanvasItem, character: String, at: Vector2, dot: float, ink: Color) -> void:
	if Settings.plain_font:
		_write_plain(canvas, character, at, dot, ink)
		return
	character = character.to_upper()
	var wide: Array = WIDE_GLYPHS.get(character, [])
	var rows: String = GLYPHS.get(character, "00000")
	var columns: int = wide[0] if wide else 3
	for shadow: bool in [true, false]:
		for row in 5:
			var bits: int = wide[row + 1] if wide else rows[row].to_int()
			for column in columns:
				if bits & (1 << (columns - 1 - column)):
					var spot := at + Vector2(column, row) * dot
					if shadow:
						canvas.draw_rect(Rect2(spot + Vector2(dot, dot), Vector2(dot, dot)),
								Color(0.0, 0.0, 0.0, 0.8))
					else:
						canvas.draw_rect(Rect2(spot, Vector2(dot, dot)), ink)


# --- Plain letters -----------------------------------------------------------

static var _plain: Array[SystemFont] = []


static func plain(bold: bool) -> SystemFont:
	if _plain.is_empty():
		for weight: int in [400, 700]:
			var font := SystemFont.new()
			font.font_names = ["Arial", "Helvetica", "Liberation Sans", "sans-serif"]
			font.font_weight = weight
			font.hinting = TextServer.HINTING_NONE
			font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
			_plain.append(font)
	return _plain[1 if bold else 0]


## Just the letters, starting at their top left corner.
static func ink_plain(canvas: CanvasItem, line: String, at: Vector2, dot: float, ink: Color) -> void:
	canvas.draw_string(plain(false), at + Vector2(0.0, 5.0 * dot), line, HORIZONTAL_ALIGNMENT_LEFT, -1,
			roundi(PLAIN_SIZE * dot), ink, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO,
			TextServer.ORIENTATION_HORIZONTAL, SHARPNESS)


static func _write_plain(canvas: CanvasItem, line: String, at: Vector2, dot: float, ink: Color) -> void:
	ink_plain(canvas, line, at + Vector2(0.5, 0.5) * dot, dot, Color(0.0, 0.0, 0.0, 0.8 * ink.a))
	ink_plain(canvas, line, at, dot, ink)


## Sets up a screen that is [param dots] big pixels large, and the picture that shows it blown up. Plain
## letters need more detail than that, while everything else stays as chunky as before.
static func fit_screen(screen: SubViewport, picture: TextureRect, dots: Vector2i) -> void:
	screen.size = dots * (SHARPNESS if Settings.plain_font else 1)
	screen.size_2d_override = dots if Settings.plain_font else Vector2i.ZERO
	screen.size_2d_override_stretch = Settings.plain_font
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(dots)


## Gives a style with a font of its own the plain one, or takes it back.
static func dress(look: LabelSettings) -> void:
	if not look.has_meta(OWN_FONT):
		look.set_meta(OWN_FONT, look.font)
	look.font = plain(true) if Settings.plain_font else look.get_meta(OWN_FONT)
