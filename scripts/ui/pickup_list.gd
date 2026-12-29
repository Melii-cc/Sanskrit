class_name PickupList
extends Control
## Short messages in the bottom right corner about what was just picked up.

const LINE_HEIGHT := 10.0
const SLIDE_TIME := 0.18
const COIN_TIME := 2.5
const ITEM_TIME := 5.0
const FRAMES_PER_SECOND := 9.0
const INK := Color(0.88, 0.85, 0.74)
const HINT_TEXT := "[TAB] INSPECT"
## "#" is the outline, "o" silver and "w" where it shines.
const COIN := [
	"..###..",
	".#wwo#.",
	"#wo#oo#",
	"#wo#oo#",
	"#oo#oo#",
	".#ooo#.",
	"..###..",
]
const COIN_COLORS := {
	"#": Color(0.2, 0.21, 0.25), "o": Color(0.66, 0.69, 0.75), "w": Color(0.97, 0.98, 1.0),
}


class Entry:
	var text := ""
	var coins := 0
	var age := 0.0
	var life := ITEM_TIME


var lift := 0.0  ## Distance kept from the bottom.

var _entries: Array[Entry] = []
var _time := 0.0


## Coins picked up shortly after each other are added up.
func add_coins(amount: int) -> void:
	for entry in _entries:
		if entry.coins > 0 and entry.age < entry.life - SLIDE_TIME:
			entry.coins += amount
			entry.age = minf(entry.age, SLIDE_TIME)
			return
	var entry := Entry.new()
	entry.coins = amount
	entry.life = COIN_TIME
	_entries.append(entry)


## Something that can be looked at more closely.
func add_item(item_name: String) -> void:
	var entry := Entry.new()
	entry.text = item_name
	_entries.append(entry)


func _process(delta: float) -> void:
	if _entries.is_empty():
		return
	_time += delta
	for entry in _entries:
		entry.age += delta
	_entries = _entries.filter(func(entry: Entry) -> bool: return entry.age < entry.life)
	queue_redraw()


func _draw() -> void:
	var time := floorf(_time * FRAMES_PER_SECOND) / FRAMES_PER_SECOND
	for i in _entries.size():
		var entry := _entries[-1 - i]
		# Slides in from the side and out again.
		var tucked := 1.0 - clampf(minf(entry.age, entry.life - entry.age) / SLIDE_TIME, 0.0, 1.0)
		var bob := 0.0 if Settings.plain_font else roundf(sin(time * 4.0 + i) * 0.7)
		var y := size.y - lift - (i + 1) * LINE_HEIGHT + bob
		if entry.coins > 0:
			var text := "+%d" % entry.coins
			var width := PixelText.line_width(text) + 9.0
			var x := size.x - width + roundf(tucked * (width + 8.0))
			PixelText.draw_line_at(self, text, Vector2(x, y), INK)
			draw_coin(self, Vector2(x + width - 7.0, y - 1.0))
		else:
			var hint_left := PixelText.line_width(entry.text) + 8.0
			var width := hint_left + PixelText.line_width(HINT_TEXT)
			var x := size.x - width + roundf(tucked * (width + 8.0))
			PixelText.draw_line_at(self, entry.text, Vector2(x, y), INK)
			PixelText.draw_line_at(self, HINT_TEXT, Vector2(x + hint_left, y), Palette.highlight)


static func draw_coin(canvas: CanvasItem, corner: Vector2) -> void:
	for y in COIN.size():
		for x in COIN[y].length():
			if COIN[y][x] != ".":
				canvas.draw_rect(Rect2(corner + Vector2(x, y), Vector2.ONE), COIN_COLORS[COIN[y][x]])
