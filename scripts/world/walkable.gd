class_name Walkable
extends NavigationRegion3D
## Works out where the enemy can walk, from the solid parts of the level. There are two maps:
## - One for walking around open doors.
## - The free one, for everywhere he can get at all. It ignores open doors, since he can shove
##   those shut.
## Doors that are locked or barred are walls on both. They are made again whenever a door has changed.

signal changed

const CELL := 0.125
const CELL_HEIGHT := 0.1
const DOOR_CHECK_TIME := 0.25
const LADDER_COST := 4.0  ## A metre of ladder is worth a detour of this many metres.
const LADDER_REACH := 0.6
const HEIGHT := 1.9
const DETOUR := 1.5  ## He walks around open doors unless that is further than this many times the free way,
const DETOUR_EXTRA := 4.0  ## plus this many metres.

var area := AABB()  ## The part of the level that is looked at. Empty for all of it.
var is_built := false
var locks: Array[bool] = []  ## Which doors were locked when the map was made.

var _building := false
var _outdated := false
var _doors: Array = []  ## How the doors stood when the map was made.
var _door_timer := 0.0
var _solids := {}  ## CSG shape to its triangles. Making them takes long, and they never change.
var _links := {}  ## The ladders whose ends are joined already.
var _free_map := RID()
var _free_region := RID()
var _free_mesh: NavigationMesh
var _bakes_left := 0


func _ready() -> void:
	add_to_group(&"walkable")
	# The map is in world coordinates, wherever this node is.
	top_level = true
	global_transform = Transform3D.IDENTITY
	var map := get_navigation_map()
	_free_map = NavigationServer3D.map_create()
	_free_region = NavigationServer3D.region_create()
	for each: RID in [map, _free_map]:
		NavigationServer3D.map_set_cell_size(each, CELL)
		NavigationServer3D.map_set_cell_height(each, CELL_HEIGHT)
		# Updates in the background can arrive late and out of step when the computer is busy.
		NavigationServer3D.map_set_use_async_iterations(each, false)
	NavigationServer3D.region_set_use_async_iterations(get_rid(), false)
	NavigationServer3D.region_set_use_async_iterations(_free_region, false)
	NavigationServer3D.map_set_active(_free_map, true)
	NavigationServer3D.region_set_map(_free_region, _free_map)
	# The level's CSG shapes need a moment before they have collision.
	for i in 3:
		await get_tree().physics_frame
	rebuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _free_map.is_valid():
		NavigationServer3D.free_rid(_free_region)
		NavigationServer3D.free_rid(_free_map)


func _physics_process(delta: float) -> void:
	_door_timer -= delta
	if _door_timer > 0.0 or not is_built or _building:
		return
	_door_timer = DOOR_CHECK_TIME
	if _look_at_doors() != _doors:
		rebuild()


## False while a door has moved and the map does not know about it yet.
func is_up_to_date() -> bool:
	return not _building and _look_at_doors() == _doors


## What matters about each door: locked, in the way because it stands open, or neither.
func _look_at_doors() -> Array:
	var result := []
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		result.append(INF if door.is_stuck() else (snappedf(door.angle, 15.0) if door.is_wide_open() else 0.0))
	return result


func rebuild() -> void:
	if _building:
		_outdated = true
		return
	_building = true
	_outdated = false
	_doors = _look_at_doors()
	var level := get_tree().current_scene if get_tree().current_scene else get_tree().root
	var mesh := _new_mesh()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	mesh.geometry_source_group_name = &"walkable_solid"
	var source := NavigationMeshSourceGeometryData3D.new()
	for type: String in ["StaticBody3D", "GridMap"]:
		for solid: Node3D in level.find_children("*", type, true, false):
			if solid.collision_layer & 1:
				solid.add_to_group(&"walkable_solid")
	# Measured from this node, which stays at the centre of the world. The level may not be there.
	NavigationServer3D.parse_source_geometry_data(mesh, source, self)
	# CSG shapes are added by hand. Left to the parser, they are read back from the graphics card.
	for shape: CSGShape3D in level.find_children("*", "CSGShape3D", true, false):
		if shape.is_root_shape() and shape.use_collision and shape.collision_layer & 1:
			if not _solids.has(shape):
				var solid := shape.bake_collision_shape()
				_solids[shape] = solid.get_faces() if solid else PackedVector3Array()
			if not _solids[shape].is_empty():
				source.add_faces(_solids[shape], shape.global_transform)
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if door.is_stuck():
			_block(source, door.global_transform, Rect2(-0.1, -0.45, 1.2, 0.9))
		else:
			# Doorways are passed on the handle side, where an open panel is not in the way.
			_block(source, door.global_transform, Rect2(-0.1, -0.44, 0.54, 0.88))
	# Stairs are too narrow for the distance he keeps from edges.
	for stairs: Stairs in get_tree().get_nodes_in_group(&"stairs"):
		source.add_faces(stairs.ramp_faces(0.15), stairs.global_transform)
		# Their sides are too steep to step onto, even at the bottom.
		var edge := stairs.width * 0.5
		for x: float in [-edge - 0.38, edge - 0.12]:
			_block(source, stairs.global_transform, Rect2(x, -stairs.length, 0.5, stairs.length + 0.55))
	for ladder: Ladder in get_tree().get_nodes_in_group(&"ladders"):
		_block(source, ladder.global_transform, Rect2(-0.75, -0.4, 1.5, 1.0))
		_link(ladder)
	for thing: Node3D in get_tree().get_nodes_in_group(&"walk_around"):
		_block(source, thing.global_transform, Rect2(-0.75, -0.75, 1.5, 1.5))
	var with_doors := NavigationMeshSourceGeometryData3D.new()
	with_doors.merge(source)
	for door: Door in get_tree().get_nodes_in_group(&"doors"):
		if not door.is_stuck() and door.is_wide_open():
			_block(with_doors, door.panel_transform(), Rect2(-0.1, -0.44, 1.55, 0.88))
	var free_mesh := _new_mesh()
	_bakes_left = 2
	NavigationServer3D.bake_from_source_geometry_data_async(mesh, with_doors, _use.bind(mesh, free_mesh))
	NavigationServer3D.bake_from_source_geometry_data_async(free_mesh, source, _use.bind(mesh, free_mesh))


func _new_mesh() -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = CELL
	mesh.cell_height = CELL_HEIGHT
	mesh.agent_height = HEIGHT
	mesh.agent_radius = 0.375
	mesh.agent_max_climb = 0.3
	mesh.edge_max_error = 0.4  # Otherwise outlines are rounded off into doors and corners.
	mesh.filter_baking_aabb = area
	return mesh


## Joins the floors at both ends of a ladder, unless he is not to use it.
func _link(ladder: Ladder) -> void:
	if _links.has(ladder) or not ladder.for_enemy:
		return
	for map: RID in [get_navigation_map(), _free_map]:
		var link := NavigationLink3D.new()
		link.start_position = ladder.to_local(ladder.bottom_point())
		link.end_position = ladder.to_local(ladder.top_point())
		link.travel_cost = LADDER_COST
		ladder.add_child(link)
		link.set_navigation_map(map)
	_links[ladder] = true


## The ladder that leads from one point of a path to the next, or null.
func ladder_between(from: Vector3, to: Vector3) -> Ladder:
	if absf(from.y - to.y) < 1.0:
		return null
	for ladder: Ladder in _links:
		var bottom := ladder.bottom_point()
		var top := ladder.top_point()
		if (from.distance_to(bottom) < LADDER_REACH and to.distance_to(top) < LADDER_REACH) \
				or (from.distance_to(top) < LADDER_REACH and to.distance_to(bottom) < LADDER_REACH):
			return ladder
	return null


func _block(source: NavigationMeshSourceGeometryData3D, where: Transform3D, rect: Rect2) -> void:
	var outline := PackedVector3Array()
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)]:
		outline.append(where * Vector3(corner.x, 0.0, corner.y))
	source.add_projected_obstruction(outline, where.origin.y - 0.5, 2.5, true)


## Whether a navigation map answers with this mesh already, and not with an older or empty one.
func _is_in_use(map: RID, mesh: NavigationMesh) -> bool:
	var points := mesh.get_vertices()
	for i in range(0, points.size(), ceili(points.size() / 8.0)):
		if NavigationServer3D.map_get_closest_point(map, points[i]).distance_to(points[i]) > CELL * 2.0:
			return false
	return true


## Called as each of the two maps is done.
func _use(mesh: NavigationMesh, free_mesh: NavigationMesh) -> void:
	_bakes_left -= 1
	if _bakes_left > 0 or not is_inside_tree():
		return
	var map := get_navigation_map()
	var before := NavigationServer3D.map_get_iteration_id(map)
	var before_free := NavigationServer3D.map_get_iteration_id(_free_map)
	navigation_mesh = mesh
	_free_mesh = free_mesh
	NavigationServer3D.region_set_navigation_mesh(_free_region, free_mesh)
	var now_locked: Array[bool] = []
	now_locked.assign(_doors.map(func(door: float) -> bool: return is_inf(door)))
	locks = now_locked
	# The new mesh only counts once the navigation map has taken it in.
	for i in 120:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) != before and _is_in_use(map, mesh) \
				and NavigationServer3D.map_get_iteration_id(_free_map) != before_free and _is_in_use(_free_map, free_mesh):
			break
	await get_tree().physics_frame
	_building = false
	is_built = true
	changed.emit()
	if _outdated:
		rebuild()


## Every flat piece of the map, as its corners.
func polygons() -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	var points := _free_mesh.get_vertices()
	for i in _free_mesh.get_polygon_count():
		var polygon := PackedVector3Array()
		for index in _free_mesh.get_polygon(i):
			polygon.append(points[index])
		result.append(polygon)
	return result


## In square metres.
static func polygon_size(polygon: PackedVector3Array) -> float:
	var size := 0.0
	for i in range(2, polygon.size()):
		size += (polygon[i - 1] - polygon[0]).cross(polygon[i] - polygon[0]).length() * 0.5
	return size


## The walkable spot closest to [param point].
func nearest(point: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_free_map, point)


## The way to [param to], or as close to it as possible. It leads around open doors, unless only
## shoving them shut gets him there, or saves him a long detour.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var free_way := _free_path(from, to)
	var start := NavigationServer3D.map_get_closest_point(get_navigation_map(), from)
	var off := Vector2(start.x - from.x, start.z - from.z).length()
	if off > 1.0 or absf(start.y - from.y) > 0.8 or length(_free_path(from, start)) > off * 1.3 + 0.5:
		return free_way  # An open door is right next to him.
	var around := NavigationServer3D.map_get_path(get_navigation_map(), from, to, true)
	if free_way.is_empty() or (not around.is_empty() and around[-1].distance_to(free_way[-1]) < 0.4
			and length(around) < length(free_way) * DETOUR + DETOUR_EXTRA):
		return around
	return free_way


func _free_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_free_map, from, to, true)


## Whether he can get to [param to] in any way, rather than only close to it.
func can_reach(from: Vector3, to: Vector3) -> bool:
	var goal := nearest(to)
	if Vector2(goal.x - to.x, goal.z - to.z).length() > 1.0 or absf(goal.y - to.y) > 1.2:
		return false
	var way := _free_path(from, goal)
	return not way.is_empty() and way[-1].distance_to(goal) < 0.4


static func length(way: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, way.size()):
		total += way[i].distance_to(way[i - 1])
	return total
