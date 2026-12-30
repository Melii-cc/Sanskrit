class_name AchievementPopup
extends CanvasLayer
## Slides up in the bottom right corner when something has been achieved, on top of everything else and
## without a sound. Several at once wait for each other.

const SIZE := Vector2(320.0, 88.0)
const PICTURE := 64.0
const MARGIN := 12.0
const SLIDE_TIME := 0.4
const SHOW_TIME := 5.0
const BACKGROUND := Color(0.075, 0.085, 0.105, 0.97)
const EDGE := Color(0.2, 0.22, 0.27)
const INK := Color(0.95, 0.95, 0.93)
const FAINT := Color(0.95, 0.95, 0.93, 0.55)

var _waiting: Array[Dictionary] = []
var _panel := Panel.new()
var _picture := TextureRect.new()
var _name := Label.new()


func _ready() -> void:
	layer = 110  # Above the loading screen.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box := StyleBoxFlat.new()
	box.bg_color = BACKGROUND
	box.border_color = EDGE
	box.set_border_width_all(1)
	_panel.add_theme_stylebox_override(&"panel", box)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_place(_picture, Vector2(MARGIN, MARGIN), Vector2(PICTURE, PICTURE))
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var left := PICTURE + MARGIN * 2.0
	var heading := Label.new()
	heading.text = "Achievement unlocked"
	_write(heading, 13, FAINT, 400)
	_place(heading, Vector2(left, 20.0), Vector2(SIZE.x - left - MARGIN, 18.0))
	_write(_name, 20, INK, 700)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(_name, Vector2(left, 39.0), Vector2(SIZE.x - left - MARGIN, 28.0))


func announce(title: String, picture: Texture2D) -> void:
	_waiting.append({"title": title, "picture": picture})
	if not _panel.visible:
		_show_next()


func _show_next() -> void:
	_panel.visible = not _waiting.is_empty()
	if _waiting.is_empty():
		return
	var next: Dictionary = _waiting.pop_front()
	_name.text = next.title
	_picture.texture = next.picture
	_rise(0.0)
	var slide := create_tween().set_trans(Tween.TRANS_CUBIC)
	slide.tween_method(_rise, 0.0, 1.0, SLIDE_TIME).set_ease(Tween.EASE_OUT)
	slide.tween_interval(SHOW_TIME)
	slide.tween_method(_rise, 1.0, 0.0, SLIDE_TIME).set_ease(Tween.EASE_IN)
	slide.tween_callback(_show_next)


## From below the screen at 0 to all of it at 1.
func _rise(share: float) -> void:
	var screen := _panel.get_viewport_rect().size
	_panel.size = SIZE
	_panel.position = Vector2(screen.x - SIZE.x, screen.y - SIZE.y * share)


func _write(label: Label, size: int, color: Color, weight: int) -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial", "Helvetica", "Liberation Sans", "sans-serif"])
	font.font_weight = weight
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _place(control: Control, at: Vector2, extent: Vector2) -> void:
	control.position = at
	control.size = extent
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(control)
