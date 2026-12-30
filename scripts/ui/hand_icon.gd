class_name HandIcon
extends Control
## A pixel hand in the middle of the screen that keeps grasping at whatever can be used.
## It opens and closes: press the interact key.

enum Kind { NONE, USE }

## "#" is the outline, "o" is skin.
const OPEN := [
	"......##.......",
	"...###oo###....",
	"..#oo#oo#oo#...",
	"..#oo#oo#oo###.",
	"..#oo#oo#oo#oo#",
	"..#oo#oo#oo#oo#",
	"..#oo#oo#oo#oo#",
	"###oo#oo#oo#oo#",
	"#oo#oooooooooo#",
	"#ooooooooooooo#",
	".#oooooooooooo#",
	"..#ooooooooooo#",
	"..#oooooooooo#.",
	"...#oooooooo#..",
	"....#oooooo#...",
	"....########...",
]
const CLOSED := [
	"...............",
	"...............",
	"...............",
	"...............",
	"...............",
	"...##########..",
	"..#oo#oo#oo#o#.",
	"..#oo#oo#oo#oo#",
	".##oo#oo#oo#oo#",
	"#oo##########o#",
	"#oooooooo#oooo#",
	".#ooooooo#oooo#",
	"..#oooooooooo#.",
	"...#oooooooo#..",
	"....#oooooo#...",
	"....########...",
]
const PIXEL := 1.0
const FRAMES_PER_SECOND := 9.0
const OUTLINE := Color(0.05, 0.04, 0.04, 0.95)
const SKIN := Color(0.88, 0.85, 0.74, 0.95)

var kind := Kind.NONE:
	set(value):
		if value != kind:
			kind = value
			visible = kind != Kind.NONE
			_time = 0.0
			queue_redraw()

var _time := 0.0


func _ready() -> void:
	visible = false


func _process(delta: float) -> void:
	var before := floorf(_time * FRAMES_PER_SECOND)
	_time += delta
	if floorf(_time * FRAMES_PER_SECOND) != before:
		queue_redraw()


func _draw() -> void:
	var time := floorf(_time * FRAMES_PER_SECOND) / FRAMES_PER_SECOND
	var closed := fmod(time, 0.9) > 0.5
	var bob := Vector2(roundf(sin(time * 3.1)), roundf(sin(time * 5.3)))
	var corner := (size * 0.5 / PIXEL).floor() - Vector2(7, 8) + bob
	_draw_sprite(CLOSED if closed else OPEN, corner)


func _draw_sprite(rows: Array, corner: Vector2) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				draw_rect(Rect2((corner + Vector2(x, y)) * PIXEL, Vector2(PIXEL, PIXEL)),
						OUTLINE if row[x] == "#" else SKIN)
