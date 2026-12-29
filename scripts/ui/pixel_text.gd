class_name PixelText
extends Control
## Very chunky text that never sits still. Lines are stacked in the bottom right corner.

## Each glyph is 3 pixels wide and 5 tall: one digit per row, whose three bits are the pixels.
const GLYPHS := {
	"A": "25755", "B": "65656", "C": "34443", "D": "65556", "E": "74647", "F": "74644",
	"G": "34553", "H": "55755", "I": "72227", "J": "11152", "K": "55655", "L": "44447",
	"M": "57755", "N": "65555", "O": "25552", "P": "65644", "Q": "25563", "R": "65655",
	"S": "34216", "T": "72222", "U": "55557", "V": "55552", "W": "55775", "X": "55255",
	"Y": "55222", "Z": "71247", "0": "75557", "1": "26227", "2": "71747", "3": "71717",
	"4": "55711", "5": "74717", "6": "74757", "7": "71122", "8": "75757", "9": "75717",
	"/": "11244", "-": "00700", ".": "00002", "[": "64446", "]": "31113",
}
const FRAMES_PER_SECOND := 9.0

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
	var lines := text.to_upper().split("\n", false)
	for i in lines.size():
		var from_bottom := lines.size() - i
		_draw_line(lines[i], size.y - lift - from_bottom * 9.0 * pixel)


func _draw_line(line: String, y: float) -> void:
	var time := floorf(_time * FRAMES_PER_SECOND) / FRAMES_PER_SECOND
	var x := size.x - line.length() * 4.0 * pixel
	if centered:
		x = floorf(x * 0.5)
	for i in line.length():
		# Every letter bobs by whole pixels, slightly after the one before it.
		var bob := roundf(sin(time * 5.0 + i * 0.8) * 0.9)
		_draw_glyph(line[i], Vector2(x + i * 4.0 * pixel, y + bob * pixel))


func _draw_glyph(character: String, at: Vector2) -> void:
	var rows: String = GLYPHS.get(character, "00000")
	for shadow: bool in [true, false]:
		for row in 5:
			var bits := rows[row].to_int()
			for column in 3:
				if bits & (4 >> column):
					var spot := at + Vector2(column, row) * pixel
					if shadow:
						draw_rect(Rect2(spot + Vector2(pixel, pixel), Vector2(pixel, pixel)),
								Color(0.0, 0.0, 0.0, 0.8))
					else:
						draw_rect(Rect2(spot, Vector2(pixel, pixel)), color)
