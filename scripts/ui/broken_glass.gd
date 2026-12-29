class_name BrokenGlass
extends Control
## The screen as a pane of glass. It shatters from the sides inwards, and in the end falls apart.
## While the player lives this only draws a map of the shards, which broken_glass.gdshader uses
## to bend the picture. Once everything falls, it draws the pieces of the picture themselves.

signal struck  ## The final blow lands.
signal fallen

const SHARD_SIZE := 24.0  ## Rough size of a shard, in big pixels.
const BREAK_TIME := 0.3  ## How long cracks take to run from the impacts to the furthest shard.
## Dying: the glass crumbles from the sides inwards until this share is gone, over this time.
## What is left in the middle is then smashed by one last blow.
const CRUMBLE_SHARE := 0.62
const CRUMBLE_TIME := 1.0
const FALL_DELAY := 0.35  ## Between a shard cracking and coming loose.
const BLOW_TIME := 1.6  ## When that blow lands. It can also come first and leave nothing to crumble.
const BLOW_FREEZE := 0.07  ## The smashed glass hangs for a moment before it bursts.
const MEND_TIME := 1.4  ## How long it takes until healed cracks are gone.
const GRAVITY := 520.0
## Where something hit the glass, as a share of the screen. Cracks spread from these.
const IMPACTS: Array[Vector2] = [Vector2(0.05, 0.32), Vector2(0.96, 0.2), Vector2(0.92, 0.82),
		Vector2(0.1, 0.92), Vector2(0.62, 0.03)]


class Shard:
	var points: PackedVector2Array
	var centre: Vector2
	var area: float
	var order: float  ## Shards with the highest number break first.
	var bend: Color  ## Red and green shift the picture, blue darkens it.
	var breaks_at := INF  ## When it cracks, on the clock that starts with each blow.
	var falls_at := INF  ## When it comes loose while dying.
	var glint: PackedFloat32Array  ## Brightness of each of the three edges.
	var drift: Vector2
	var spin: float


## Share of the screen that is shattered, from 0 to 1.
var share := 0.0

var _shards: Array[Shard] = []
var _mending: Array[Shard] = []  ## Cracks that are about to close.
var _mend_wait := 0.0
var _mend_count := 1
var _clock := 0.0  ## Seconds since the last blow.
var _seed := randi()
var _picture: Texture2D  ## The last frame before dying. Only set while falling.
var _picture_size := Vector2.ONE  ## Its size in big pixels.
var _time := 0.0
var _splinters: Array[Shard] = []  ## What the middle is smashed into.
var _struck := false
var _blow_at := BLOW_TIME
var _done := false


func _ready() -> void:
	resized.connect(_shatter)
	_shatter()


func _process(delta: float) -> void:
	if _clock <= BREAK_TIME:
		_clock += delta
		queue_redraw()
	if not _mending.is_empty():
		_mend_wait -= delta
		while _mend_wait <= 0.0 and not _mending.is_empty():
			_mending.pop_back().breaks_at = INF
			_mend_wait += MEND_TIME / _mend_count
		queue_redraw()
	if not _picture:
		return
	_time += delta
	queue_redraw()
	if not _struck and _time >= _blow_at:
		_struck = true
		struck.emit()
	if not _done and _time > _blow_at + BLOW_FREEZE + sqrt(2.0 * size.y / GRAVITY) + 0.4:
		_done = true
		fallen.emit()


## Shatters more of the screen, up to [param new_share] of it. The cracks spread from the impacts.
func break_to(new_share: float) -> void:
	_mend_at_once()
	share = new_share
	var fresh: Array[Shard] = []
	var left := share * size.x * size.y
	for shard in _shards:
		if left <= 0.0:
			break
		left -= shard.area
		if shard.breaks_at <= _clock:
			shard.breaks_at = 0.0
		else:
			fresh.append(shard)
	_clock = 0.0
	var nearest := INF
	var furthest := 0.0
	for shard in fresh:
		nearest = minf(nearest, _distance_to_impact(shard))
		furthest = maxf(furthest, _distance_to_impact(shard))
	for shard in fresh:
		var way := inverse_lerp(nearest, furthest + 0.01, _distance_to_impact(shard))
		shard.breaks_at = clampf(way + randf_range(-0.12, 0.12), 0.02, 1.0) * BREAK_TIME


## Closes cracks one after the other, from the middle outwards, until [param new_share] is left.
func mend_to(new_share: float) -> void:
	_mend_at_once()
	share = new_share
	var left := share * size.x * size.y
	for shard in _shards:
		if left <= 0.0 and shard.breaks_at < INF:
			_mending.append(shard)
		left -= shard.area
	_mending.sort_custom(func(a: Shard, b: Shard) -> bool:
		return a.centre.distance_to(size * 0.5) > b.centre.distance_to(size * 0.5))
	_mend_count = maxi(_mending.size(), 1)
	_mend_wait = 0.0


func _mend_at_once() -> void:
	for shard in _mending:
		shard.breaks_at = INF
	_mending.clear()


func _distance_to_impact(shard: Shard) -> float:
	var distance := INF
	for impact in IMPACTS:
		distance = minf(distance, shard.centre.distance_to(impact * size))
	return distance


## Lets [param picture] fall to pieces. One big pixel is [param dot] of its pixels wide.
## With [param at_once], a single blow smashes all of it.
func fall(picture: Texture2D, dot: float, at_once := false) -> void:
	_blow_at = 0.0 if at_once else BLOW_TIME
	_picture = picture
	_picture_size = picture.get_size() / dot
	_time = 0.0
	_plan_fall()
	queue_redraw()


func _plan_fall() -> void:
	var left := CRUMBLE_SHARE * size.x * size.y if _blow_at > 0.0 else 0.0
	var crumbling := 0
	while crumbling < _shards.size() and left > 0.0:
		left -= _shards[crumbling].area
		crumbling += 1
	for i in crumbling:
		var shard := _shards[i]
		var moment := CRUMBLE_TIME * i / crumbling
		shard.breaks_at = 0.0 if shard.breaks_at <= _clock else moment * 0.8
		shard.falls_at = FALL_DELAY + moment + randf_range(0.0, 0.08)
	for shard: Shard in _shards.slice(crumbling):
		shard.breaks_at = INF
		_smash(shard)
	_shards.resize(crumbling)


## Cuts a shard into four splinters that are blown apart by the final blow.
func _smash(shard: Shard) -> void:
	var a := shard.points[0]
	var b := shard.points[1]
	var c := shard.points[2]
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca := (c + a) * 0.5
	for corners: PackedVector2Array in [PackedVector2Array([a, ab, ca]),
			PackedVector2Array([ab, b, bc]), PackedVector2Array([ca, bc, c]),
			PackedVector2Array([ab, bc, ca])]:
		var splinter := Shard.new()
		splinter.points = corners
		splinter.centre = (corners[0] + corners[1] + corners[2]) / 3.0
		splinter.breaks_at = _blow_at
		splinter.falls_at = _blow_at + BLOW_FREEZE
		splinter.glint = [randf_range(0.2, 1.0), randf_range(0.2, 1.0), randf_range(0.2, 1.0)]
		var outwards := (splinter.centre - size * 0.5).normalized()
		splinter.drift = outwards * randf_range(60.0, 230.0) + Vector2(0.0, -40.0)
		splinter.spin = randf_range(-14.0, 14.0)
		_splinters.append(splinter)


## Share of the screen covered by the shards that are broken right now.
func broken_share() -> float:
	var area := 0.0
	for shard in _shards:
		if shard.breaks_at <= _clock:
			area += shard.area
	return area / (size.x * size.y)


func _draw() -> void:
	if _picture:
		_draw_falling()
		return
	var broken := _shards.filter(func(shard: Shard) -> bool: return shard.breaks_at <= _clock)
	for shard: Shard in broken:
		draw_primitive(shard.points, [shard.bend, shard.bend, shard.bend], [])
	for shard: Shard in broken:
		for side in 3:
			# Full blue marks a crack, red is its brightness.
			draw_line(shard.points[side], shard.points[(side + 1) % 3],
					Color(shard.glint[side], 0.0, 1.0))


func _draw_falling() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var since_blow := _time - _blow_at
	var jolt := Vector2.ZERO
	if since_blow >= 0.0:
		var strength := maxf(1.0 - since_blow / 0.35, 0.0)
		jolt = (Vector2(sin(_time * 97.0), cos(_time * 83.0)) * 7.0 * strength * strength).round()
	for splinter in _splinters:
		_draw_piece(splinter, jolt)
	# Backwards, so that pieces falling early pass in front of the ones still in place.
	for i in range(_shards.size() - 1, -1, -1):
		_draw_piece(_shards[i], jolt)
	draw_set_transform(Vector2.ZERO)
	if since_blow >= 0.0 and since_blow < 0.12:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.9, 0.95, 1.0, 0.6 * (1.0 - since_blow / 0.12)))


func _draw_piece(piece: Shard, jolt: Vector2) -> void:
	var time := maxf(_time - piece.falls_at, 0.0)
	var move := piece.drift * time + Vector2(0.0, 0.5 * GRAVITY * time * time)
	if piece.centre.y + move.y > size.y + SHARD_SIZE * 2.0:
		return
	draw_set_transform(piece.centre + move + jolt, piece.spin * time)
	var local := PackedVector2Array()
	var uvs := PackedVector2Array()
	for point in piece.points:
		local.append(point - piece.centre)
		uvs.append(point / _picture_size)
	draw_primitive(local, [Color.WHITE, Color.WHITE, Color.WHITE], uvs, _picture)
	if piece.breaks_at > _time:
		return
	for side in 3:
		draw_line(local[side], local[(side + 1) % 3], Color(0.8, 0.88, 0.92, piece.glint[side]))


## Cuts the screen into triangles, sorted by when they break.
func _shatter() -> void:
	if _picture:
		return
	_shards.clear()
	var random := RandomNumberGenerator.new()
	random.seed = _seed
	var points := _scatter_points(random)
	var glints := {}  ## Neighbouring shards share their edges.
	var corners := Geometry2D.triangulate_delaunay(points)
	for i in range(0, corners.size(), 3):
		var shard := Shard.new()
		shard.points = [points[corners[i]], points[corners[i + 1]], points[corners[i + 2]]]
		shard.area = absf((shard.points[1] - shard.points[0]).cross(
				shard.points[2] - shard.points[0])) * 0.5
		if shard.area < 0.5:
			continue
		shard.centre = (shard.points[0] + shard.points[1] + shard.points[2]) / 3.0
		var off_centre := (shard.centre / size * 2.0 - Vector2.ONE).abs()
		shard.order = maxf(off_centre.x, off_centre.y * 0.92) + random.randf_range(-0.1, 0.1)
		for impact in IMPACTS:
			var distance := shard.centre.distance_to(impact * size)
			shard.order += 0.25 * maxf(1.0 - distance / (SHARD_SIZE * 1.6), 0.0)
		shard.bend = Color(random.randf(), random.randf(), random.randf_range(0.0, 0.85))
		for side in 3:
			var from := corners[i + side]
			var to := corners[i + (side + 1) % 3]
			var edge := Vector2i(mini(from, to), maxi(from, to))
			if edge not in glints:
				# Most cracks are barely there and only a few catch the light.
				glints[edge] = 0.05 + 0.95 * pow(random.randf(), 3.5)
			shard.glint.append(glints[edge])
		shard.drift = Vector2(random.randf_range(-22.0, 22.0), random.randf_range(-15.0, 10.0))
		shard.spin = random.randf_range(-4.0, 4.0)
		_shards.append(shard)
	_shards.sort_custom(func(a: Shard, b: Shard) -> bool: return a.order > b.order)
	break_to(share)


func _scatter_points(random: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array()
	var cells := (size / SHARD_SIZE).ceil()
	var step := size / cells
	for y in int(cells.y) + 1:
		for x in int(cells.x) + 1:
			# Points on the border stay on it, so that the pane has no gaps.
			var point := Vector2(x, y) * step
			if x > 0 and x < cells.x:
				point.x += random.randf_range(-0.4, 0.4) * step.x
			if y > 0 and y < cells.y:
				point.y += random.randf_range(-0.4, 0.4) * step.y
			points.append(point)
	# Small splinters around each impact.
	var inside := Rect2(Vector2.ZERO, size).grow(-2.0)
	for impact in IMPACTS:
		for ring in 3:
			var turn := random.randf() * TAU
			for i in 6:
				var point := impact * size + Vector2.from_angle(turn + i * TAU / 6.0) \
						* (4.0 + ring * 7.0) * random.randf_range(0.8, 1.2)
				if inside.has_point(point):
					points.append(point)
	return points
