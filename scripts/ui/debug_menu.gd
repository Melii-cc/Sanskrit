class_name DebugMenu
extends CanvasLayer
## Development tools, only in debug builds. The key left of 1 shows the enemy's map and frees
## the mouse: clicking a tile sets it to 0%. With Shift, that key makes him ignore the player.

const BIGGEST_BLOCK := 50.0
const CORNER := Vector2(16, 40)
const GAP := 24.0  ## Between the maps of two floors.
const BELOW := 100.0  ## Room for the text under the maps.
const WALL_CELL := 0.25  ## Metres. How finely walls are drawn on the map,
const WALL_SAMPLES := 7000.0  ## unless that takes more samples than this for one floor.
const SIGHT_RAYS := 28
const LOW := Color(0.85, 0.12, 0.1)
const MIDDLE := Color(0.9, 0.8, 0.15)
const HIGH := Color(0.15, 0.7, 0.2)
const UNREACHABLE := Color(0.25, 0.25, 0.28)
const ENEMY := Color(0.8, 0.0, 0.9)

var _stalker: Stalker
var _grid: PatrolGrid
var _player: Player
var _walkable: Walkable

var _block := BIGGEST_BLOCK  ## Size of a tile on the screen.
var _floors: Array[Rect2i] = []  ## The columns and rows that each floor uses,
var _corners: Array[Vector2] = []  ## and where its map is on the screen.
var _walls: Array[ImageTexture] = []

@onready var _map: Control = $Map
@onready var _notice: Label = $Notice


func _ready() -> void:
	_map.visible = false
	_notice.visible = false
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_click)
	if not OS.is_debug_build():
		queue_free()
		return
	await get_tree().physics_frame
	_stalker = get_tree().get_first_node_in_group(&"stalker")
	_grid = get_tree().get_first_node_in_group(&"patrol_grid")
	_player = get_tree().get_first_node_in_group(&"player")
	_walkable = get_tree().get_first_node_in_group(&"walkable")
	if _walkable:
		_walkable.changed.connect(func() -> void: _walls.clear())


func _unhandled_key_input(event: InputEvent) -> void:
	# By position, so it works on every keyboard layout: ` on US keyboards, ^ on German ones.
	if not event.pressed or event.echo or event.physical_keycode != KEY_QUOTELEFT or not _stalker:
		return
	if event.shift_pressed:
		_stalker.ignores_player = not _stalker.ignores_player
		_notice.visible = _stalker.ignores_player
	else:
		_show_map(not _map.visible)
	get_viewport().set_input_as_handled()


func _show_map(shown: bool) -> void:
	_map.visible = shown
	_player.is_using_menu = shown
	# While shown, the map takes all clicks, so none of them reach the game.
	_map.mouse_filter = Control.MOUSE_FILTER_STOP if shown else Control.MOUSE_FILTER_IGNORE
	if _player.state != Player.State.DEAD:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if shown else _player.mouse_mode()


func _process(_delta: float) -> void:
	if not _map.visible:
		return
	if _player.state == Player.State.DEAD:
		_show_map(false)  # The respawn button needs the mouse.
	_map.queue_redraw()


func _click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _grid.places.size():
			if _grid.reachable[i] and _tile_rect(i).has_point(event.position):
				_grid.forget(i)
				_stalker.reconsider()
				return


## Red at 0, yellow at 50, green at 100.
static func color_for(percent: float) -> Color:
	if percent < 50.0:
		return LOW.lerp(MIDDLE, percent / 50.0)
	return MIDDLE.lerp(HIGH, (percent - 50.0) / 50.0)


# --- Layout ------------------------------------------------------------------

## Puts the floors next to each other, as large as the screen allows.
func _arrange() -> void:
	_floors.clear()
	_corners.clear()
	for level in _grid.floors.size():
		_floors.append(Rect2i())
	for place in _grid.places:
		var level := PatrolGrid.floor_of(place)
		var at := Rect2i(place.x, place.z, 1, 1)
		_floors[level] = _floors[level].merge(at) if _floors[level].has_area() else at
	var across := 0
	var down := 1
	for used in _floors:
		across += used.size.x
		down = maxi(down, used.size.y)
	var room := _map.size - CORNER - Vector2(16.0 + GAP * (_floors.size() - 1), BELOW)
	_block = floorf(minf(BIGGEST_BLOCK, minf(room.x / maxi(across, 1), room.y / down)))
	var x := CORNER.x
	for used in _floors:
		_corners.append(Vector2(x, CORNER.y))
		x += used.size.x * _block + GAP


func _on_map(point: Vector3, level: int) -> Vector2:
	var local := (Vector2(point.x, point.z) - _grid.origin) / _grid.block_size
	return _corners[level] + (local - Vector2(_floors[level].position)) * _block


func _level_of(point: Vector3) -> int:
	return PatrolGrid.floor_of(_grid.place_at(point))


func _tile_rect(tile: int) -> Rect2:
	var rect := _grid.rects[tile]
	var at := _on_map(Vector3(rect.position.x, 0.0, rect.position.y),
			PatrolGrid.floor_of(_grid.places[tile]))
	return Rect2(at, rect.size / _grid.block_size * _block - Vector2.ONE)


## Counted from the one at height 0, like people do.
func _floor_name(level: int) -> String:
	var ground := 0
	for i in _grid.floors.size():
		if absf(_grid.floors[i]) < absf(_grid.floors[ground]):
			ground = i
	return "Floor %d" % (level - ground) if level >= ground else "Underground"


# --- Drawing -----------------------------------------------------------------

func _draw_map() -> void:
	if not _grid.is_known:
		return
	_arrange()
	var font := ThemeDB.fallback_font
	var bottom := CORNER.y
	for level in _floors.size():
		var size := Vector2(_floors[level].size) * _block
		bottom = maxf(bottom, CORNER.y + size.y)
		_map.draw_rect(Rect2(_corners[level] - Vector2(10, 34), size + Vector2(20, 44)),
				Color(0, 0, 0, 0.75))
		_write(font, _corners[level] - Vector2(0, 12), _floor_name(level), 13)
	_map.draw_rect(Rect2(6, bottom + 12.0, 460, 84), Color(0, 0, 0, 0.75))

	for i in _grid.percent.size():
		var fill := color_for(_grid.percent[i]) if _grid.reachable[i] else UNREACHABLE
		_map.draw_rect(_tile_rect(i), Color(fill, 0.85))
	if _walls.is_empty():
		for level in _floors.size():
			_walls.append(_find_walls(level))
	for level in _floors.size():
		_map.draw_texture_rect(_walls[level],
				Rect2(_corners[level], Vector2(_floors[level].size) * _block), false)
	for i in _grid.percent.size():
		_draw_label(font, i)

	for i in range(1, _stalker.path.size()):
		var level := _level_of(_stalker.path[i])
		_map.draw_line(_on_map(_stalker.path[i - 1], level), _on_map(_stalker.path[i], level),
				Color(1, 1, 1, 0.7), 2.0)
	if _stalker.clue.is_finite():
		_map.draw_arc(_on_map(_stalker.clue, _level_of(_stalker.clue)), 7.0, 0.0, TAU, 16,
				Color.ORANGE, 2.5)
	_draw_sight()
	_draw_arrow(_player, Color(0.3, 0.75, 1.0))
	_draw_arrow(_stalker, ENEMY)

	_write(font, Vector2(16, bottom + 28), "%s   sees you: %s   notice: %d%%" % [
			Stalker.State.keys()[_stalker.state], "yes" if _stalker.sees_player else "no",
			roundi(_stalker.notice * 100.0)], 16)
	_write(font, Vector2(16, bottom + 46), "last noise: %s" % _stalker.last_noise, 13)
	_write(font, Vector2(16, bottom + 64), "ignores you: %s  (Shift + this key)" % (
			"YES" if _stalker.ignores_player else "no"), 13)
	_write(font, Vector2(16, bottom + 82),
			"Click a tile for 0%.   pink: enemy   blue: you   orange: last sign of you", 13)


func _draw_label(font: Font, tile: int) -> void:
	var rect := _tile_rect(tile)
	var font_size := mini(14, int(rect.size.x / 3.0))
	if _grid.reachable[tile] and font_size >= 7:
		_write(font, rect.position + Vector2(rect.size.x * 0.06, font_size + 2.0),
				"%d%%" % roundi(_grid.percent[tile]), font_size)
	if _grid.places[tile].y < 0:
		for y in range(font_size + 8, int(rect.size.y), 5):
			_map.draw_line(rect.position + Vector2(2, y), rect.position + Vector2(rect.size.x - 2, y),
					Color(0, 0, 0, 0.6))


## What he can see right now, cut off by walls.
func _draw_sight() -> void:
	var level := _level_of(_stalker.global_position)
	var outline := PackedVector2Array([_on_map(_stalker.global_position, level)])
	for i in SIGHT_RAYS + 1:
		var angle := deg_to_rad(lerpf(-1.0, 1.0, float(i) / SIGHT_RAYS) * _stalker.sight_angle)
		outline.append(_on_map(_stalker.view_end(angle), level))
	outline.append(outline[0])
	_map.draw_polyline(outline, Color(ENEMY, 0.6), 1.5)


func _draw_arrow(who: Node3D, color: Color) -> void:
	var at := _on_map(who.global_position, _level_of(who.global_position))
	var forward := Vector2(-who.global_basis.z.x, -who.global_basis.z.z).normalized()
	var side := forward.orthogonal()
	var points := PackedVector2Array([at + forward * 12.0, at - forward * 7.0 + side * 8.0,
			at - forward * 7.0 - side * 8.0])
	_map.draw_colored_polygon(points, color)
	_map.draw_polyline(points + PackedVector2Array([points[0]]), Color.BLACK, 1.5)


func _write(font: Font, at: Vector2, text: String, font_size: int) -> void:
	_map.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color.BLACK)
	_map.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)


## Darkens everything he can't walk on, which shows the walls.
func _find_walls(level: int) -> ImageTexture:
	var used := _floors[level]
	var size := Vector2(used.size) * _grid.block_size
	var cell := maxf(WALL_CELL, sqrt(size.x * size.y / WALL_SAMPLES))
	var image := Image.create_empty(maxi(roundi(size.x / cell), 1), maxi(roundi(size.y / cell), 1),
			false, Image.FORMAT_RGBA8)
	var corner := _grid.origin + Vector2(used.position) * _grid.block_size
	for y in image.get_height():
		for x in image.get_width():
			var at := corner + Vector2(x + 0.5, y + 0.5) * cell
			var point := Vector3(at.x, _grid.floors[level], at.y)
			if _grid.tile_at(point) < 0 or _grid.place_at(point).y < 0:
				continue
			var off := _walkable.nearest(point) - point
			if Vector2(off.x, off.z).length() > cell * 0.8 or absf(off.y) > 0.6:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.55))
	return ImageTexture.create_from_image(image)
