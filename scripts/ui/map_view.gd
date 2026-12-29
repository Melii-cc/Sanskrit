class_name MapView
extends Control
## Unfolds a map over the screen. The wheel zooms in and the mouse drags it around.

signal closed

const PLAIN := "_plain"  ## Ends the name of the same picture with plain letters, if there is one.

const UNFOLD_TIME := 0.45
const FOLDS := 6
const MARGIN := Vector2(10, 9)
const ZOOM_MAX := 5.0

var is_open := false

var _picture: Texture2D
var _unfolded := 0.0
var _goal_zoom := 1.0
var _zoom := 1.0
var _goal_centre := Vector2(0.5, 0.5)  ## The spot in the middle of the screen, as a share of the map.
var _centre := Vector2(0.5, 0.5)


func _ready() -> void:
	visible = false


func open(picture: Texture2D) -> void:
	var other := "%s%s.%s" % [picture.resource_path.get_basename(), PLAIN, picture.resource_path.get_extension()]
	if Settings.plain_font and ResourceLoader.exists(other):
		picture = load(other)
	_picture = picture
	_unfolded = 0.0
	_goal_zoom = 1.0
	_zoom = 1.0
	_goal_centre = Vector2(0.5, 0.5)
	_centre = _goal_centre
	is_open = true
	visible = true
	# Large pictures would only flicker with hard pixels.
	texture_filter = TEXTURE_FILTER_LINEAR if picture.get_width() > size.x * 1.5 else TEXTURE_FILTER_NEAREST
	Sounds.play_flat(&"pickup_map", 0.3, 0.8)


func close() -> void:
	if is_open:
		is_open = false
		_goal_zoom = 1.0
		_goal_centre = Vector2(0.5, 0.5)
		Sounds.play_flat(&"pickup_map", 0.3, 0.95)


func hide_now() -> void:
	is_open = false
	visible = false


## Zooms by [param steps] and keeps what is under [param cursor] in place.
func zoom_by(steps: int, cursor: Vector2) -> void:
	var before := _goal_zoom
	_goal_zoom = clampf(_goal_zoom * pow(1.3, steps), 1.0, ZOOM_MAX)
	var off := (cursor - size * 0.5) / _map_size()
	_goal_centre += off / before - off / _goal_zoom
	_limit()


func drag(motion: Vector2) -> void:
	_goal_centre -= motion / (_map_size() * _goal_zoom)
	_centre -= motion / (_map_size() * _goal_zoom)
	_limit()


func _limit() -> void:
	var room := 0.5 - 0.5 / _goal_zoom
	_goal_centre = _goal_centre.clampf(0.5 - room, 0.5 + room)


## Size on the screen without zooming.
func _map_size() -> Vector2:
	var room := size - MARGIN * 2.0
	var shape := _picture.get_size()
	return (shape * minf(room.x / shape.x, room.y / shape.y)).round()


func _process(delta: float) -> void:
	if not visible:
		return
	_unfolded = move_toward(_unfolded, 1.0 if is_open else 0.0, delta / UNFOLD_TIME)
	_zoom = lerpf(_zoom, _goal_zoom, minf(delta * 12.0, 1.0))
	_centre = _centre.lerp(_goal_centre, minf(delta * 12.0, 1.0))
	if not is_open and _unfolded == 0.0:
		visible = false
		closed.emit()
	queue_redraw()


func _draw() -> void:
	if not _picture:
		return
	var open_share := ease(_unfolded, 0.4) if is_open else smoothstep(0.0, 1.0, _unfolded)
	var full := _map_size() * _zoom
	var width := full.x * lerpf(0.12, 1.0, open_share)
	var corner := size * 0.5 - Vector2(width, full.y) * _centre + Vector2(0.0, (1.0 - open_share) * size.y * 0.9)
	# Every second fold stands up, less and less the flatter the map gets.
	var crease := (1.0 - open_share) * 14.0
	for i in FOLDS:
		var from := float(i) / FOLDS
		var to := float(i + 1) / FOLDS
		var lifts := Vector2(crease if i % 2 else 0.0, 0.0 if i % 2 else crease)
		var shade := Color.WHITE.darkened((0.45 if i % 2 else 0.12) * (1.0 - open_share) + (0.06 if i % 2 else 0.0))
		draw_primitive(PackedVector2Array([
				corner + Vector2(width * from, -lifts.x), corner + Vector2(width * to, -lifts.y),
				corner + Vector2(width * to, full.y - lifts.y), corner + Vector2(width * from, full.y - lifts.x)]),
				[shade, shade, shade, shade],
				[Vector2(from, 0), Vector2(to, 0), Vector2(to, 1), Vector2(from, 1)], _picture)
