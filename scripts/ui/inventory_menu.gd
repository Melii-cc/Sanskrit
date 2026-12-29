class_name InventoryMenu
extends Control
## The menu on the Tab key: everything the player carries, in a list on the right. On the left is
## the chosen item, to be turned around with the mouse. Books and maps open on top of it.
## The game is paused behind it. hud.gd passes the input on.

signal closed
signal use_requested(item: ItemInfo)

enum Page { LIST, INSPECT, BOOK, MAP }


class Row:
	var item: ItemInfo  ## Null for headings.
	var text := ""
	var count := 1


const SLIDE_TIME := 0.3
const PANEL_WIDTH := 86.0
const MARGIN := 4.0
const ROW := 9.0
const LIST_TOP := 45.0  ## Below the description.
const FOOT := 13.0  ## Room for the hints at the bottom.
const INK := Color(0.88, 0.85, 0.74)
const DIM := Color(0.5, 0.48, 0.43)
const BACK := Color(0.02, 0.025, 0.03, 0.86)
const CONDITIONS: Array[String] = ["", "Hurt", "Badly hurt"]
const CURSOR := ["#....", "##...", "###..", "####.", "##...", "#.#.."]

var is_open := false
var page := Page.LIST

var _view: ModelView
var _rows: Array[Row] = []
var _chosen := -1  ## Index of a row.
var _coins := 0
var _health := 0
var _wears_hat := false
var _mask: ItemInfo  ## The one that is worn.
var _only_map := false  ## Opened with the map key, so there is nothing to go back to.
var _cursor := Vector2.ZERO
var _shown := 0.0  ## These run from 0 to 1.
var _aside := 0.0  ## How far the list has made room for an inspected item.
var _covered := 0.0  ## By a book or map.
var _scroll := 0.0
var _bar := 0.0  ## Height of the highlight in the list.
var _refusal := 0.0
var _time := 0.0

@onready var _model: TextureRect = $Model
@onready var _book: BookView = $Book
@onready var _map: MapView = $Map
@onready var _pointer: Control = $Pointer


func _ready() -> void:
	visible = false
	_book.closed.connect(_return_to_list)
	_map.closed.connect(_return_to_list)
	_pointer.draw.connect(_draw_pointer)


func use_view(view: ModelView) -> void:
	_view = view
	_model.texture = view.get_texture()


# --- Opening and closing -----------------------------------------------------

func open(items: Array[ItemInfo], coins: int, health: int, choose: ItemInfo = null, wears_hat := false,
		mask: ItemInfo = null) -> void:
	_mask = mask
	_wears_hat = wears_hat
	_coins = coins
	_health = health
	_only_map = false
	_fill(items)
	_chosen = -1
	page = Page.LIST
	is_open = true
	visible = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_cursor = size * 0.5
	_covered = 0.0
	_aside = 0.0
	var start := -1
	for i in _rows.size():
		if _rows[i].item and (start < 0 or _rows[i].item == choose):
			start = i
	if start >= 0:
		_choose(start, false)
		_bar = start * ROW
		_scroll = _wanted_scroll()
	else:
		_view.show_item(null)
	Sounds.play_flat(&"menu", 0.35, 1.2)


## Only shows a map, without the rest of the menu.
func open_map(item: ItemInfo) -> void:
	is_open = true
	visible = true
	_only_map = true
	_shown = 1.0
	_aside = 0.0
	_covered = 0.0
	_cursor = size * 0.5
	page = Page.MAP
	_map.open(item.picture)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_book.close()
	_map.close()
	Sounds.play_flat(&"menu", 0.35, 0.9)
	closed.emit()


func _hide_now() -> void:
	is_open = false
	visible = false
	_shown = 0.0
	_book.hide_now()
	_map.hide_now()
	_view.show_item(null)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _return_to_list() -> void:
	page = Page.LIST
	if _only_map:
		close()


## Sorts everything into groups with a heading. Several of the same share a row.
func _fill(items: Array[ItemInfo]) -> void:
	_rows.clear()
	for kind: int in ItemInfo.HEADINGS.size():
		var first := _rows.size()
		for item in items:
			if item.kind != kind:
				continue
			if _rows.size() == first:
				var heading := Row.new()
				heading.text = ItemInfo.HEADINGS[kind]
				_rows.append(heading)
			var same := _rows.filter(func(row: Row) -> bool: return row.item == item)
			if same.is_empty():
				var row := Row.new()
				row.item = item
				row.text = item.name
				_rows.append(row)
			else:
				same[0].count += 1


func chosen_item() -> ItemInfo:
	return _rows[_chosen].item if _chosen >= 0 else null


# --- Input -------------------------------------------------------------------

## [param cursor] and [param motion] are in big pixels.
func handle(event: InputEvent, cursor := Vector2.ZERO, motion := Vector2.ZERO) -> void:
	if not is_open:
		return
	if event is InputEventMouse:
		_cursor = cursor
	if event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel"):
		if page == Page.LIST or _only_map:
			close()
		else:
			_go_back()
		return
	if event.is_action_pressed("map") and page != Page.BOOK:
		_press_map()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if page == Page.LIST:
			close()
		else:
			_go_back()
		return
	match page:
		Page.LIST:
			_handle_list(event)
		Page.INSPECT:
			_handle_inspecting(event, motion)
		Page.BOOK:
			_handle_book(event)
		Page.MAP:
			_handle_map(event, motion)


func _go_back() -> void:
	match page:
		Page.INSPECT:
			page = Page.LIST
			_view.reset()
			Sounds.play_flat(&"menu", 0.35, 1.3)
		Page.BOOK:
			_book.close()
		Page.MAP:
			_leave_map()


func _leave_map() -> void:
	if _only_map:
		close()
	else:
		_map.close()


func _press_map() -> void:
	if page == Page.MAP:
		_leave_map()
		return
	for i in _rows.size():
		if _rows[i].item and _rows[i].item.is_map():
			_choose(i, false)
			_primary()
			return


## -1 or 1 for the wheel, and for the keys given. 0 for anything else.
func _step_of(event: InputEvent, back: Array[StringName], on: Array[StringName]) -> int:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			return -1
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return 1
	for action in back:
		if event.is_action_pressed(action):
			return -1
	for action in on:
		if event.is_action_pressed(action):
			return 1
	return 0


func _is_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


func _handle_list(event: InputEvent) -> void:
	var step := _step_of(event, [&"move_forward", &"ui_up"], [&"move_back", &"ui_down"])
	if step != 0:
		_move_choice(step)
	elif event is InputEventMouseMotion:
		var row := _row_at(_cursor)
		if row >= 0 and row != _chosen:
			_choose(row)
	elif event.is_action_pressed("interact"):
		_primary()
	elif event.is_action_pressed("flashlight"):
		_inspect()
	elif _is_click(event):
		if _row_at(_cursor) >= 0:
			_primary()
		elif _cursor.x < _panel().position.x:
			_inspect()
			_view.is_held = page == Page.INSPECT


func _handle_inspecting(event: InputEvent, motion: Vector2) -> void:
	if event is InputEventMouseMotion:
		if _view.is_held:
			_view.spin(motion)
	elif event.is_action_pressed("interact"):
		_go_back()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_view.is_held = event.pressed
		else:
			var step := _step_of(event, [], [])
			_view.zoom = clampf(_view.zoom - step * 0.2, 0.7, 2.6)


func _handle_book(event: InputEvent) -> void:
	var step := _step_of(event, [&"move_left", &"ui_left"], [&"move_right", &"ui_right"])
	if step != 0:
		_book.turn(step)
	elif _is_click(event):
		_book.turn(1 if _cursor.x > size.x * 0.5 else -1)
	elif event.is_action_pressed("interact"):
		_book.close()


func _handle_map(event: InputEvent, motion: Vector2) -> void:
	var step := _step_of(event, [], [])
	if step != 0:
		_map.zoom_by(-step, _cursor)
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_map.drag(motion)
	elif event.is_action_pressed("interact"):
		_leave_map()


func _move_choice(step: int) -> void:
	var row := _chosen + step
	while row >= 0 and row < _rows.size():
		if _rows[row].item:
			_choose(row)
			return
		row += step


func _choose(row: int, with_sound := true) -> void:
	if row == _chosen:
		return
	_chosen = row
	_refusal = 0.0
	_view.show_item(_rows[row].item)
	if with_sound:
		Sounds.play_flat(&"ui_click", 0.4, 1.4)


## What the chosen item is there for.
func _primary() -> void:
	var item := chosen_item()
	if not item:
		return
	if item.treatment != ItemInfo.Treatment.NONE:
		if _health == 0:
			_refusal = 1.0
			Sounds.play_flat(&"ui_click", 0.4, 0.6)
			return
		close()
		use_requested.emit(item)
	elif item.is_hat or item.mask > 0:
		close()
		use_requested.emit(item)
	elif item.is_book():
		page = Page.BOOK
		_book.open(item.name, item.pages)
	elif item.is_map():
		page = Page.MAP
		_map.open(item.picture)
	else:
		_inspect()


func _inspect() -> void:
	if chosen_item():
		page = Page.INSPECT
		Sounds.play_flat(&"menu", 0.35, 1.4)


# --- Layout and movement -----------------------------------------------------

func _panel() -> Rect2:
	var out := (1.0 - ease(_shown, 0.3)) + smoothstep(0.0, 1.0, _aside)
	return Rect2(roundf(size.x - PANEL_WIDTH - MARGIN + out * (PANEL_WIDTH + 12.0)), MARGIN,
			PANEL_WIDTH, size.y - MARGIN - FOOT)


func _list_area() -> Rect2:
	var panel := _panel()
	return Rect2(panel.position + Vector2(0, LIST_TOP), panel.size - Vector2(0, LIST_TOP + 2.0))


func _row_at(point: Vector2) -> int:
	var area := _list_area()
	if not area.has_point(point):
		return -1
	var row := floori((point.y - area.position.y + _scroll) / ROW)
	return row if row < _rows.size() and _rows[row].item else -1


func _wanted_scroll() -> float:
	var height := _list_area().size.y
	var most := maxf(_rows.size() * ROW - height, 0.0)
	return clampf(_chosen * ROW - (height - ROW) * 0.5, 0.0, most)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_shown = move_toward(_shown, 1.0 if is_open else 0.0, delta / SLIDE_TIME)
	_aside = move_toward(_aside, 0.0 if page == Page.LIST else 1.0, delta / SLIDE_TIME)
	_covered = move_toward(_covered, 1.0 if page in [Page.BOOK, Page.MAP] and is_open else 0.0, delta / SLIDE_TIME)
	_refusal = maxf(_refusal - delta, 0.0)
	var speed := minf(delta * 16.0, 1.0)
	_bar = lerpf(_bar, maxf(_chosen, 0) * ROW, speed)
	# The wheel and keys pull the list along. Under the mouse it has to hold still.
	if not _list_area().has_point(_cursor) or _is_outside(_chosen):
		_scroll = lerpf(_scroll, _wanted_scroll(), speed)
	_view.shift = (PANEL_WIDTH + MARGIN) * 0.5 if page == Page.LIST else 0.0
	_model.modulate.a = ease(_shown, 0.5) * (1.0 - _covered)
	_model.visible = not _only_map
	_pointer.queue_redraw()
	queue_redraw()
	if not is_open and _shown == 0.0 and not _book.visible and not _map.visible:
		_hide_now()


func _is_outside(row: int) -> bool:
	var y := row * ROW - _scroll
	return y < -1.0 or y + ROW > _list_area().size.y + 1.0


# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	var shown := ease(_shown, 0.4)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.02, 0.3 * shown))
	if _only_map:
		_draw_hints(["[M] Close"] as Array[String], ["Wheel zoom"] as Array[String], shown)
		return
	_draw_lines_behind(shown)
	_draw_panel()
	if page != Page.MAP:
		_draw_money()
	match page:
		Page.LIST:
			_draw_hints(["[Tab] Close"] as Array[String], _list_hints(), shown)
		Page.INSPECT:
			_draw_hints(["[Tab] Back"] as Array[String], ["Drag to turn", "Wheel zoom"] as Array[String], shown)
		Page.BOOK:
			_draw_hints(["[E] Close"] as Array[String], ["[A] [D] Turn page"] as Array[String], shown)
		Page.MAP:
			_draw_hints(["[E] Close"] as Array[String], ["Drag", "Wheel zoom"] as Array[String], shown)


func _list_hints() -> Array[String]:
	var item := chosen_item()
	if not item:
		return []
	if item.treatment != ItemInfo.Treatment.NONE:
		return ["You are fine" if _refusal > 0.0 else "[E] Use", "[F] Look"]
	if item.is_hat:
		return ["[E] Take off" if _wears_hat else "[E] Put on", "[F] Look"]
	if item.mask > 0:
		return ["[E] Take off" if item == _mask else "[E] Put on", "[F] Look"]
	if item.is_book():
		return ["[E] Read", "[F] Look"]
	if item.is_map():
		return ["[E] Open", "[F] Look"]
	return ["[E] Look"]


func _draw_hints(left: Array[String], right: Array[String], shown: float) -> void:
	var y := size.y - 8.0 + roundf((1.0 - shown) * 12.0)
	var x := MARGIN + 1.0
	for text in left:
		PixelText.draw_line_at(self, text, Vector2(x, y), DIM.lightened(0.2))
	x = size.x - MARGIN
	for i in right.size():
		var text := right[-1 - i]
		x -= PixelText.line_width(text)
		var color := Palette.warning.lightened(0.2) if text == "You are fine" else (Palette.highlight if text.begins_with("[") else DIM.lightened(0.2))
		var shake := roundf(sin(_time * 60.0) * _refusal * 1.6) if text == "You are fine" else 0.0
		PixelText.draw_line_at(self, text, Vector2(x + shake, y), color)
		x -= 7.0


## Thin lines that cross at the item, as on a chart.
func _draw_lines_behind(shown: float) -> void:
	var middle := Vector2(size.x * 0.5 - lerpf((PANEL_WIDTH + MARGIN) * 0.5, 0.0, _aside), size.y * 0.5).round()
	var color := Color(0.6, 0.75, 0.7, 0.16 * (1.0 - _covered))
	draw_rect(Rect2(middle.x, middle.y - size.y * shown, 1, size.y * 2.0 * shown), color)
	draw_rect(Rect2(middle.x - size.x * shown, middle.y, size.x * 2.0 * shown, 1), color)
	var reach := roundf(lerpf(60.0, 38.0, shown))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := middle + corner * reach
		var bright := Color(color, color.a * 3.0)
		draw_rect(Rect2(at - Vector2(5 if corner.x > 0 else 0, 0), Vector2(6, 1)), bright)
		draw_rect(Rect2(at - Vector2(0, 5 if corner.y > 0 else 0), Vector2(1, 6)), bright)


func _draw_money() -> void:
	var x := MARGIN + 1.0 - roundf((1.0 - ease(_shown, 0.3)) * 50.0)
	PickupList.draw_coin(self, Vector2(x, MARGIN + 1.0))
	PixelText.draw_line_at(self, str(_coins), Vector2(x + 10.0, MARGIN + 2.0), INK)
	if _health > 0:
		PixelText.draw_line_at(self, CONDITIONS[_health], Vector2(x, MARGIN + 13.0),
				Palette.warning.lightened(0.15 + 0.15 * sin(_time * 5.0)))


func _draw_panel() -> void:
	var panel := _panel()
	if panel.position.x >= size.x:
		return
	draw_rect(panel, BACK)
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 1)), Color(INK, 0.5))
	var left := panel.position.x + 5.0
	var item := chosen_item()
	if not item:
		PixelText.draw_line_at(self, "Nothing yet", Vector2(left, panel.position.y + 6.0), DIM)
		return
	PixelText.draw_line_at(self, item.name, Vector2(left, panel.position.y + 5.0), Palette.highlight)
	var lines := DialogBox.wrap_text(item.description, panel.size.x - 9.0)
	for i in mini(lines.size(), 4):
		PixelText.draw_line_at(self, lines[i], Vector2(left, panel.position.y + 14.0 + i * 7.0), INK.darkened(0.25))
	draw_rect(Rect2(panel.position + Vector2(0, LIST_TOP - 2.0), Vector2(panel.size.x, 1)), Color(INK, 0.25))
	_draw_list()


func _draw_list() -> void:
	var area := _list_area()
	var bar := roundf(area.position.y - _scroll + _bar)
	var bar_top := maxf(bar, area.position.y)
	var bar_end := minf(bar + ROW, area.end.y)
	if bar_end > bar_top:
		draw_rect(Rect2(area.position.x, bar_top, area.size.x - 4.0, bar_end - bar_top), Color(INK, 0.17))
		draw_rect(Rect2(area.position.x, bar_top, 2.0, bar_end - bar_top), Palette.highlight)
	for i in _rows.size():
		var row := _rows[i]
		var y := roundf(area.position.y - _scroll + i * ROW)
		if y < area.position.y - 1.0 or y + ROW > area.end.y + 1.0:
			continue
		if not row.item:
			PixelText.draw_line_at(self, row.text, Vector2(area.position.x + 5.0, y + 2.0), DIM)
			var from := area.position.x + 7.0 + PixelText.line_width(row.text)
			draw_rect(Rect2(from, y + 4.0, area.end.x - 6.0 - from, 1), Color(DIM, 0.4))
			continue
		var color := INK if i == _chosen else INK.darkened(0.35)
		var nudge := 2.0 if i == _chosen else 0.0
		PixelText.draw_line_at(self, row.text, Vector2(area.position.x + 7.0 + nudge, y + 2.0), color)
		if row.count > 1:
			var count := "x%d" % row.count
			PixelText.draw_line_at(self, count, Vector2(area.end.x - 6.0 - PixelText.line_width(count), y + 2.0), Palette.highlight)
	var whole := _rows.size() * ROW
	draw_rect(Rect2(area.end.x - 3.0, area.position.y, 2.0, area.size.y), Color(INK, 0.1))
	var share := minf(area.size.y / whole, 1.0)
	draw_rect(Rect2(area.end.x - 3.0, roundf(area.position.y + area.size.y * _scroll / whole), 2.0,
			roundf(area.size.y * share)), Color(INK, 0.5))


func _draw_pointer() -> void:
	if is_open:
		draw_cursor(_pointer, _cursor)


static func draw_cursor(canvas: CanvasItem, at: Vector2) -> void:
	for shadow: int in [1, 0]:
		for y in CURSOR.size():
			for x in CURSOR[y].length():
				if CURSOR[y][x] == "#":
					canvas.draw_rect(Rect2(at.round() + Vector2(x + shadow, y + shadow), Vector2.ONE),
							Color(0, 0, 0, 0.7) if shadow else INK)
