class_name MicBar
extends Control
## How loud the real microphone is, while hiding in a locker: a tall outline on the right edge of the
## screen that fills up from the bottom. It turns red once the noise is heard in the game.

const INK := Color(1.0, 0.98, 0.9)
const MARGIN := 6.0  ## Distance from the edges of the screen.
const WIDTH := 0.028  ## As a share of the screen's width.
const LEAST := 2.0  ## Something always shows at the bottom.
const MICROPHONE := [
	"..###..",
	"..###..",
	"..###..",
	"#.###.#",
	"#.###.#",
	".#...#.",
	"..###..",
	"...#...",
	"..###..",
]
const ICON_GAP := 3.0

var breathing: Breathing

var _drawn := -1.0


func _process(_delta: float) -> void:
	visible = breathing != null and breathing.active and breathing.microphone.is_heard
	if visible and _fill() != _drawn:
		queue_redraw()


## How much of the right edge has to be kept free for the bar, and with it for the icon next to its foot.
func room(with_icon: bool) -> float:
	if not visible:
		return 0.0
	return _bar().size.x + MARGIN - 1.0 + ((MICROPHONE[0] as String).length() + ICON_GAP if with_icon else 0.0)


func _bar() -> Rect2:
	var width := clampf(roundf(size.x * WIDTH), 5.0, 13.0)
	return Rect2(roundf(size.x) - MARGIN - width, MARGIN, width, roundf(size.y) - MARGIN * 2.0)


## Height of the level, in dots.
func _fill() -> float:
	return maxf(roundf(breathing.microphone.level * (_bar().size.y - 2.0)), LEAST)


func _draw() -> void:
	if not breathing:
		return
	var bar := _bar()
	_drawn = _fill()
	for side: Rect2 in [Rect2(bar.position, Vector2(bar.size.x, 1.0)),
			Rect2(bar.position.x, bar.end.y - 1.0, bar.size.x, 1.0),
			Rect2(bar.position.x, bar.position.y + 1.0, 1.0, bar.size.y - 2.0),
			Rect2(bar.end.x - 1.0, bar.position.y + 1.0, 1.0, bar.size.y - 2.0)]:
		draw_rect(side, INK)
	draw_rect(Rect2(bar.position.x + 1.0, bar.end.y - 1.0 - _drawn, bar.size.x - 2.0, _drawn),
			Palette.warning if breathing.microphone.level > Breathing.MIC_LIMIT else INK)
	var corner := Vector2(bar.position.x - ICON_GAP - (MICROPHONE[0] as String).length(), bar.end.y - MICROPHONE.size())
	for y in MICROPHONE.size():
		var row: String = MICROPHONE[y]
		for x in row.length():
			if row[x] == "#":
				draw_rect(Rect2(corner + Vector2(x, y), Vector2.ONE), INK)
