class_name PatrolGrid
extends Node
## The enemy's memory of the map, cut into square tiles. Each has a percentage for how sure he
## is that nobody is there. He patrols to keep them all at 100.
##
## The tiles are laid over whatever can be walked on, on every floor. A place is a Vector3i of
## column, level and row. Level 0 is the lowest floor. Stairs take their part out of the tiles
## they stand on and have negative levels: -1 leads from floor 0 to floor 1, -2 from 1 to 2.

signal surveyed

const FULL := 100.0
const HOLD_TIME := 10.0  ## A tile he has just been in doesn't fade for this long.
const NEAR_GAIN := 2.0  ## Per second, for the 8 tiles around him.
const FADE := 1.0 / 3.0  ## Per second, for every tile further than two away.
const NOISE_DOUBT := 50.0
const UNRELATED := 99
const FLOOR_TIME := 35.0  ## After this long on one floor, the others are twice as interesting, and so on.
const FLOOR_WORTH := 30.0  ## Floors with fewer tiles than this are less interesting.
const FLOOR_MIN_AREA := 6.0  ## Square metres. Smaller surfaces are furniture, not floors.
const FLOOR_GAP := 0.6  ## Height between surfaces that makes them different floors.
const CEILING := 4.0  ## Whatever is no further than this above a tile makes it count as indoors.
const DOOR_MATTERS := 7.0  ## Metres around a door whose tiles are looked at again once it is unlocked.
const SLICE_SHARE := 0.2  ## Share of each frame's time for looking at the tiles,
const SLICES := Vector2(1000.0, 4000.0)  ## in microseconds, at least and at most,
const FIRST_SLICE := 6000.0  ## and while the level is starting.
const FLOOR_REACH := 0.8  ## Points this far below a floor still count as being on it.

var block_size := 2.0
var area := Rect2()  ## As X and Z in the world. Empty covers everything walkable.

## Can be patrolled once the walkable map is known.
var is_known := false
var origin := Vector2.ZERO  ## The corner with the lowest X and Z.
var columns := 0
var rows := 0
var floors := PackedFloat32Array()  ## Height of each floor, from the lowest up.
var places: Array[Vector3i] = []
var rects: Array[Rect2] = []  ## The outline of each tile, as X and Z in the world.
var percent := PackedFloat32Array()
var reachable := PackedByteArray()

var _index := {}  ## Place to tile.
var _hold := PackedFloat32Array()
var _spots := PackedVector3Array()  ## Where to stand in each tile.
var _heights := PackedFloat32Array()
var _open := {}  ## Pairs of neighbouring tiles without a wall in between.
var _stairs := {}  ## Place to the stairs there.
var _known_locks: Array = []
var _is_surveying := false
var _survey_again := false  ## Something has changed in the meantime.
var _slice_start := 0
var _floor := 0  ## The one he is on,
var _floor_time := 0.0  ## and for how long.

var _walkable: Walkable


func _ready() -> void:
	add_to_group(&"patrol_grid")


## Finds out which tiles can be reached from [param from], and which have a wall in between.
## Lays the tiles first if there are none yet. Unless this is [param urgent], nothing happens while the
## same doors are locked as last time.
## It takes a while, so it is spread over many frames. Until it is done, everything stays as it was.
func survey(walkable: Walkable, from: Vector3, urgent := false) -> void:
	_walkable = walkable
	if _is_surveying:
		_survey_again = _survey_again or urgent or _known_locks != walkable.locks
		return
	if not urgent and not places.is_empty() and _known_locks == walkable.locks:
		return  # Opening and closing doors doesn't change where he can get.
	_is_surveying = true
	_slice_start = Time.get_ticks_usec()
	if places.is_empty():
		_measure_level()
		if not await _make_tiles():
			return
	var is_outdated := _tiles_near_changed_doors()
	_known_locks = walkable.locks
	from = walkable.nearest(from)
	var found := PackedByteArray()
	found.resize(places.size())
	for i in places.size():
		found[i] = 1 if _is_inside(i, _spots[i]) and walkable.can_reach(from, _spots[i]) else 0
		if _is_slice_over() and not await _next_slice():
			return
	for i in places.size():
		if is_outdated[i]:
			if not await _find_open_sides(i, is_outdated):
				return
	reachable = found
	_is_surveying = false
	is_known = true
	surveyed.emit()
	if _survey_again:
		_survey_again = false
		survey(walkable, from, true)


func _is_slice_over() -> bool:
	var slice := FIRST_SLICE
	if is_known:
		slice = clampf(get_process_delta_time() * 1000000.0 * SLICE_SHARE, SLICES.x, SLICES.y)
	return Time.get_ticks_usec() - _slice_start > slice


## Goes on in the next frame. Returns false if the level is gone by then.
func _next_slice() -> bool:
	await get_tree().process_frame  # Not the physics: a late frame has several of those.
	_slice_start = Time.get_ticks_usec()
	return is_inside_tree()


## A door only makes a difference to the tiles around it. Without knowing better, that is all of them.
func _tiles_near_changed_doors() -> PackedByteArray:
	var doors := get_tree().get_nodes_in_group(&"doors")
	var result := PackedByteArray()
	result.resize(places.size())
	if _known_locks.size() != _walkable.locks.size() or doors.size() != _known_locks.size():
		result.fill(1)
		return result
	for i in doors.size():
		if _known_locks[i] != _walkable.locks[i]:
			for tile in places.size():
				if _spots[tile].distance_to((doors[i] as Node3D).global_position) < DOOR_MATTERS:
					result[tile] = 1
	return result


# --- Laying the tiles --------------------------------------------------------

## Finds the floors and the outline of the level.
func _measure_level() -> void:
	var surfaces: Array[Vector2] = []  # Height and size.
	var bounds := Rect2()
	for polygon in _walkable.polygons():
		var middle := Vector3.ZERO
		for point in polygon:
			middle += point / polygon.size()
			var flat := Vector2(point.x, point.z)
			bounds = bounds.expand(flat) if bounds.has_area() or bounds.position != Vector2.ZERO \
					else Rect2(flat, Vector2.ZERO)
		if not _stairs_under(middle):
			surfaces.append(Vector2(middle.y, Walkable.polygon_size(polygon)))
	surfaces.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)

	floors.clear()
	var from := 0
	for i in surfaces.size():
		if i + 1 < surfaces.size() and surfaces[i + 1].x - surfaces[i].x < FLOOR_GAP:
			continue
		var size := 0.0
		var height := 0.0
		for surface: Vector2 in surfaces.slice(from, i + 1):
			size += surface.y
			height += surface.x * surface.y
		if size >= FLOOR_MIN_AREA:
			floors.append(height / size)
		from = i + 1
	if floors.is_empty():
		floors.append(0.0)

	if area.has_area():
		bounds = area
	else:
		# Whole tiles, counted from the middle of the world.
		var start := (bounds.position / block_size).floor() * block_size
		bounds = Rect2(start, (bounds.end / block_size).ceil() * block_size - start)
	origin = bounds.position
	columns = ceili(bounds.size.x / block_size - 0.01)
	rows = ceili(bounds.size.y / block_size - 0.01)


## Returns false if the level is gone before it is done.
func _make_tiles() -> bool:
	for stairs: Stairs in get_tree().get_nodes_in_group(&"stairs"):
		var level := -1 - _floor_at(stairs.global_position.y)
		for x in columns:
			for y in rows:
				if _full_rect(x, y).intersection(stairs.area()).get_area() > block_size * block_size * 0.2:
					_stairs[Vector3i(x, level, y)] = stairs
	for level in floors.size():
		for y in rows:
			for x in columns:
				var rect := _full_rect(x, y)
				for stairs_level: int in [-1 - level, -level]:
					var place := Vector3i(x, stairs_level, y)
					if stairs_level < 0 and _stairs.has(place):
						var stairs: Stairs = _stairs[place]
						var part := rect.intersection(stairs.area())
						rect = _larger_rest(rect, part)
						if stairs_level == -1 - level:
							var middle := Vector3(part.get_center().x, 0.0, part.get_center().y)
							_add_tile(place, part, stairs.height_at(middle))
				_add_tile(Vector3i(x, level, y), rect, floors[level])
				if _is_slice_over() and not await _next_slice():
					return false
	percent.resize(places.size())
	percent.fill(FULL)
	_hold.resize(places.size())
	reachable.resize(places.size())
	return true


## Adds a tile, unless there is nothing to walk on in it.
func _add_tile(place: Vector3i, rect: Rect2, height: float) -> void:
	_index[place] = places.size()
	places.append(place)
	rects.append(rect)
	_heights.append(height)
	var tile := places.size() - 1
	for offset: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := rect.get_center() + rect.size * offset * 0.3
		var closest := _walkable.nearest(Vector3(at.x, height, at.y))
		if _is_inside(tile, closest):
			_spots.append(closest)
			return
	_index.erase(place)
	places.pop_back()
	rects.pop_back()
	_heights.remove_at(tile)


func _is_inside(tile: int, point: Vector3) -> bool:
	return place_at(point) == places[tile] and absf(point.y - _heights[tile]) < 0.7


func _full_rect(x: int, y: int) -> Rect2:
	return Rect2(origin + Vector2(x, y) * block_size, Vector2(block_size, block_size))


## What is left of a tile next to the stairs.
func _larger_rest(full: Rect2, part: Rect2) -> Rect2:
	var best := Rect2()
	for rest: Rect2 in [
			Rect2(full.position, Vector2(part.position.x - full.position.x, full.size.y)),
			Rect2(part.end.x, full.position.y, full.end.x - part.end.x, full.size.y),
			Rect2(full.position, Vector2(full.size.x, part.position.y - full.position.y)),
			Rect2(full.position.x, part.end.y, full.size.x, full.end.y - part.end.y)]:
		if rest.get_area() > best.get_area():
			best = rest
	return best


func _stairs_under(point: Vector3) -> bool:
	for stairs: Stairs in get_tree().get_nodes_in_group(&"stairs"):
		if stairs.area().grow(0.2).has_point(Vector2(point.x, point.z)) \
				and absf(stairs.height_at(point) - point.y) < 0.6:
			return true
	return false


## Returns false if the level is gone before it is done.
func _find_open_sides(tile: int, is_outdated: PackedByteArray) -> bool:
	var place := places[tile]
	var levels: Array[int] = [place.y]
	if place.y < 0:
		levels.append_array([-1 - place.y, -place.y, place.y - 1, place.y + 1])
	else:
		levels.append_array([-1 - place.y, -place.y])
	for level in levels:
		for x: int in [-1, 0, 1]:
			for y: int in [-1, 0, 1]:
				var other: int = _index.get(Vector3i(place.x + x, level, place.z + y), -1)
				if other < 0 or (other <= tile and is_outdated[other]):
					continue  # That one has looked at both of them already.
				var straight := _spots[tile].distance_to(_spots[other])
				var pair := Vector2i(mini(tile, other), maxi(tile, other))
				if _walkable.is_way_shorter(_spots[tile], _spots[other], straight * 1.5 + 1.0):
					_open[pair] = true
				else:
					_open.erase(pair)
				if _is_slice_over() and not await _next_slice():
					return false
	return true


# --- Tiles -------------------------------------------------------------------

## Whether he believes that he can't get to where he is standing.
func is_mistaken(here: Vector3) -> bool:
	var tile := tile_at(here)
	return tile >= 0 and not reachable[tile]


## The highest floor that is not above [param height].
func _floor_at(height: float) -> int:
	var level := 0
	for i in floors.size():
		if height > floors[i] - FLOOR_REACH:
			level = i
	return level


## The place a point is in. It can lie outside of the grid.
func place_at(point: Vector3) -> Vector3i:
	var at := ((Vector2(point.x, point.z) - origin) / block_size).floor()
	var place := Vector3i(int(at.x), _floor_at(point.y), int(at.y))
	# Near their top, stairs already are as high as the next floor.
	for level: int in [-1 - place.y, -place.y]:
		var on_stairs := Vector3i(place.x, level, place.z)
		if level < 0 and _stairs.has(on_stairs) \
				and (_stairs[on_stairs] as Stairs).area().has_point(Vector2(point.x, point.z)):
			return on_stairs
	return place


## The floor whose map a place is shown on.
static func floor_of(place: Vector3i) -> int:
	return place.y if place.y >= 0 else -1 - place.y


## The tile a point is in, or -1.
func tile_at(point: Vector3) -> int:
	return _index.get(place_at(point), -1)


func index_of(place: Vector3i) -> int:
	return _index.get(place, -1)


func spot(tile: int) -> Vector3:
	return _spots[tile]


func percent_at(point: Vector3) -> float:
	var tile := tile_at(point)
	return percent[tile] if tile >= 0 else FULL


## 0 for the same tile, 1 for the 8 around it, and so on. Only stairs connect floors.
static func steps_between(a: Vector3i, b: Vector3i) -> int:
	if a == b:
		return 0
	if a.y != b.y and not _touch(a.y, b.y):
		return UNRELATED
	return maxi(1, maxi(absi(a.x - b.x), absi(a.z - b.z)))


## Whether two different levels meet: stairs with the floors at both ends, or with more stairs.
static func _touch(a: int, b: int) -> bool:
	if a >= 0 and b >= 0:
		return false
	if a < 0 and b < 0:
		return absi(a - b) == 1
	var stairs := mini(a, b)
	return maxi(a, b) in [-1 - stairs, -stairs]


func _is_open_between(a: int, b: int) -> bool:
	return _open.has(Vector2i(mini(a, b), maxi(a, b)))


# --- What changes the percentages --------------------------------------------

func tick(delta: float, enemy: Vector3) -> void:
	var here := place_at(enemy)
	var here_tile := tile_at(enemy)
	_floor_time += delta
	if here.y >= 0 and here.y != _floor:
		_floor = here.y
		_floor_time = 0.0
	for i in percent.size():
		_hold[i] = maxf(_hold[i] - delta, 0.0)
		match steps_between(places[i], here):
			0:
				percent[i] = FULL
				_hold[i] = HOLD_TIME
			1:
				# He can't check what is behind a wall.
				if reachable[i] and _is_open_between(i, here_tile):
					percent[i] = minf(percent[i] + NEAR_GAIN * delta, FULL)
			2:
				pass
			_:
				if _hold[i] == 0.0:
					percent[i] = maxf(percent[i] - FADE * delta, 0.0)


## The player is in sight: they are here, so they are nowhere else.
func seen(player: Vector3) -> void:
	var there := place_at(player)
	for i in percent.size():
		var close := steps_between(places[i], there) <= 1
		percent[i] = 0.0 if close else FULL
		if close:
			_hold[i] = 0.0


func heard(noise: Vector3) -> void:
	var there := place_at(noise)
	for i in percent.size():
		if steps_between(places[i], there) <= 1:
			percent[i] = maxf(percent[i] - NOISE_DOUBT, 0.0)


## Makes him suspect a single tile.
func forget(tile: int) -> void:
	percent[tile] = 0.0
	_hold[tile] = 0.0


# --- Where to go -------------------------------------------------------------

## The tile most worth checking: a low percentage counts for it and a long walk against it.
## Returns -1 when there is none.
func most_doubtful(from: Vector3) -> int:
	var here := tile_at(from)
	var choices: Array[Vector2] = []  # Score and tile.
	var sizes := {}  # How much there is to see on each floor, up to 1.
	for i in places.size():
		if reachable[i]:
			sizes[floor_of(places[i])] = minf(sizes.get(floor_of(places[i]), 0.0) + 1.0 / FLOOR_WORTH, 1.0)
	for i in percent.size():
		if reachable[i] and i != here:
			# A little chance keeps the route from repeating.
			var score := (FULL - percent[i] + 3.0) * randf_range(0.8, 1.2)
			if floor_of(places[i]) != _floor:
				score *= 1.0 + _floor_time / FLOOR_TIME * sizes[floor_of(places[i])]
			choices.append(Vector2(score / (from.distance_to(_spots[i]) + 5.0), i))
	choices.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x > b.x)
	# Walls can make a close tile a long walk, so the best few are measured properly.
	var best := -1
	var best_score := -1.0
	for choice: Vector2 in choices.slice(0, 6):
		var i := int(choice.y)
		var score := choice.x * (from.distance_to(_spots[i]) + 5.0) / (walk_length(from, i) + 5.0)
		if score > best_score:
			best = i
			best_score = score
	return best


## Any tile he can get to with something overhead, so inside of a building. Or -1.
func random_indoors() -> int:
	var space := _walkable.get_world_3d().direct_space_state
	var found: Array[int] = []
	for i in places.size():
		if reachable[i]:
			var from := _spots[i] + Vector3.UP
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * CEILING, 1)):
				found.append(i)
	return found.pick_random() if not found.is_empty() else -1


## Up to [param count] tiles within two of [param around], the most doubtful first.
func close_to(around: Vector3, count: int) -> Array[int]:
	var found := _reachable_within(around, 2)
	found.shuffle()
	found.sort_custom(func(a: int, b: int) -> bool: return percent[a] < percent[b])
	return found.slice(0, count)


## Makes him surer about every tile within [param steps] of a point, on any floor.
func trust(around: Vector3, steps: int, gain: float) -> void:
	for i in percent.size():
		if _columns_between(place_at(around), places[i]) <= steps:
			percent[i] = minf(percent[i] + gain, FULL)


## The closest tile that is at least [param steps] away from [param threat], or else the one furthest
## from it. Or -1.
func far_from(threat: Vector3, from: Vector3, steps: int) -> int:
	var there := place_at(threat)
	var best := -1
	var best_score := -INF
	for i in percent.size():
		if reachable[i]:
			var away := mini(_columns_between(there, places[i]), steps)
			var score := away * 1000.0 - from.distance_to(_spots[i]) - randf() * 3.0
			if score > best_score:
				best = i
				best_score = score
	return best


## Like steps_between(), but as if everything was on one floor.
static func _columns_between(a: Vector3i, b: Vector3i) -> int:
	return maxi(absi(a.x - b.x), absi(a.z - b.z))


## The tile next to [param around] with the shortest walk. Or -1.
func closest_beside(around: Vector3, from: Vector3) -> int:
	var best := -1
	var best_length := INF
	for i in _reachable_within(around, 1):
		var length := walk_length(from, i)
		if length < best_length:
			best = i
			best_length = length
	return best


## A tile roughly in the direction of [param goal], but not the goal itself. Or -1.
func roughly_towards(from: Vector3, goal: Vector3) -> int:
	var way := Vector2(goal.x - from.x, goal.z - from.z)
	var found: Array[int] = []
	for i in percent.size():
		var step := Vector2(_spots[i].x - from.x, _spots[i].z - from.z)
		if reachable[i] and step.length() > block_size * 1.5 and step.length() < block_size * 5.0 \
				and absf(step.angle_to(way)) < deg_to_rad(40.0):
			found.append(i)
	return found.pick_random() if not found.is_empty() else -1


func walk_length(from: Vector3, tile: int) -> float:
	return Walkable.length(_walkable.path(from, _spots[tile]))


func _reachable_within(around: Vector3, steps: int) -> Array[int]:
	var there := place_at(around)
	var found: Array[int] = []
	for i in percent.size():
		if reachable[i] and steps_between(places[i], there) <= steps:
			found.append(i)
	return found
