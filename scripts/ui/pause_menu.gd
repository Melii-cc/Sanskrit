class_name PauseMenu
extends Control
## The menu on the Esc key: resume, settings, main menu. It looks like the Tab menu and is drawn
## the same way. hud.gd passes the input on, with positions in big pixels. The main menu uses its
## settings, too.

signal closed
signal reset_requested
signal quit_requested

enum Page { MAIN, SETTINGS }
enum Kind { BUTTON, SWITCH, CHOICE, DROPDOWN, SLIDER, DEVICE }


class Row:
	var text := ""
	var kind := Kind.BUTTON
	var setting := &""  ## Its name in settings.gd, or what a button does.
	var choices: Array[String] = []

	func _init(row_text: String, row_kind: Kind, row_setting: StringName, row_choices: Array[String] = []) -> void:
		text = row_text
		kind = row_kind
		setting = row_setting
		choices = row_choices


const SLIDE_TIME := 0.25
const MAIN_WIDTH := 86.0
const SETTINGS_WIDTH := 180.0
const MARGIN := 4.0
const FOOT := 13.0  ## Room for the hints at the bottom.
const TAB_HEIGHT := 12.0
const ROW := 10.0
const CHOICE_ROW := 9.0
const DEVICE_WIDTH := 116.0  ## Names of sound devices are long,
const DEVICE_LIST_WIDTH := 172.0  ## and even longer in full.
const LIST_ROWS := 7  ## More choices than this have to be scrolled through.
const SLIDER_WIDTH := 58.0
const SLIDER_STEP := 0.05
const SURE_TIME := 4.0  ## Seconds to press again before a run is thrown away.
const INK := InventoryMenu.INK
const DIM := InventoryMenu.DIM
const BACK := InventoryMenu.BACK
const TABS: Array[String] = ["General", "Sound", "Advanced"]

var is_open := false
var page := Page.MAIN
var tab := 0
var row := 0
var save_path := ""  ## Shown under Advanced.

var _main: Array[Row] = [Row.new("Resume", Kind.BUTTON, &"resume"), Row.new("Settings", Kind.BUTTON, &"settings"),
		Row.new("Main menu", Kind.BUTTON, &"quit")]
var _tabs: Array = [
	[Row.new("Fullscreen", Kind.SWITCH, &"fullscreen"), Row.new("Graphic Content Filter", Kind.SWITCH, &"hide_blood"), Row.new("Shadows", Kind.SWITCH, &"shadows"),
		Row.new("Pixel filter", Kind.SWITCH, &"pixel_filter"),
		Row.new("Pixel filter strength", Kind.CHOICE, &"pixel_strength", ["Very low", "Low", "Normal", "High"] as Array[String]),
		Row.new("Colorblindness", Kind.DROPDOWN, &"vision",
				["Off", "Protanopia", "Deuteranopia", "Tritanopia", "Achromatopsia"] as Array[String]),
		Row.new("Dyslexia friendly font", Kind.SWITCH, &"plain_font")],
	[Row.new("General volume", Kind.SLIDER, &"volume"), Row.new("Music", Kind.SLIDER, &"music"),
		Row.new("Ambience", Kind.SLIDER, &"ambience"), Row.new("Sound effects", Kind.SLIDER, &"effects"),
		Row.new("Microphone", Kind.DEVICE, &"microphone"), Row.new("Output", Kind.DEVICE, &"speakers")],
	[Row.new("Reset run", Kind.BUTTON, &"reset"), Row.new("View file path of the saved run", Kind.BUTTON, &"path")],
]
var _folder := Row.new("Open its folder", Kind.BUTTON, &"folder")  ## Joins the last tab with the path.
var _only_settings := false  ## There is no run that could be resumed or reset.
var _shows_path := false
var _drop_open := false
var _drop_choice := 0
var _drop_from := 0  ## The first choice in the list that can be seen.
var _dragging := false
var _sure := 0.0
var _cursor := Vector2.ZERO
var _shown := 0.0  ## These run from 0 to 1.
var _wide := 0.0  ## How far the settings have taken over.
var _bar := 0.0
var _time := 0.0

@onready var _pointer: Control = $Pointer


func _ready() -> void:
	visible = false
	_pointer.draw.connect(func() -> void:
		if is_open and page == Page.MAIN:
			InventoryMenu.draw_cursor(_pointer, _cursor))


func open() -> void:
	is_open = true
	visible = true
	page = Page.MAIN
	row = 0
	_bar = 0.0
	_wide = 0.0
	_drop_open = false
	_dragging = false
	_shows_path = false
	_sure = 0.0
	_cursor = size * 0.5
	Sounds.play_flat(&"menu", 0.35, 1.1)


## For the main menu.
func open_settings() -> void:
	_only_settings = true
	open()
	page = Page.SETTINGS
	_wide = 1.0
	_show_tab(0)


func close() -> void:
	if is_open:
		is_open = false
		Sounds.play_flat(&"menu", 0.35, 0.9)
		closed.emit()


func rows() -> Array:
	if page == Page.MAIN:
		return _main
	if tab != 2:
		return _tabs[tab]
	return _tabs[tab].slice(1 if _only_settings else 0) + ([_folder] if _shows_path else [])


# --- Input -------------------------------------------------------------------

func handle(event: InputEvent, cursor := Vector2.ZERO) -> void:
	if event is InputEventMouse:
		_cursor = cursor
		if page == Page.SETTINGS:
			return  # Only keys work there.
	if event.is_action_pressed("ui_cancel") or _is_button(event, MOUSE_BUTTON_RIGHT):
		_go_back()
	elif page == Page.SETTINGS and _tab_step(event) != 0:
		_show_tab(posmod(tab + _tab_step(event), TABS.size()))
	elif event is InputEventMouseMotion:
		_hover()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = false
		if event.pressed:
			_click()
	elif event.is_action_pressed("interact") or event.is_action_pressed("flashlight") or event.is_action_pressed("jump") \
			or event.is_action_pressed("ui_accept"):
		_press()
	else:
		_step(event)


## Q and E go through the tabs of the settings.
func _tab_step(event: InputEvent) -> int:
	return int(event.is_action_pressed("interact") or event.is_action_pressed("inventory")) \
			- int(event.is_action_pressed("hide_item"))


func _is_button(event: InputEvent, button: MouseButton) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == button


func _step(event: InputEvent) -> void:
	var down := int(event.is_action_pressed("move_back", true) or event.is_action_pressed("ui_down", true)
			or _is_button(event, MOUSE_BUTTON_WHEEL_DOWN)) \
			- int(event.is_action_pressed("move_forward", true) or event.is_action_pressed("ui_up", true)
			or _is_button(event, MOUSE_BUTTON_WHEEL_UP))
	var across := int(event.is_action_pressed("move_right", true) or event.is_action_pressed("ui_right", true)) \
			- int(event.is_action_pressed("move_left", true) or event.is_action_pressed("ui_left", true))
	if down != 0:
		if _drop_open:
			_drop_choice = posmod(_drop_choice + down, _chosen().choices.size())
			_scroll_list()
			Sounds.play_flat(&"ui_click", 0.4, 1.4)
		else:
			_choose(posmod(row + down, rows().size()))
	elif across != 0 and not _drop_open:
		_shift_value(across)


func _go_back() -> void:
	if _drop_open:
		_drop_open = false
	elif page == Page.SETTINGS and not _only_settings:
		page = Page.MAIN
		row = 1
		Sounds.play_flat(&"menu", 0.35, 1.3)
	else:
		close()


func _hover() -> void:
	if _dragging:
		_drag_slider()
	elif _drop_open:
		var choice := _choice_at(_cursor)
		if choice >= 0 and choice != _drop_choice:
			_drop_choice = choice
			Sounds.play_flat(&"ui_click", 0.4, 1.4)
	else:
		var under := _row_at(_cursor)
		if under >= 0:
			_choose(under)


func _click() -> void:
	if _drop_open:
		var choice := _choice_at(_cursor)
		if choice >= 0:
			_drop_choice = choice
			_press()
		else:
			_drop_open = false
		return
	if page == Page.SETTINGS:
		for i in TABS.size():
			if _tab_rect(i).has_point(_cursor):
				_show_tab(i)
				return
	var under := _row_at(_cursor)
	if under < 0:
		return
	_choose(under)
	if _chosen().kind == Kind.SLIDER:
		_dragging = true
		_drag_slider()
	elif _chosen().kind == Kind.CHOICE:
		var left := _cursor.x < _value_rect(row).get_center().x and _value_rect(row).has_point(_cursor)
		_shift_value(-1 if left else 1)
	else:
		_press()


func _chosen() -> Row:
	return rows()[row]


func _choose(new_row: int) -> void:
	if new_row != row:
		row = new_row
		_sure = 0.0
		Sounds.play_flat(&"ui_click", 0.4, 1.4)


func _show_tab(new_tab: int) -> void:
	if new_tab != tab:
		Sounds.play_flat(&"menu", 0.35, 1.2)
	tab = new_tab
	row = 0
	_drop_open = false
	_sure = 0.0
	for each: Row in rows():
		if each.kind == Kind.DEVICE:
			each.choices = Settings.devices(each.setting)  # They come and go.


## Which of its choices a row stands on.
func _value_of(which: Row) -> int:
	if which.kind == Kind.DEVICE:
		return maxi(which.choices.find(Settings.device(which.setting)), 0)
	return int(Settings.get(which.setting))


func _choose_value(which: Row, index: int) -> void:
	_change(which, which.choices[index] if which.kind == Kind.DEVICE else index)


func _scroll_list() -> void:
	_drop_from = clampi(_drop_from, _drop_choice - LIST_ROWS + 1, _drop_choice)
	_drop_from = clampi(_drop_from, 0, maxi(_chosen().choices.size() - LIST_ROWS, 0))


## F, Space or a click on the chosen row.
func _press() -> void:
	var chosen := _chosen()
	match chosen.kind:
		Kind.BUTTON:
			_press_button(chosen.setting)
		Kind.SWITCH:
			_shift_value(1)
		Kind.CHOICE:
			_change(chosen, (int(Settings.get(chosen.setting)) + 1) % chosen.choices.size())
		Kind.DROPDOWN, Kind.DEVICE:
			if _drop_open:
				_choose_value(chosen, _drop_choice)
			else:
				_drop_choice = _value_of(chosen)
				_scroll_list()
				Sounds.play_flat(&"ui_click", 0.4)
			_drop_open = not _drop_open


func _press_button(action: StringName) -> void:
	Sounds.play_flat(&"ui_click", 0.5)
	match action:
		&"resume":
			close()
		&"settings":
			page = Page.SETTINGS
			_show_tab(0)
		&"quit":
			quit_requested.emit()
		&"path":
			_shows_path = not _shows_path
		&"folder":
			OS.shell_show_in_file_manager(ProjectSettings.globalize_path(RunSave.file_of(RunSave.slot)))
		&"reset":
			if _sure > 0.0:
				reset_requested.emit()
			else:
				_sure = SURE_TIME


func _shift_value(step: int) -> void:
	var chosen := _chosen()
	var value: Variant = Settings.get(chosen.setting)
	match chosen.kind:
		Kind.SWITCH:
			_change(chosen, not value)
		Kind.CHOICE, Kind.DROPDOWN, Kind.DEVICE:
			_choose_value(chosen, clampi(_value_of(chosen) + step, 0, chosen.choices.size() - 1))
		Kind.SLIDER:
			_change(chosen, clampf(snappedf(float(value) + step * SLIDER_STEP, SLIDER_STEP), 0.0, 1.0))


func _drag_slider() -> void:
	var rect := _slider_rect(row)
	var share := clampf((_cursor.x - rect.position.x) / rect.size.x, 0.0, 1.0)
	_change(_chosen(), snappedf(share, SLIDER_STEP))


func _change(which: Row, value: Variant) -> void:
	if value != Settings.get(which.setting):
		Settings.change(which.setting, value)
		Sounds.play_flat(&"ui_click", 0.5, 1.1)


# --- Layout ------------------------------------------------------------------

func _panel() -> Rect2:
	var out := roundf((1.0 - ease(_shown, 0.3)) * (MAIN_WIDTH + 12.0))
	var wide := smoothstep(0.0, 1.0, _wide)
	var width := roundf(lerpf(MAIN_WIDTH, minf(SETTINGS_WIDTH, size.x - MARGIN * 2.0), wide))
	var right := roundf(lerpf(size.x - MARGIN, (size.x + width) * 0.5, wide))
	return Rect2(right - width + out, MARGIN, width, size.y - MARGIN - FOOT)


func _tab_rect(index: int) -> Rect2:
	var panel := _panel()
	var width := floorf(panel.size.x / TABS.size())
	return Rect2(panel.position + Vector2(index * width, 1.0), Vector2(width, TAB_HEIGHT))


func _row_rect(index: int) -> Rect2:
	var panel := _panel()
	var top := panel.position.y + (TAB_HEIGHT + 6.0 if page == Page.SETTINGS else 24.0)
	return Rect2(panel.position.x, top + index * ROW, panel.size.x, ROW)


func _row_at(point: Vector2) -> int:
	for i in rows().size():
		if _row_rect(i).has_point(point):
			return i
	return -1


func _value_rect(index: int) -> Rect2:
	var rect := _row_rect(index)
	var width := DEVICE_WIDTH if rows()[index].kind == Kind.DEVICE else 70.0
	return Rect2(rect.end.x - 4.0 - width, rect.position.y, width, ROW)


func _slider_rect(index: int) -> Rect2:
	var rect := _row_rect(index)
	return Rect2(rect.end.x - 26.0 - SLIDER_WIDTH, rect.position.y + 3.0, SLIDER_WIDTH, 5.0)


## Opens upwards if there is no room below.
func _drop_rect() -> Rect2:
	var value := _value_rect(row)
	var height := mini(_chosen().choices.size(), LIST_ROWS) * CHOICE_ROW + 4.0
	var top := value.end.y
	if top + height > size.y - 2.0:
		top = maxf(value.position.y - height, 2.0)
	var width := DEVICE_LIST_WIDTH if _chosen().kind == Kind.DEVICE else value.size.x
	return Rect2(value.end.x - width, top, width, height)


func _choice_at(point: Vector2) -> int:
	var rect := _drop_rect().grow(-2.0)
	return clampi(floori((point.y - rect.position.y) / CHOICE_ROW) + _drop_from, 0, _chosen().choices.size() - 1) \
			if rect.has_point(point) else -1


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_shown = move_toward(_shown, 1.0 if is_open else 0.0, delta / SLIDE_TIME)
	_wide = move_toward(_wide, 1.0 if page == Page.SETTINGS else 0.0, delta / SLIDE_TIME)
	_bar = lerpf(_bar, row * ROW, minf(delta * 18.0, 1.0))
	_sure = maxf(_sure - delta, 0.0)
	if not is_open and _shown == 0.0:
		visible = false
	_pointer.queue_redraw()
	queue_redraw()


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	var panel := _panel()
	draw_rect(panel, BACK)
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 1)), Color(INK, 0.5))
	_draw_hints()
	if _wide > 0.0 and _wide < 1.0:
		return  # Nothing fits while the panel changes its size.
	if page == Page.SETTINGS:
		_draw_tabs(panel)
	else:
		PixelText.draw_line_at(self, "Paused", panel.position + Vector2(6, 7), Palette.highlight)
	var first := _row_rect(0)
	draw_rect(Rect2(first.position + Vector2(0, roundf(_bar)), first.size), Color(INK, 0.15))
	draw_rect(Rect2(first.position + Vector2(0, roundf(_bar)), Vector2(2, ROW)), Palette.highlight)
	for i in rows().size():
		_draw_row(i)
	if page == Page.SETTINGS and tab == 2 and _shows_path:
		_draw_path(panel)
	if _drop_open:
		_draw_drop()


func _draw_tabs(panel: Rect2) -> void:
	for i in TABS.size():
		var rect := _tab_rect(i)
		var chosen := i == tab
		if chosen:
			draw_rect(rect, Color(INK, 0.16))
			draw_rect(Rect2(rect.position + Vector2(0, TAB_HEIGHT - 1.0), Vector2(rect.size.x, 1)), Palette.highlight)
		var left := roundf(rect.get_center().x - PixelText.line_width(TABS[i]) * 0.5)
		PixelText.draw_line_at(self, TABS[i], Vector2(left, rect.position.y + 3.0),
				Palette.highlight if chosen else DIM.lightened(0.15))
	draw_rect(Rect2(panel.position + Vector2(0, TAB_HEIGHT + 1.0), Vector2(panel.size.x, 1)), Color(INK, 0.25))


func _draw_row(index: int) -> void:
	var which: Row = rows()[index]
	var rect := _row_rect(index)
	var chosen := index == row
	var color := INK if chosen else INK.darkened(0.3)
	var y := rect.position.y + 3.0
	var text := which.text
	if which.setting == &"reset" and _sure > 0.0:
		text = "Sure? Press again to lose everything"
		color = Palette.warning.lightened(0.15 + 0.15 * sin(_time * 9.0))
	elif which.setting == &"path" and _shows_path:
		text = "Hide file path of the saved run"
	PixelText.draw_line_at(self, text, Vector2(rect.position.x + (8.0 if chosen else 6.0), y), color)
	var right := rect.end.x - 6.0
	match which.kind:
		Kind.SWITCH:
			var is_on: bool = Settings.get(which.setting)
			var word := "On" if is_on else "Off"
			PixelText.draw_line_at(self, word, Vector2(right - 14.0 - PixelText.line_width(word) - 3.0, y), color)
			var box := Rect2(right - 14.0, y - 1.0, 14.0, 7.0)
			draw_rect(box, INK.darkened(0.2) if is_on else DIM)
			draw_rect(box.grow(-1.0), Palette.highlight.darkened(0.45) if is_on else Color(0.05, 0.05, 0.05))
			draw_rect(Rect2(box.position + Vector2(8.0 if is_on else 1.0, 1.0), Vector2(5, 5)), INK if is_on else DIM)
		Kind.CHOICE, Kind.DROPDOWN, Kind.DEVICE:
			var value := _value_of(which)
			var area := _value_rect(index)
			var word := _shorten(which.choices[value], area.size.x - 24.0)
			PixelText.draw_line_at(self, word, Vector2(roundf(area.get_center().x - PixelText.line_width(word) * 0.5), y),
					Palette.highlight if chosen else color)
			if which.kind == Kind.CHOICE:
				PixelText.draw_line_at(self, "<", Vector2(area.position.x + 4.0, y), Color(color, 1.0 if value > 0 else 0.25))
				PixelText.draw_line_at(self, ">", Vector2(area.end.x - 8.0, y),
						Color(color, 1.0 if value < which.choices.size() - 1 else 0.25))
			else:
				for i in 3:
					draw_rect(Rect2(area.end.x - 9.0 + i, y + 1.0 + i, 5 - i * 2, 1), color)
		Kind.SLIDER:
			var share: float = Settings.get(which.setting)
			var track := _slider_rect(index)
			draw_rect(Rect2(track.position + Vector2(0, 2), Vector2(track.size.x, 1)), DIM)
			draw_rect(Rect2(track.position + Vector2(0, 2), Vector2(roundf(track.size.x * share), 1)), Palette.highlight)
			draw_rect(Rect2(track.position + Vector2(roundf(track.size.x * share) - 1.0, 0), Vector2(3, 5)), INK if chosen else color)
			var word := "%d%%" % roundi(share * 100.0)
			PixelText.draw_line_at(self, word, Vector2(right - PixelText.line_width(word) + 1.0, y), color)


func _draw_drop() -> void:
	var rect := _drop_rect()
	draw_rect(rect, INK)
	draw_rect(rect.grow(-1.0), Color(0.03, 0.03, 0.035))
	var choices := _chosen().choices
	for i in range(_drop_from, mini(_drop_from + LIST_ROWS, choices.size())):
		var y := rect.position.y + 2.0 + (i - _drop_from) * CHOICE_ROW
		if i == _drop_choice:
			draw_rect(Rect2(rect.position.x + 1.0, y, rect.size.x - 2.0, CHOICE_ROW), Color(INK, 0.17))
		PixelText.draw_line_at(self, _shorten(choices[i], rect.size.x - 14.0), Vector2(rect.position.x + 5.0, y + 2.0),
				Palette.highlight if i == _drop_choice else INK.darkened(0.25))
	# Small arrows where the list goes on.
	for i in 3:
		if _drop_from > 0:
			draw_rect(Rect2(rect.end.x - 8.0 + i, rect.position.y + 5.0 - i, 5 - i * 2, 1), INK)
		if _drop_from + LIST_ROWS < choices.size():
			draw_rect(Rect2(rect.end.x - 8.0 + i, rect.end.y - 6.0 + i, 5 - i * 2, 1), INK)


## Cuts off what does not fit into [param width] dots.
static func _shorten(text: String, width: float) -> String:
	if PixelText.line_width(text) <= width:
		return text
	while text and PixelText.line_width(text + "..") > width:
		text = text.left(-1)
	return text.strip_edges() + ".."


## Breaks the path after its backslashes, so that every line can be read.
func _draw_path(panel: Rect2) -> void:
	var y := _row_rect(rows().size()).position.y + 4.0
	var line := ""
	for part in save_path.split("\\"):
		var piece := part if part == save_path.get_slice("\\", save_path.get_slice_count("\\") - 1) else part + "\\"
		if line and PixelText.line_width(line + piece) > panel.size.x - 12.0:
			PixelText.draw_line_at(self, line, Vector2(panel.position.x + 6.0, y), Palette.highlight)
			y += 8.0
			line = ""
		line += piece
	PixelText.draw_line_at(self, line, Vector2(panel.position.x + 6.0, y), Palette.highlight)


func _draw_hints() -> void:
	var y := size.y - 8.0 + roundf((1.0 - ease(_shown, 0.4)) * 12.0)
	PixelText.draw_line_at(self, "[Esc] Back" if page == Page.SETTINGS else "[Esc] Resume",
			Vector2(MARGIN + 1.0, y), DIM.lightened(0.2))
	var right := "[E] Choose"
	if page == Page.SETTINGS:
		right = "[Q][E] Tab [A][D] Change [F] OK"
	PixelText.draw_line_at(self, right, Vector2(size.x - MARGIN - PixelText.line_width(right), y), Palette.highlight)
